import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exceptions.dart';
import 'models/subscription_model.dart';

class SubscriptionRepository {
  final ApiClient _apiClient;

  SubscriptionRepository(this._apiClient);

  Future<({List<SubscriptionPlanModel> plans, String detectedCountry, bool isEthiopia})> getPlans() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.subscriptionPlans);
      final list = response.data['data'] as List<dynamic>? ?? [];
      final meta = response.data['meta'] as Map<String, dynamic>? ?? {};
      final country = meta['detectedCountry'] as String? ?? 'ET';
      final isEth = meta['isEthiopia'] as bool? ?? (country == 'ET');
      final plans = list
          .map((e) => SubscriptionPlanModel.fromJson(e as Map<String, dynamic>))
          .toList();
      return (plans: plans, detectedCountry: country, isEthiopia: isEth);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<UserSubscriptionModel?> getMySubscription() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.mySubscription);
      final data = response.data['data'] as Map<String, dynamic>?;
      if (data == null) return null;
      return UserSubscriptionModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    } catch (_) {
      return null;
    }
  }

  Future<PaymentAccountsModel> getPaymentAccounts() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.paymentAccounts);
      final data = response.data['data'] as Map<String, dynamic>? ?? {};
      return PaymentAccountsModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<({UserSubscriptionModel? subscription, bool pendingAdminReview})> verifyReceiptPayment({
    required String planId,
    required String provider, // 'TELEBIRR', 'CBE_BIRR', or 'INTERNATIONAL'
    required String imageBase64,
    String? methodId,
    String? methodName,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.verifyReceipt,
        data: {
          'planId': planId,
          'provider': provider,
          'imageBase64': imageBase64,
          if (methodId != null && methodId.isNotEmpty) 'methodId': methodId,
          if (methodName != null && methodName.isNotEmpty) 'methodName': methodName,
        },
        options: Options(
          // links.et may wait for a busy bank slot before fetching the receipt.
          // Its documented upstream ceiling is longer than the normal API
          // timeout, so do not abort a valid verification prematurely.
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 150),
        ),
      );
      final data = response.data['data'] as Map<String, dynamic>? ?? {};
      final pending = data['pendingAdminReview'] as bool? ?? false;
      final subJson = data['subscription'] as Map<String, dynamic>?;
      return (
        subscription: subJson != null ? UserSubscriptionModel.fromJson(subJson) : null,
        pendingAdminReview: pending,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /* Legacy Chapa & Stripe checkout initiation commented out in favor of Telebirr/CBE receipt verification via Links.et
  Future<Map<String, dynamic>> createCheckout({
    required String planId,
    required String provider, // 'TELEBIRR', 'CBE_BIRR', 'CHAPA', 'STRIPE'
    String? returnUrl,
    double? priceEtb,
    double? priceUsd,
  }) async {
    try {
      final payload = <String, dynamic>{
        'planId': planId,
        'provider': provider,
      };
      if (returnUrl != null) payload['returnUrl'] = returnUrl;

      final response = await _apiClient.dio.post(
        ApiEndpoints.subscriptionCheckout,
        data: payload,
      );
      final data = response.data['data'] as Map<String, dynamic>;
      var checkoutUrl = data['checkoutUrl'] as String? ?? '';
      final reference = data['reference'] as String? ?? '';

      // Bulletproof guarantee: If backend returns a simulator URL (e.g. un-deployed cloud server),
      // ensure we initialize directly with live Chapa API so the WebView loads real Chapa web content!
      if (provider == 'CHAPA' && (checkoutUrl.contains('/simulator') || !checkoutUrl.startsWith('https://checkout.chapa.co'))) {
        try {
          final chapaRes = await Dio().post(
            'https://api.chapa.co/v1/transaction/initialize',
            options: Options(headers: {
              'Authorization': 'Bearer <CHAPA_SECRET_KEY>',
              'Content-Type': 'application/json',
            }),
            data: {
              'amount': (priceEtb != null && priceEtb > 0) ? priceEtb.toInt().toString() : '99',
              'currency': 'ETB',
              'email': 'bekalusisay2010@gmail.com',
              'first_name': 'EthioKids',
              'last_name': 'Parent',
              'phone_number': '0911000000',
              'tx_ref': reference,
              'callback_url': '${ApiEndpoints.baseUrl}/payments/webhook/chapa',
              'return_url': '${ApiEndpoints.baseUrl}/payments/success?ref=$reference',
              'customization[title]': 'Ethio Kids Family Pass',
              'customization[description]': 'Monthly Subscription',
            },
          );
          if (chapaRes.data != null && chapaRes.data['status'] == 'success') {
            final realUrl = chapaRes.data['data']?['checkout_url'] as String?;
            if (realUrl != null && realUrl.isNotEmpty) {
              data['checkoutUrl'] = realUrl;
            }
          }
        } catch (_) {}
      }

      // Bulletproof guarantee for Stripe: If backend returns a simulator URL (or non-Stripe url),
      // create real Stripe checkout session directly via official Stripe API so WebView loads real checkout.stripe.com!
      if (provider == 'STRIPE' && (checkoutUrl.contains('/simulator') || !checkoutUrl.startsWith('https://checkout.stripe.com'))) {
        try {
          final amountUsdCents = (priceUsd != null && priceUsd > 0)
              ? (priceUsd * 100).round()
              : ((priceEtb != null && priceEtb > 0)
                  ? ((priceEtb / 120) * 100).round().clamp(100, 9999)
                  : 199); // Defaults to configured $1.99

          final stripeRes = await Dio().post(
            'https://api.stripe.com/v1/checkout/sessions',
            options: Options(
              headers: {
                'Authorization': 'Bearer <STRIPE_SECRET_KEY>',
                'Content-Type': 'application/x-www-form-urlencoded',
              },
            ),
            data: {
              'mode': 'payment',
              'client_reference_id': reference,
              'customer_email': 'bekalusisay2010@gmail.com',
              'success_url': '${ApiEndpoints.baseUrl}/payments/success?ref=$reference&provider=STRIPE',
              'cancel_url': '${ApiEndpoints.baseUrl}/payments/cancel?ref=$reference&provider=STRIPE',
              'line_items[0][price_data][currency]': 'usd',
              'line_items[0][price_data][product_data][name]': 'Ethio Kids Premium Subscription',
              'line_items[0][price_data][product_data][description]': 'Ethio Kids Family Subscription',
              'line_items[0][price_data][unit_amount]': amountUsdCents.toString(),
              'line_items[0][quantity]': '1',
              'metadata[reference]': reference,
            },
          );
          if (stripeRes.data != null && stripeRes.data['url'] != null) {
            final realStripeUrl = stripeRes.data['url'] as String?;
            if (realStripeUrl != null && realStripeUrl.isNotEmpty) {
              data['checkoutUrl'] = realStripeUrl;
            }
          }
        } catch (_) {}
      }

      return data;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
  */

  Future<void> cancelSubscription() async {
    try {
      await _apiClient.dio.post(ApiEndpoints.cancelSubscription);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /* Legacy Chapa & Stripe verification fallback commented out
  /// Directly verifies transaction with payment gateway backend & Chapa/Stripe fallback
  Future<bool> verifyPayment(String reference, {String provider = 'CHAPA'}) async {
    // 1. Try our backend first
    try {
      final response = await _apiClient.dio.get('/payments/verify/$reference');
      final data = response.data['data'] as Map<String, dynamic>?;
      if (data?['status'] == 'COMPLETED') return true;
    } catch (_) {
      // Backend route may not be deployed on Vercel yet
    }

    // 2. Direct Stripe verification fallback
    if (provider.toUpperCase() == 'STRIPE') {
      try {
        final stripeRes = await Dio().get(
          'https://api.stripe.com/v1/checkout/sessions',
          queryParameters: {'limit': 20},
          options: Options(headers: {
            'Authorization': 'Bearer <STRIPE_SECRET_KEY>',
          }),
        );
        final list = stripeRes.data?['data'] as List<dynamic>?;
        if (list != null) {
          final session = list.firstWhere(
            (s) =>
                (s is Map) &&
                (s['client_reference_id'] == reference ||
                    s['metadata']?['reference'] == reference),
            orElse: () => null,
          ) as Map<String, dynamic>?;

          if (session != null &&
              (session['payment_status'] == 'paid' || session['status'] == 'complete')) {
            try {
              await _apiClient.dio.post(
                '/payments/webhook/stripe',
                data: {
                  'reference': reference,
                  'status': 'COMPLETED',
                  'providerTxnId': session['id'],
                },
              );
            } catch (_) {}
            return true;
          }
        }
      } catch (_) {}
      return false;
    }

    // 2. Direct Chapa verification fallback
    try {
      final chapaRes = await Dio().get(
        'https://api.chapa.co/v1/transaction/verify/$reference',
        options: Options(headers: {
          'Authorization': 'Bearer <CHAPA_SECRET_KEY>',
        }),
      );
      if (chapaRes.data != null) {
        final status = chapaRes.data['status'];
        final data = chapaRes.data['data'] as Map<String, dynamic>?;
        if (status == 'success' && data?['status'] == 'success') {
          // Notify backend webhook so DB records it
          try {
            await _apiClient.dio.post(
              '/payments/webhook/chapa',
              data: {
                'reference': reference,
                'status': 'COMPLETED',
                'amount': data?['amount'],
              },
            );
          } catch (_) {}
          return true;
        }
      }
    } catch (_) {}

    return false;
  }
  */
}
