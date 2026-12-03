import 'package:app_rere_petshop/constants/app_colors.dart';
import 'package:app_rere_petshop/pages/groombook/widgets/grooming_booking_formatters.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class InvoicePage extends StatelessWidget {
  const InvoicePage._({
    required this.isGrooming,
    required this.data,
    super.key,
  });

  factory InvoicePage.order(Map<String, dynamic> order, {Key? key}) =>
      InvoicePage._(isGrooming: false, data: order, key: key);

  factory InvoicePage.grooming(Map<String, dynamic> booking, {Key? key}) =>
      InvoicePage._(isGrooming: true, data: booking, key: key);

  final bool isGrooming;
  final Map<String, dynamic> data;

  String _rupiah(dynamic value) {
    final numVal = num.tryParse(value?.toString() ?? '') ?? 0;
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(numVal);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        title: Text(isGrooming ? 'Invoice Grooming' : 'Invoice Pesanan'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.divider),
          ),
          child: isGrooming ? _buildGroomingInvoice() : _buildOrderInvoice(),
        ),
      ),
    );
  }

  Widget _buildHeader(String invoiceNo, String dateText, String statusText) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ReRe Petshop',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Tangerang · Petshop & Grooming',
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                statusText.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 12),
        _infoRow('No. Invoice', invoiceNo),
        const SizedBox(height: 6),
        _infoRow('Tanggal', dateText),
      ],
    );
  }

  Widget _buildOrderInvoice() {
    final orderId = data['id_pesanan']?.toString() ?? '-';
    final kode = data['kode_pesanan']?.toString() ?? 'INV-$orderId';
    final tanggal = data['tanggal_pesanan']?.toString() ?? '-';
    final status = data['status_pesanan']?.toString() ?? 'baru';
    final details =
        (data['details'] as List? ?? const []).whereType<Map>().toList();
    final pembayaran = data['pembayaran'] as Map?;
    final pengiriman = data['pengiriman'] as Map?;
    final alamat = data['alamat_pengiriman']?.toString() ?? '-';
    final ongkir = num.tryParse(
          pengiriman?['biaya_ongkir']?.toString() ??
              data['ongkir']?.toString() ??
              '0',
        ) ??
        0;
    final total = num.tryParse(data['total_harga']?.toString() ?? '0') ?? 0;
    final subtotal = details.fold<num>(0, (sum, item) {
      final qty = num.tryParse(item['qty']?.toString() ?? '1') ?? 1;
      final harga = num.tryParse(
            item['harga_satuan']?.toString() ??
                (item['produk'] as Map?)?['harga']?.toString() ??
                '0',
          ) ??
          0;
      return sum + (qty * harga);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(kode, tanggal, status),
        const SizedBox(height: 6),
        _infoRow(
          'Pembayaran',
          pembayaran?['metode_pembayaran']?.toString().toUpperCase() ?? 'MIDTRANS',
        ),
        const SizedBox(height: 6),
        _infoRow('Alamat', alamat),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 12),
        const Text(
          'Rincian Produk',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        ...details.map((item) {
          final produk = item['produk'] as Map? ?? const {};
          final nama = produk['nama_produk']?.toString() ?? 'Produk';
          final qty = int.tryParse(item['qty']?.toString() ?? '1') ?? 1;
          final harga = num.tryParse(
                item['harga_satuan']?.toString() ??
                    produk['harga']?.toString() ??
                    '0',
              ) ??
              0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '$nama (x$qty)',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _rupiah(harga * qty),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 8),
        const Divider(height: 1),
        const SizedBox(height: 12),
        _infoRow('Subtotal', _rupiah(subtotal)),
        const SizedBox(height: 6),
        _infoRow('Ongkos Kirim', _rupiah(ongkir)),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Total Bayar',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            Text(
              _rupiah(total > 0 ? total : subtotal + ongkir),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGroomingInvoice() {
    final code =
        '${data['kodeBooking'] ?? 'GRM-${data['id'] ?? ''}'}';
    final dateValue = '${data['date'] ?? ''}';
    final date = DateTime.tryParse(dateValue);
    final dateLabel = date == null
        ? dateValue
        : GroomingBookingFormatters.longDate(date.toLocal());
    final time = '${data['time'] ?? '-'}';
    final petName = '${data['petName'] ?? '-'}';
    final petType = '${data['petType'] ?? '-'}';
    final service = '${data['serviceName'] ?? 'Grooming'}';
    final status = '${data['status'] ?? 'menunggu_pembayaran'}';
    final price = GroomingBookingFormatters.number(data['price']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(code, '$dateLabel · $time', status),
        const SizedBox(height: 6),
        _infoRow('Nama Hewan', '$petName ($petType)'),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 12),
        const Text(
          'Rincian Layanan',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(service, style: const TextStyle(fontSize: 12)),
            ),
            const SizedBox(width: 12),
            Text(
              GroomingBookingFormatters.rupiah(price),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Total Bayar',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            Text(
              GroomingBookingFormatters.rupiah(price),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
