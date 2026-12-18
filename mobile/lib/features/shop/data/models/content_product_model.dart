class ShopVideoItemModel {
  final String id;
  final String title;
  final String? thumbnailUrl;
  final int durationSec;
  final String ageBand;
  final String monetization;

  const ShopVideoItemModel({
    required this.id,
    required this.title,
    this.thumbnailUrl,
    this.durationSec = 0,
    this.ageBand = 'PRESCHOOL',
    this.monetization = 'FREE',
  });

  factory ShopVideoItemModel.fromJson(Map<String, dynamic> json) {
    return ShopVideoItemModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      thumbnailUrl: json['thumbnailUrl'] as String?,
      durationSec: (json['durationSec'] as num?)?.toInt() ?? 0,
      ageBand: json['ageBand'] as String? ?? 'PRESCHOOL',
      monetization: json['monetization'] as String? ?? 'FREE',
    );
  }
}

class ContentProductModel {
  final String id;
  final String? creatorId;
  final String? creatorName;
  final String? creatorAvatar;
  final bool creatorVerified;
  final String title;
  final String slug;
  final String? description;
  final String productType; // 'SINGLE_VIDEO', 'VIDEO_COLLECTION', 'STORY_COLLECTION', 'LEARNING_PACKAGE', 'CONTENT_BUNDLE'
  final double priceEtb;
  final double? priceUsd;
  final String? thumbnailUrl;
  final List<String> itemIds;
  final List<ShopVideoItemModel> items;
  final int itemCount;
  final bool isActive;
  final DateTime? createdAt;

  const ContentProductModel({
    required this.id,
    this.creatorId,
    this.creatorName,
    this.creatorAvatar,
    this.creatorVerified = false,
    required this.title,
    required this.slug,
    this.description,
    required this.productType,
    required this.priceEtb,
    this.priceUsd,
    this.thumbnailUrl,
    this.itemIds = const [],
    this.items = const [],
    this.itemCount = 0,
    this.isActive = true,
    this.createdAt,
  });

  String get typeDisplayLabel {
    switch (productType) {
      case 'LEARNING_PACKAGE':
        return 'Learning Series';
      case 'STORY_COLLECTION':
        return 'Story Collection';
      case 'CONTENT_BUNDLE':
        return 'Mega Bundle';
      case 'VIDEO_COLLECTION':
        return 'Video Series';
      case 'SINGLE_VIDEO':
        return 'Standalone Video';
      default:
        return 'Package';
    }
  }

  factory ContentProductModel.fromJson(Map<String, dynamic> json) {
    final creator = json['creator'] as Map<String, dynamic>?;
    final itemsRaw = json['items'] as List<dynamic>? ?? [];

    return ContentProductModel(
      id: json['id'] as String? ?? '',
      creatorId: json['creatorId'] as String?,
      creatorName: creator?['displayName'] as String?,
      creatorAvatar: creator?['avatarUrl'] as String?,
      creatorVerified: creator?['isVerified'] == true || creator?['status'] == 'APPROVED',
      title: json['title'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      description: json['description'] as String?,
      productType: json['productType'] as String? ?? 'CONTENT_BUNDLE',
      priceEtb: (json['priceEtb'] as num?)?.toDouble() ?? 0.0,
      priceUsd: (json['priceUsd'] as num?)?.toDouble(),
      thumbnailUrl: json['thumbnailUrl'] as String?,
      itemIds: (json['itemIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      items: itemsRaw
          .map((e) => ShopVideoItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      itemCount: (json['itemCount'] as num?)?.toInt() ?? 0,
      isActive: json['isActive'] as bool? ?? true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
    );
  }
}

class ContentPurchaseModel {
  final String id;
  final String productId;
  final ContentProductModel product;
  final String? transactionReference;
  final String? transactionProvider;
  final double? transactionAmount;
  final DateTime entitlementGrantedAt;
  final DateTime? expiresAt;

  const ContentPurchaseModel({
    required this.id,
    required this.productId,
    required this.product,
    this.transactionReference,
    this.transactionProvider,
    this.transactionAmount,
    required this.entitlementGrantedAt,
    this.expiresAt,
  });

  factory ContentPurchaseModel.fromJson(Map<String, dynamic> json) {
    final prodJson = json['product'] as Map<String, dynamic>? ?? {};
    final txnJson = json['transaction'] as Map<String, dynamic>?;

    return ContentPurchaseModel(
      id: json['id'] as String? ?? '',
      productId: json['productId'] as String? ?? '',
      product: ContentProductModel.fromJson(prodJson),
      transactionReference: txnJson?['reference'] as String?,
      transactionProvider: txnJson?['provider'] as String?,
      transactionAmount: (txnJson?['amount'] as num?)?.toDouble(),
      entitlementGrantedAt: json['entitlementGrantedAt'] != null
          ? DateTime.tryParse(json['entitlementGrantedAt'] as String) ??
              DateTime.now()
          : DateTime.now(),
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'] as String)
          : null,
    );
  }
}
