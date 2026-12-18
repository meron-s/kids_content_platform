class SubscriptionPlanModel {
  final String id;
  final String name;
  final String slug;
  final String? description;
  final String interval; // 'MONTHLY', 'QUARTERLY', 'ANNUAL'
  final double priceEtb;
  final double? priceUsd;
  final int trialDays;
  final int maxDevices;
  final int maxChildren;
  final List<String> features;
  final bool isActive;

  const SubscriptionPlanModel({
    required this.id,
    required this.name,
    required this.slug,
    this.description,
    required this.interval,
    required this.priceEtb,
    this.priceUsd,
    this.trialDays = 0,
    this.maxDevices = 2,
    this.maxChildren = 4,
    this.features = const [],
    this.isActive = true,
  });

  factory SubscriptionPlanModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionPlanModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      description: json['description'] as String?,
      interval: json['interval'] as String? ?? 'MONTHLY',
      priceEtb: (json['priceEtb'] as num?)?.toDouble() ?? 0.0,
      priceUsd: (json['priceUsd'] as num?)?.toDouble(),
      trialDays: (json['trialDays'] as num?)?.toInt() ?? 0,
      maxDevices: (json['maxDevices'] as num?)?.toInt() ?? 2,
      maxChildren: (json['maxChildren'] as num?)?.toInt() ?? 4,
      features: (json['features'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      isActive: json['isActive'] as bool? ?? true,
    );
  }
}

class UserSubscriptionModel {
  final String id;
  final String planName;
  final String slug;
  final String interval;
  final double priceEtb;
  final List<String> features;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool autoRenew;
  final String status;
  final int daysRemaining;
  final bool hasActiveSubscription;

  const UserSubscriptionModel({
    required this.id,
    required this.planName,
    required this.slug,
    required this.interval,
    required this.priceEtb,
    this.features = const [],
    this.startDate,
    this.endDate,
    this.autoRenew = true,
    required this.status,
    required this.daysRemaining,
    required this.hasActiveSubscription,
  });

  factory UserSubscriptionModel.fromJson(Map<String, dynamic> json) {
    final subData = json['subscription'] as Map<String, dynamic>?;
    final hasActive = json['hasActiveSubscription'] as bool? ?? false;
    final daysRemaining = (json['daysRemaining'] as num?)?.toInt() ?? 0;
    final status = json['status'] as String? ?? 'INACTIVE';

    if (subData == null) {
      return UserSubscriptionModel(
        id: '',
        planName: 'Free',
        slug: 'free',
        interval: 'MONTHLY',
        priceEtb: 0.0,
        status: status,
        daysRemaining: 0,
        hasActiveSubscription: false,
      );
    }

    return UserSubscriptionModel(
      id: subData['id'] as String? ?? '',
      planName: subData['planName'] as String? ?? 'Premium',
      slug: subData['slug'] as String? ?? 'premium',
      interval: subData['interval'] as String? ?? 'MONTHLY',
      priceEtb: (subData['priceEtb'] as num?)?.toDouble() ?? 0.0,
      features: (subData['features'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      startDate: subData['startDate'] != null
          ? DateTime.tryParse(subData['startDate'].toString())
          : null,
      endDate: subData['endDate'] != null
          ? DateTime.tryParse(subData['endDate'].toString())
          : null,
      autoRenew: subData['autoRenew'] as bool? ?? true,
      status: subData['status'] as String? ?? status,
      daysRemaining: daysRemaining,
      hasActiveSubscription: hasActive,
    );
  }
}

class InternationalPaymentAccountModel {
  final String id;
  final String name;
  final String accountNumber;
  final String accountName;
  final String instructions;
  final String logoUrl;

  const InternationalPaymentAccountModel({
    this.id = '',
    this.name = '',
    this.accountNumber = '',
    this.accountName = '',
    this.instructions = '',
    this.logoUrl = '',
  });

  factory InternationalPaymentAccountModel.fromJson(Map<String, dynamic> json) {
    return InternationalPaymentAccountModel(
      id: (json['id'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      accountNumber: (json['accountNumber'] as String? ?? '').trim(),
      accountName: (json['accountName'] as String? ?? '').trim(),
      instructions: (json['instructions'] as String? ?? '').trim(),
      logoUrl: (json['logoUrl'] as String? ?? '').trim(),
    );
  }
}

class PaymentAccountsModel {
  final String telebirrAccount;
  final String telebirrAccountName;
  final String telebirrLogoUrl;
  final String cbeAccount;
  final String cbeAccountName;
  final String cbeLogoUrl;
  final List<InternationalPaymentAccountModel> internationalAccounts;

  const PaymentAccountsModel({
    this.telebirrAccount = '',
    this.telebirrAccountName = '',
    this.telebirrLogoUrl = '',
    this.cbeAccount = '',
    this.cbeAccountName = '',
    this.cbeLogoUrl = '',
    this.internationalAccounts = const [],
  });

  bool get hasTelebirr => telebirrAccount.trim().isNotEmpty;
  bool get hasCbe => cbeAccount.trim().isNotEmpty;
  bool get hasInternational => internationalAccounts.isNotEmpty;

  factory PaymentAccountsModel.fromJson(Map<String, dynamic> json) {
    final rawIntl = json['internationalAccounts'] as List<dynamic>? ?? const [];
    final intlList = rawIntl
        .whereType<Map<String, dynamic>>()
        .map(InternationalPaymentAccountModel.fromJson)
        .where((e) => e.name.isNotEmpty && e.accountNumber.isNotEmpty)
        .toList();

    return PaymentAccountsModel(
      telebirrAccount: (json['telebirrAccount'] as String? ?? '').trim(),
      telebirrAccountName: (json['telebirrAccountName'] as String? ?? '').trim(),
      telebirrLogoUrl: (json['telebirrLogoUrl'] as String? ?? '').trim(),
      cbeAccount: (json['cbeAccount'] as String? ?? '').trim(),
      cbeAccountName: (json['cbeAccountName'] as String? ?? '').trim(),
      cbeLogoUrl: (json['cbeLogoUrl'] as String? ?? '').trim(),
      internationalAccounts: intlList,
    );
  }
}
