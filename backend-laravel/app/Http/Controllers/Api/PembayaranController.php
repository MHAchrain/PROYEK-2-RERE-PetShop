<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Pelanggan;
use App\Models\Pesanan;
use App\Models\Pembayaran;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Midtrans\Config;
use Midtrans\Snap;
use Midtrans\Notification;

class PembayaranController extends Controller
{
    public function __construct()
{
    Config::$serverKey = config('midtrans.server_key'); 
    Config::$isProduction = config('midtrans.isproduction', false);
    Config::$isSanitized = config('midtrans.is_sanitized', true);
    Config::$is3ds = config('midtrans.is3ds', true);
}

    protected function snapRedirectUrl(string $token): string
    {
        $host = Config::$isProduction ? 'app.midtrans.com' : 'app.sandbox.midtrans.com';
        return "https://{$host}/snap/v2/vtweb/{$token}";
    }

   protected function resolvePelanggan(Request $request): ?Pelanggan
{
    $user = $request->user();

    if (!$user) {
        return null;
    }

    if ($user->pelanggan_id) {
        return Pelanggan::find($user->pelanggan_id);
    }

    return Pelanggan::where('email', $user->email)->first();
}

    protected function formatPaymentMethod(string $paymentType, ?string $bank = null, ?string $store = null): string
    {
        return match ($paymentType) {
            'bank_transfer' => trim(($bank ? strtoupper($bank) . ' ' : '') . 'VA'),
            'echannel' => 'MANDIRI VA',
            'qris' => 'QRIS',
            'gopay' => 'GOPAY',
            'shopeepay' => 'SHOPEEPAY',
            'cstore' => $store ? strtoupper($store) : 'CSTORE',
            'akulaku' => 'AKULAKU',
            'credit_card' => 'KARTU KREDIT',
            'bca_klikpay' => 'BCA KLIKPAY',
            'bca_klikbca' => 'KLIKBCA',
            'bri_epay' => 'BRI E-PAY',
            'cimb_clicks' => 'CIMB CLICKS',
            'danamon_online' => 'DANAMON ONLINE',
            default => strtoupper(str_replace('_', ' ', $paymentType)),
        };
    }

    protected function resolveMidtransMethodFromData(?string $paymentType, ?array $vaNumbers = null, ?string $store = null): ?string
    {
        if (! $paymentType) {
            return null;
        }

        $bank = $vaNumbers[0]['bank'] ?? $vaNumbers[0]->bank ?? null;

        if ($paymentType === 'echannel') {
            $bank = 'mandiri';
        } elseif ($paymentType === 'bank_transfer' && !$bank && !empty($vaNumbers['permata_va_number'])) {
            $bank = 'permata';
        }

        return $this->formatPaymentMethod($paymentType, $bank, $store);
    }

    protected function mapTransactionStatusToPaymentStatus(?string $transactionStatus, ?string $fraudStatus = null): ?string
    {
        return match ($transactionStatus) {
            'capture' => $fraudStatus === 'challenge' ? 'pending' : 'paid',
            'settlement', 'success' => 'paid',
            'cancel', 'deny', 'expire' => 'failed',
            'pending' => 'pending',
            default => null,
        };
    }

    public function store(Request $request)
    {
        $request->validate([
            'id_pesanan' => 'required|integer',
            'metode_bayar' => 'required|string|max:50',
        ]);

        $pelanggan = $this->resolvePelanggan($request);

        if (!$pelanggan) {
            return response()->json([
                'success' => false,
                'message' => 'Data pelanggan tidak ditemukan',
            ], 404);
        }

        $pesanan = Pesanan::with('details.produk')
            ->where('id_pesanan', $request->id_pesanan)
            ->where('id_pelanggan', $pelanggan->id_pelanggan)
            ->first();

        if (!$pesanan) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan',
            ], 404);
        }

        // Cek apakah payment sudah ada
        $existingPayment = Pembayaran::where('id_pesanan', $pesanan->id_pesanan)->first();
        if ($existingPayment && $existingPayment->status_bayar === 'paid') {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan ini sudah dibayar.',
            ], 400);
        }

        if ($existingPayment && $existingPayment->status_bayar === 'pending' && $existingPayment->snap_token) {
            return response()->json([
                'success' => true,
                'snap_token' => $existingPayment->snap_token,
                'redirect_url' => $this->snapRedirectUrl($existingPayment->snap_token),
                'ref_gateway' => $existingPayment->ref_gateway,
                'is_existing' => true,
            ]);
        }

        // Siapkan data transaksi untuk Midtrans
        $transactionDetails = [
            'order_id'     => 'ORDER-' . $pesanan->id_pesanan . '-' . time(),
            'gross_amount' => (int) $pesanan->total,
        ];

        $customerDetails = [
            'first_name' => $pelanggan->nama,
            'email'      => $pelanggan->email,
            'phone'      => $pelanggan->no_hp ?? '',
        ];

        $itemDetails = $pesanan->details->map(function ($detail) {
            return [
                'id'       => $detail->id_detail,
                'price'    => (int) $detail->harga_satuan,
                'quantity' => (int) $detail->qty,
                'name'     => $detail->produk->nama_produk ?? 'Produk',
            ];
        })->toArray();

        $params = [
            'transaction_details' => $transactionDetails,
            'customer_details'    => $customerDetails,
            'item_details'        => $itemDetails,
        ];

        try {
            $snapTransaction = Snap::createTransaction($params);
            $snapToken = $snapTransaction->token;

            // Simpan atau update data pembayaran
            Pembayaran::updateOrCreate(
                ['id_pesanan' => $pesanan->id_pesanan],
                [
                    'metode_bayar'  => 'Menunggu Pilihan Metode',
                    'status_bayar'  => 'pending',
                    'jumlah_bayar'  => (int) $pesanan->total,
                    'waktu_bayar'  => null,
                    'ref_gateway'   => $transactionDetails['order_id'],
                    'snap_token'    => $snapToken,
                ]
            );

            // Update status pesanan
            $pesanan->update(['status_pesanan' => 'baru']);

            return response()->json([
                'success'    => true,
                'snap_token' => $snapToken,
                'redirect_url' => $snapTransaction->redirect_url,
                'ref_gateway' => $transactionDetails['order_id'],
                'is_existing' => false,
            ]);

        } catch (\Exception $e) {
            return response()->json([
                'success' => false,
                'message' => 'Midtrans error: ' . $e->getMessage(),
            ], 500);
        }
    }

   public function webhook(Request $request)
{
    Config::$serverKey = config('midtrans.server_key');
    Config::$isProduction = false;

    try {
        $notif = new Notification();

        // PERBAIKAN 1: Gunakan null coalescing operator untuk mencegah undefined property
        $orderId = $notif->order_id ?? null;
        $transactionStatus = $notif->transaction_status ?? null;
        $fraudStatus = $notif->fraud_status ?? null;
        
        $resolvedMethod = $this->resolveMidtransMethodFromData(
            $notif->payment_type ?? null,
            $notif->va_numbers ?? null,
            $notif->store ?? null,
        );

        // PERBAIKAN 2: Validasi data wajib sebelum diproses
        if (!$orderId) {
            return response()->json([
                'message' => 'Notifikasi tidak valid: order_id tidak ditemukan'
            ], 400);
        }

        $idPesanan = explode('-', $orderId)[1] ?? null;

        if (!$idPesanan) {
            return response()->json([
                'message' => 'Format order_id tidak valid'
            ], 400);
        }

        $pembayaran = Pembayaran::where('id_pesanan', $idPesanan)->first();

        if (!$pembayaran) {
            return response()->json(['message' => 'Pembayaran tidak ditemukan'], 404);
        }

        if ($resolvedMethod) {
            $pembayaran->metode_bayar = $resolvedMethod;
        }

        $resolvedStatus = $this->mapTransactionStatusToPaymentStatus($transactionStatus, $fraudStatus);

        if ($resolvedStatus) {
            $pembayaran->status_bayar = $resolvedStatus;
        }

        if ($resolvedStatus === 'paid') {
            $pembayaran->waktu_bayar = now();
        } elseif ($resolvedStatus === 'failed') {
            $pesanan = Pesanan::find($pembayaran->id_pesanan);
            if ($pesanan && $pesanan->status_pesanan !== 'batal') {
                $pesanan->update(['status_pesanan' => 'batal']);
            }
        }

        $pembayaran->save();

        return response()->json(['message' => 'Webhook berhasil diproses']);

    } catch (\Exception $e) {
        return response()->json(['message' => $e->getMessage()], 500);
    }
}

    // ⬇️ INI METHOD SHOW YANG SUDAH DIPERBAIKI (TANPA AUTH)
    public function show($id)
    {
        // Langsung cari pembayaran berdasarkan id_pesanan
        $pembayaran = Pembayaran::where('id_pesanan', $id)->first();

        if (!$pembayaran) {
            return response()->json([
                'success' => false,
                'message' => 'Data pembayaran tidak ditemukan'
            ], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $pembayaran
        ]);
    }

    public function sync(Request $request, $id)
    {
        $pelanggan = $this->resolvePelanggan($request);

        if (! $pelanggan) {
            return response()->json([
                'success' => false,
                'message' => 'Pelanggan tidak ditemukan',
            ], 404);
        }

        $validated = $request->validate([
            'payment_type' => 'nullable|string|max:50',
            'transaction_status' => 'nullable|string|max:50',
            'fraud_status' => 'nullable|string|max:50',
            'store' => 'nullable|string|max:50',
            'va_numbers' => 'nullable|array',
            'va_numbers.*.bank' => 'nullable|string|max:50',
        ]);

        $pembayaran = Pembayaran::where('id_pesanan', $id)
            ->whereHas('pesanan', function ($query) use ($pelanggan) {
                $query->where('id_pelanggan', $pelanggan->id_pelanggan);
            })
            ->first();

        if (! $pembayaran) {
            return response()->json([
                'success' => false,
                'message' => 'Data pembayaran belum ada',
            ], 404);
        }

        // Jika client tidak mengirim transaction_status atau payment_type (misal redirect mobile),
        // cek ke Midtrans Status API menggunakan ref_gateway (order_id Midtrans).
        if ((empty($validated['transaction_status']) || empty($validated['payment_type'])) && !empty($pembayaran->ref_gateway)) {
            $serverKey = (string) (config('midtrans.server_key') ?: config('services.midtrans.server_key', ''));
            $isProd = (bool) (config('midtrans.isproduction') ?? config('services.midtrans.is_production', false));
            if ($serverKey !== '') {
                $baseUrl = $isProd
                    ? 'https://api.midtrans.com/v2'
                    : 'https://api.sandbox.midtrans.com/v2';
                try {
                    $res = \Illuminate\Support\Facades\Http::withBasicAuth($serverKey, '')
                        ->timeout(10)
                        ->get("{$baseUrl}/{$pembayaran->ref_gateway}/status");
                    if ($res->successful()) {
                        $mData = $res->json();
                        if (!empty($mData['transaction_status'])) {
                            $validated['transaction_status'] = $validated['transaction_status'] ?: $mData['transaction_status'];
                            $validated['payment_type'] = $validated['payment_type'] ?: ($mData['payment_type'] ?? null);
                            $validated['fraud_status'] = $validated['fraud_status'] ?: ($mData['fraud_status'] ?? null);
                            $validated['store'] = $validated['store'] ?: ($mData['store'] ?? null);
                            $validated['va_numbers'] = $validated['va_numbers'] ?: ($mData['va_numbers'] ?? null);
                            if (empty($validated['va_numbers']) && !empty($mData['permata_va_number'])) {
                                $validated['va_numbers'] = [['bank' => 'permata']];
                            }
                        }
                    }
                } catch (\Throwable $e) {
                    \Illuminate\Support\Facades\Log::warning('Midtrans status check failed: ' . $e->getMessage());
                }
            }
        }

        $resolvedMethod = $this->resolveMidtransMethodFromData(
            $validated['payment_type'] ?? null,
            $validated['va_numbers'] ?? null,
            $validated['store'] ?? null,
        );
        $resolvedStatus = $this->mapTransactionStatusToPaymentStatus(
            $validated['transaction_status'] ?? null,
            $validated['fraud_status'] ?? null,
        );

        if ($resolvedMethod) {
            $pembayaran->metode_bayar = $resolvedMethod;
        } elseif ($resolvedStatus === 'paid' && (empty($pembayaran->metode_bayar) || str_contains(strtolower($pembayaran->metode_bayar), 'menunggu'))) {
            $pembayaran->metode_bayar = !empty($pembayaran->ref_gateway) ? 'Midtrans' : 'MANUAL';
        }

        if ($resolvedStatus) {
            $pembayaran->status_bayar = $resolvedStatus;
        }

        if ($resolvedStatus === 'paid') {
            $pembayaran->waktu_bayar = now();
        } elseif ($resolvedStatus === 'failed') {
            $pesanan = Pesanan::find($pembayaran->id_pesanan);
            if ($pesanan && $pesanan->status_pesanan !== 'batal') {
                $pesanan->update(['status_pesanan' => 'batal']);
            }
        }

        $pembayaran->save();

        return response()->json([
            'success' => true,
            'data' => $pembayaran,
        ]);
    }
}
