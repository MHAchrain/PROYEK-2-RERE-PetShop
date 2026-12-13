import 'dart:async';

import 'package:app_rere_petshop/constants/app_colors.dart';
import 'package:app_rere_petshop/pages/invoice/invoice_page.dart';
import 'package:app_rere_petshop/pages/order/widgets/order_address_section.dart';
import 'package:app_rere_petshop/pages/order/widgets/order_payment_summary.dart';
import 'package:app_rere_petshop/pages/order/widgets/order_product_section.dart';
import 'package:app_rere_petshop/pages/order/widgets/order_shipping_section.dart';
import 'package:app_rere_petshop/pages/order/widgets/order_status_card.dart';
import 'package:app_rere_petshop/pages/pembayaran/snap_payment_page.dart';
import 'package:app_rere_petshop/services/api_service.dart';
import 'package:app_rere_petshop/services/notification_service.dart';
import 'package:flutter/material.dart';

class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({required this.orderId, super.key});
  final int orderId;

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  final _api = ApiService();
  Map<String, dynamic>? _order;
  bool _loading = true;
  bool _paying = false;
  String? _error;
  Timer? _poller;

  bool get _isPending =>
      (_order?['pembayaran'] as Map?)?['status_bayar'] == 'pending';

  @override
  void initState() {
    super.initState();
    _load();
    _poller = Timer.periodic(const Duration(seconds: 6), (_) {
      if (_isPending) _load(showLoading: false);
    });
  }

  Future<void> _load({bool showLoading = true}) async {
    if (showLoading && mounted) setState(() => _loading = true);
    try {
      if (_order == null || _isPending) {
        await _api.syncOrderPayment(widget.orderId);
      }
      final result = await _api.getOrder(widget.orderId);
      if (mounted) setState(() { _order = result; _error = null; });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted && showLoading) setState(() => _loading = false);
    }
  }

  Future<void> _confirmAndPay() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Pembayaran'),
        content: const Text(
          'Pesanan yang sudah dibayar tidak dapat dibatalkan. Lanjutkan ke pembayaran?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (ok == true) await _retryPayment();
  }

  Future<void> _confirmCancelOrder() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Pesanan'),
        content: const Text('Yakin ingin membatalkan pesanan ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _paying = true);
    try {
      await _api.cancelOrder(widget.orderId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pesanan berhasil dibatalkan')),
        );
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _retryPayment() async {
    setState(() => _paying = true);
    try {
      final payment = await _api.createPayment(widget.orderId);
      if (!mounted) return;
      final syncPayload = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (_) => SnapPaymentPage(
            url: payment['url']!,
            snapToken: payment['token'],
            orderId: widget.orderId,
          ),
        ),
      );
      if (syncPayload != null) {
        await _api.syncOrderPayment(widget.orderId, payload: syncPayload);
      }
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final payment = order?['pembayaran'] as Map?;
    final details = order?['details'] as List? ?? const [];
    final status = payment?['status_bayar']?.toString() ?? 'pending';
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Detail Pesanan'),
        backgroundColor: AppColors.white,
        actions: [
          if (_order != null)
            IconButton(
              tooltip: 'Lihat Invoice',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => InvoicePage.order(_order!),
                ),
              ),
              icon: const Icon(Icons.receipt_long_outlined),
            ),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _body(order, payment, details, status),
      bottomNavigationBar: _buildBottomBar(order, status),
    );
  }

  Widget? _buildBottomBar(Map<String, dynamic>? order, String status) {
    if (order == null) return null;
    final orderStatus = order['status_pesanan']?.toString() ?? '';

    if (status != 'paid' && orderStatus != 'batal') {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: _paying ? null : _confirmCancelOrder,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Batalkan'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _paying ? null : _confirmAndPay,
                    icon: _paying
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.lock_outline),
                    label: Text(
                        _paying ? 'Memuat Pembayaran...' : 'Bayar Sekarang'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (orderStatus == 'dikirim') {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _paying ? null : _confirmReceived,
              icon: _paying
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline),
              label: Text(
                _paying ? 'Memproses...' : 'Pesanan Sudah Diterima',
              ),
            ),
          ),
        ),
      );
    }

    return null;
  }

  Future<void> _confirmReceived() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Penerimaan'),
        content: const Text(
          'Apakah Anda yakin pesanan sudah diterima dengan baik?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Sudah Diterima'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _paying = true);
    try {
      await _api.confirmOrderReceived(widget.orderId);
      await NotificationService.instance.showLocalNotification(
        id: widget.orderId + 20000,
        title: 'Pesanan #ORD-${widget.orderId} Selesai',
        body:
            'Terima kasih sudah berbelanja di ReRe Petshop! Semoga anabul suka dengan pesanannya.',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pesanan telah ditandai selesai')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Widget _body(Map<String, dynamic>? order, Map? payment, List details, String status) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null && order == null) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: _load, child: const Text('Coba Lagi')),
        ]),
      ));
    }
    if (order == null) return const SizedBox.shrink();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          OrderStatusCard(
            orderCode: 'Pesanan ${order['kode_pesanan'] ?? '#${order['id_pesanan']}'}',
            orderStatus: _label(order['status_pesanan']?.toString()),
            paymentStatus: status,
          ),
          const SizedBox(height: 12),
          OrderProductSection(details: details),
          const SizedBox(height: 12),
          OrderAddressSection(
            address: order['alamat_kirim']?.toString() ?? '-',
            phone: order['no_telp']?.toString() ?? '',
          ),
          const SizedBox(height: 12),
          OrderShippingSection(
            shipping: order['pengiriman'] as Map?,
            statusLabel: _label,
          ),
          const SizedBox(height: 12),
          OrderPaymentSummary(
            subtotal: _amount(details),
            total: num.tryParse(order['total']?.toString() ?? '') ?? 0,
            paymentMethod: payment?['metode_bayar']?.toString(),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Status belum berhasil diperbarui: $_error',
                  style: const TextStyle(color: AppColors.primary)),
            ),
          const SizedBox(height: 88),
        ],
      ),
    );
  }

  num _amount(List details) => details.fold<num>(
        0,
        (sum, raw) => sum + (num.tryParse((raw as Map)['subtotal']?.toString() ?? '') ?? 0),
      );

  String _label(String? value) => (value ?? 'Belum tersedia')
      .replaceAll('_', ' ')
      .split(' ')
      .map((part) => part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}
