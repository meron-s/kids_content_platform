import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_toast.dart';

class ChapaCheckoutWebView extends ConsumerStatefulWidget {
  final String checkoutUrl;
  final String reference;
  final String provider;
  final Future<bool> Function(String reference)? onVerify;

  const ChapaCheckoutWebView({
    super.key,
    required this.checkoutUrl,
    required this.reference,
    this.provider = 'CHAPA',
    this.onVerify,
  });

  static Future<bool?> open(
    BuildContext context, {
    required String checkoutUrl,
    required String reference,
    String provider = 'CHAPA',
    Future<bool> Function(String reference)? onVerify,
  }) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ChapaCheckoutWebView(
          checkoutUrl: checkoutUrl,
          reference: reference,
          provider: provider,
          onVerify: onVerify,
        ),
      ),
    );
  }

  @override
  ConsumerState<ChapaCheckoutWebView> createState() => _ChapaCheckoutWebViewState();
}

class _ChapaCheckoutWebViewState extends ConsumerState<ChapaCheckoutWebView> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _isLoading = true;
  String? _errorMessage;
  bool _hasTriggeredCompletion = false;
  Timer? _verificationTimer;

  @override
  void initState() {
    super.initState();
    _initWebView();
    _startVerificationPolling();
  }

  @override
  void dispose() {
    _verificationTimer?.cancel();
    super.dispose();
  }

  bool _completionHandled = false;

  void _startVerificationPolling() {
    // Poll every 2.5 seconds: checks in-page DOM state and payment gateway verification
    _verificationTimer = Timer.periodic(const Duration(milliseconds: 2500), (timer) async {
      if (_hasTriggeredCompletion || _completionHandled) {
        timer.cancel();
        return;
      }

      // 1. In-page DOM check + mandatory gateway verification
      var shouldVerifyNow = false;
      try {
        final content = await _controller.runJavaScriptReturningResult(
          'document.body ? (document.body.innerText || document.body.textContent) : ""',
        );
        final text = content.toString().toLowerCase();
        if (text.contains('payment already paid') ||
            text.contains('already paid') ||
            text.contains('payment successful') ||
            text.contains('thanks for your payment') ||
            text.contains('payment complete') ||
            text.contains('transaction completed')) {
          shouldVerifyNow = true;
        }
      } catch (_) {}

      // 2. Gateway API verification check (always verify server-side before unlocking)
      if (widget.onVerify != null && (shouldVerifyNow || timer.tick % 2 == 0)) {
        try {
          final verified = await widget.onVerify!(widget.reference);
          if (verified && mounted && !_hasTriggeredCompletion && !_completionHandled) {
            _hasTriggeredCompletion = true;
            timer.cancel();
            await _handlePaymentComplete();
            return;
          }
        } catch (_) {}
      }
    });
  }

  void _initWebView() {
    final cleanUrl = widget.checkoutUrl.trim();
    final uri = Uri.tryParse(cleanUrl);

    if (uri == null || !uri.hasScheme) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Invalid checkout URL';
      });
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) {
              setState(() {
                _progress = progress;
                if (progress >= 100) _isLoading = false;
              });
            }
          },
          onPageStarted: (url) {
            if (mounted) {
              setState(() {
                _isLoading = true;
                _errorMessage = null;
              });
            }
            _checkUrlForCompletion(url);
          },
          onPageFinished: (url) async {
            if (mounted) setState(() => _isLoading = false);
            _checkUrlForCompletion(url);

            // DOM-level check: Chapa test mode stays on page and shows banner
            try {
              final content = await _controller.runJavaScriptReturningResult(
                'document.body ? (document.body.innerText || document.body.textContent) : ""',
              );
              final text = content.toString().toLowerCase();
              if (text.contains('payment already paid') ||
                  text.contains('payment successful') ||
                  text.contains('thanks for your payment') ||
                  text.contains('payment complete') ||
                  text.contains('transaction completed')) {
                if (widget.onVerify != null && mounted && !_hasTriggeredCompletion) {
                  final verified = await widget.onVerify!(widget.reference);
                  if (verified && mounted && !_hasTriggeredCompletion) {
                    _hasTriggeredCompletion = true;
                    _verificationTimer?.cancel();
                    _handlePaymentComplete();
                  }
                }
              }
            } catch (_) {}
          },
          onWebResourceError: (WebResourceError error) {
            // Ignore non-fatal / deep-link scheme errors
            if (error.description.contains('ERR_UNKNOWN_URL_SCHEME')) {
              return;
            }
            if (mounted && _progress < 40) {
              setState(() => _errorMessage = error.description);
            }
          },
          onNavigationRequest: (NavigationRequest request) {
            final parsedUri = Uri.tryParse(request.url);
            final scheme = parsedUri?.scheme.toLowerCase() ?? '';

            // 1. Check for payment success redirect
            if (_checkUrlForCompletion(request.url)) {
              return NavigationDecision.prevent;
            }

            // 2. Check for payment cancel redirect
            final lower = request.url.toLowerCase();
            if (lower.contains('/cancel') || lower.contains('status=cancel')) {
              _verificationTimer?.cancel();
              Navigator.of(context).pop(false);
              return NavigationDecision.prevent;
            }

            // 3. Handle external app schemes (Telebirr, CBE Birr, Banking apps, tel, mailto)
            if (scheme.isNotEmpty && scheme != 'http' && scheme != 'https') {
              if (parsedUri != null) {
                launchUrl(parsedUri, mode: LaunchMode.externalApplication)
                    .catchError((_) => false);
              }
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
          },
        ),
      );

    try {
      _controller.loadRequest(uri);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  bool _checkUrlForCompletion(String url) {
    if (_hasTriggeredCompletion) return true;
    final lower = url.toLowerCase();

    // Check for success redirects from Chapa, Stripe, or our platform return page
    final isSuccess = lower.contains('/payments/success') ||
        lower.contains('status=success') ||
        (lower.contains('chapa.co') && lower.contains('/success')) ||
        (lower.contains('stripe.com') && lower.contains('/success')) ||
        (lower.contains('checkout.stripe.com') && lower.contains('success')) ||
        (lower.contains('success') && lower.contains('ref='));

    if (isSuccess) {
      _hasTriggeredCompletion = true;
      _verificationTimer?.cancel();
      _handlePaymentComplete();
      return true;
    }
    return false;
  }

  Future<void> _handlePaymentComplete() async {
    if (_completionHandled) return;
    _completionHandled = true;
    _hasTriggeredCompletion = true;

    final tr = ref.read(appStringsProvider);
    final isStripe = widget.provider.toUpperCase() == 'STRIPE';
    final successMsg = isStripe
        ? tr.get('checkout_complete_stripe')
        : tr.get('checkout_complete_chapa');

    var verified = false;
    if (widget.onVerify != null) {
      try {
        verified = await widget.onVerify!(widget.reference);
      } catch (_) {
        verified = false;
      }
    }

    if (!mounted) return;
    if (verified) {
      _verificationTimer?.cancel();
      AppToast.showSuccess(context, successMsg);
      Navigator.of(context).pop(true);
    } else {
      // Do not unlock or pop as paid if server/gateway verification did not confirm payment
      _completionHandled = false;
      _hasTriggeredCompletion = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF121212) : AppColors.background;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: textColor),
          onPressed: () async {
            // First check if payment actually completed before presenting exit dialog
            if (widget.onVerify != null) {
              final verified = await widget.onVerify!(widget.reference);
              if (verified && context.mounted) {
                _hasTriggeredCompletion = true;
                _verificationTimer?.cancel();
                AppToast.showSuccess(context, tr.get('checkout_complete_chapa'));
                Navigator.of(context).pop(true);
                return;
              }
            }

            if (!context.mounted) return;
            final exit = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                title: Text(
                  tr.get('cancel_payment_question'),
                  style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                content: Text(
                  tr.get('cancel_payment_warning'),
                  style: GoogleFonts.outfit(fontSize: 13, color: Colors.grey),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(tr.get('continue_payment')),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(tr.get('exit_payment_btn'), style: const TextStyle(color: Colors.red)),
                  ),
                ],
              ),
            );

            if (exit == true && context.mounted) {
              // Final safety verification before popping
              if (widget.onVerify != null) {
                final verified = await widget.onVerify!(widget.reference);
                if (verified && context.mounted) {
                  _hasTriggeredCompletion = true;
                  _verificationTimer?.cancel();
                  Navigator.of(context).pop(true);
                  return;
                }
              }
              _verificationTimer?.cancel();
              if (context.mounted) {
                Navigator.of(context).pop(false);
              }
            }
          },
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.provider.toUpperCase() == 'STRIPE') ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: const Color(0xFF635BFF),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'stripe',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                tr.get('stripe_checkout_title'),
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ] else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  'assets/logos/chapa.png',
                  width: 22,
                  height: 22,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                tr.get('chapa_checkout_title'),
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_browser_rounded, size: 20),
            tooltip: tr.get('open_external_browser'),
            onPressed: () {
              final uri = Uri.tryParse(widget.checkoutUrl);
              if (uri != null) {
                launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
          ),
        ],
        bottom: _isLoading
            ? PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress / 100 : null,
                  backgroundColor: Colors.transparent,
                  color: AppColors.primary,
                  minHeight: 3,
                ),
              )
            : null,
      ),
      body: SafeArea(
        child: _errorMessage != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
                      const SizedBox(height: 16),
                      Text(
                        tr.get('failed_open_checkout'),
                        style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(fontSize: 13, color: Colors.grey),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textPrimary,
                        ),
                        onPressed: () {
                          setState(() {
                            _errorMessage = null;
                            _isLoading = true;
                          });
                          _initWebView();
                        },
                        child: Text(tr.get('try_again')),
                      ),
                    ],
                  ),
                ),
              )
            : WebViewWidget(controller: _controller),
      ),
    );
  }
}
