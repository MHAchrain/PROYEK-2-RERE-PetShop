import 'dart:convert';

import 'package:app_rere_petshop/constants/app_colors.dart';
import 'package:app_rere_petshop/constants/app_constants.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'snap_payment_web.dart' if (dart.library.io) 'snap_payment_stub.dart' as platform_snap;

class SnapPaymentPage extends StatefulWidget {
  const SnapPaymentPage({
    required this.url,
    this.snapToken,
    required this.orderId,
    super.key,
  });

  final String url;
  final String? snapToken;
  final int orderId;

  @override
  State<SnapPaymentPage> createState() => _SnapPaymentPageState();
}

class _SnapPaymentPageState extends State<SnapPaymentPage> {
  WebViewController? _controller;
  late final bool _isMobileWebview;
  int _progress = 0;
  String? _loadError;
  bool _returnedFromPayment = false;

  Map<String, String>? _extractPaymentReturn(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    final lower = url.toLowerCase();
    final txStatus = uri.queryParameters['transaction_status']?.toLowerCase();
    final statusCode = uri.queryParameters['status_code'];
    final paymentType = uri.queryParameters['payment_type'];
    final fraudStatus = uri.queryParameters['fraud_status'];

    const knownStatuses = {
      'settlement',
      'capture',
      'success',
      'pending',
      'deny',
      'cancel',
      'expire',
    };

    String? resolvedStatus;
    if (txStatus != null && knownStatuses.contains(txStatus)) {
      resolvedStatus = txStatus;
    } else if (statusCode == '200') {
      resolvedStatus = 'settlement';
    } else if (statusCode == '201') {
      resolvedStatus = 'pending';
    } else if (lower.contains('example.com')) {
      resolvedStatus = 'settlement';
    }

    if (resolvedStatus == null) return null;

    return <String, String>{
      'transaction_status': resolvedStatus,
      if (paymentType != null && paymentType.isNotEmpty)
        'payment_type': paymentType,
      if (fraudStatus != null && fraudStatus.isNotEmpty)
        'fraud_status': fraudStatus,
    };
  }

  bool _handleReturnUrl(String url) {
    if (_returnedFromPayment) return true;
    final payload = _extractPaymentReturn(url);
    if (payload == null) return false;
    _returnedFromPayment = true;
    if (mounted) {
      Navigator.pop(context, payload);
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _isMobileWebview = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _triggerWebSnap();
      });
      return;
    }

    if (_isMobileWebview) {
      final token = widget.snapToken;
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..addJavaScriptChannel(
          'MidtransChannel',
          onMessageReceived: (message) {
            _handleSnapJsMessage(message.message);
          },
        )
        ..setNavigationDelegate(NavigationDelegate(
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress);
          },
          onPageStarted: (url) {
            _handleReturnUrl(url);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() => _loadError =
                  'Halaman pembayaran gagal dimuat. Periksa koneksi lalu coba lagi.');
            }
          },
          onNavigationRequest: (request) async {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.prevent;
            if (_handleReturnUrl(request.url)) {
              return NavigationDecision.prevent;
            }
            if (uri.scheme == 'http' || uri.scheme == 'https') {
              return NavigationDecision.navigate;
            }
            await launchUrl(uri, mode: LaunchMode.externalApplication);
            return NavigationDecision.prevent;
          },
        ));

      if (token != null && token.isNotEmpty) {
        _controller!.loadHtmlString(
          _buildSnapHtml(token),
          baseUrl: AppConstants.baseDomain,
        );
      } else {
        _controller!.loadRequest(Uri.parse(widget.url));
      }
    }
  }

  String _buildSnapHtml(String snapToken) {
    final safeToken = jsonEncode(snapToken);
    final safeClientKey = AppConstants.midtransClientKey;
    final safeFallbackUrl = jsonEncode(widget.url);
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <style>
    body { margin: 0; font-family: sans-serif; background: #fff; display: flex; align-items: center; justify-content: center; min-height: 100vh; color: #555; }
    .msg { text-align: center; padding: 24px; font-size: 14px; }
  </style>
  <script src="https://app.sandbox.midtrans.com/snap/snap.js" data-client-key="$safeClientKey"></script>
</head>
<body>
  <div class="msg" id="status-msg">Memuat pembayaran Midtrans...</div>
  <script>
    (function() {
      var token = $safeToken;
      var fallbackUrl = $safeFallbackUrl;
      function send(event, result) {
        try {
          MidtransChannel.postMessage(JSON.stringify({ event: event, result: result || {} }));
        } catch (e) {}
      }
      function startSnap() {
        if (window.snap && typeof window.snap.pay === 'function') {
          document.getElementById('status-msg').style.display = 'none';
          window.snap.pay(token, {
            onSuccess: function(result) { send('success', result); },
            onPending: function(result) { send('pending', result); },
            onError: function(result) { send('error', result); },
            onClose: function() { send('close', {}); }
          });
        } else if (fallbackUrl) {
          window.location.href = fallbackUrl;
        }
      }
      if (document.readyState === 'complete') {
        startSnap();
      } else {
        window.addEventListener('load', startSnap);
      }
    })();
  </script>
</body>
</html>
''';
  }

  void _handleSnapJsMessage(String raw) {
    if (_returnedFromPayment) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final event = decoded['event']?.toString();
      final result = decoded['result'] is Map
          ? Map<String, dynamic>.from(decoded['result'] as Map)
          : <String, dynamic>{};

      if (event == 'error') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pembayaran gagal atau dibatalkan.')),
          );
        }
        return;
      }

      if (event == 'close') {
        _returnedFromPayment = true;
        if (mounted) Navigator.pop(context, null);
        return;
      }

      if (event == 'success' || event == 'pending') {
        final payload = <String, dynamic>{
          'transaction_status': result['transaction_status'] ??
              (event == 'success' ? 'settlement' : 'pending'),
          if (result['payment_type'] != null)
            'payment_type': result['payment_type'],
          if (result['fraud_status'] != null)
            'fraud_status': result['fraud_status'],
          if (result['store'] != null) 'store': result['store'],
          if (result['va_numbers'] != null)
            'va_numbers': result['va_numbers']
          else if (result['permata_va_number'] != null)
            'va_numbers': [
              {'bank': 'permata'}
            ],
        };
        _returnedFromPayment = true;
        if (mounted) Navigator.pop(context, payload);
      }
    } catch (_) {}
  }

  void _triggerWebSnap() {
    final token = widget.snapToken;
    if (token != null && token.isNotEmpty) {
      platform_snap.openSnapWeb(
        snapToken: token,
        onSuccess: (result) {
          if (mounted && !_returnedFromPayment) {
            _returnedFromPayment = true;
            Navigator.pop(context, const {'transaction_status': 'settlement'});
          }
        },
        onPending: (result) {
          if (mounted && !_returnedFromPayment) {
            _returnedFromPayment = true;
            Navigator.pop(context, const {'transaction_status': 'pending'});
          }
        },
        onError: (result) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Pembayaran gagal atau dibatalkan.')),
            );
          }
        },
        onClose: () {
          if (mounted && !_returnedFromPayment) {
            _returnedFromPayment = true;
            Navigator.pop(context, null);
          }
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembayaran Midtrans Snap'),
        backgroundColor: AppColors.white,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
      body: kIsWeb
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.payment_rounded,
                        color: AppColors.primary,
                        size: 48,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Menampilkan Midtrans Snap...',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Selesaikan pembayaran Anda pada popup Midtrans Snap yang muncul.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Buka Ulang Snap'),
                      onPressed: _triggerWebSnap,
                    ),
                  ],
                ),
              ),
            )
          : !_isMobileWebview
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.payment,
                            size: 48, color: AppColors.primary),
                        const SizedBox(height: 16),
                        const Text(
                          'Buka Pembayaran Midtrans',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => launchUrl(
                            Uri.parse(widget.url),
                            mode: LaunchMode.externalApplication,
                          ),
                          child: const Text('Buka di Browser'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    if (_progress < 100 && _loadError == null)
                      LinearProgressIndicator(
                        value: _progress / 100,
                        color: AppColors.primary,
                      ),
                    Expanded(
                      child: _loadError == null
                          ? WebViewWidget(controller: _controller!)
                          : Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.wifi_off,
                                        size: 42, color: AppColors.grey),
                                    const SizedBox(height: 12),
                                    Text(_loadError!,
                                        textAlign: TextAlign.center),
                                    const SizedBox(height: 12),
                                    ElevatedButton(
                                      onPressed: () {
                                        setState(() {
                                          _loadError = null;
                                          _progress = 0;
                                        });
                                        _controller?.reload();
                                      },
                                      child: const Text('Coba Lagi'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
    );
  }
}
