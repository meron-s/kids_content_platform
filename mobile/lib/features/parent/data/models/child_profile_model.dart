class ChildProfileModel {
  final String id;
  final String parentId;
  final String nickname;
  final String? avatarUrl;
  final String ageBand;
  final String languagePref;
  final int? dailyLimitMin;
  final String? bedtimeStart;
  final String? bedtimeEnd;
  final List<String> blockedCategoryIds;
  final List<String> blockedVideoIds;
  final bool isActive;

  ChildProfileModel({
    required this.id,
    required this.parentId,
    required this.nickname,
    this.avatarUrl,
    required this.ageBand,
    this.languagePref = 'am',
    this.dailyLimitMin,
    this.bedtimeStart,
    this.bedtimeEnd,
    this.blockedCategoryIds = const [],
    this.blockedVideoIds = const [],
    this.isActive = true,
  });

  ChildProfileModel copyWith({
    String? id,
    String? parentId,
    String? nickname,
    String? avatarUrl,
    String? ageBand,
    String? languagePref,
    int? dailyLimitMin,
    bool clearDailyLimit = false,
    String? bedtimeStart,
    String? bedtimeEnd,
    List<String>? blockedCategoryIds,
    List<String>? blockedVideoIds,
    bool? isActive,
  }) {
    return ChildProfileModel(
      id: id ?? this.id,
      parentId: parentId ?? this.parentId,
      nickname: nickname ?? this.nickname,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      ageBand: ageBand ?? this.ageBand,
      languagePref: languagePref ?? this.languagePref,
      dailyLimitMin: clearDailyLimit ? null : (dailyLimitMin ?? this.dailyLimitMin),
      bedtimeStart: bedtimeStart ?? this.bedtimeStart,
      bedtimeEnd: bedtimeEnd ?? this.bedtimeEnd,
      blockedCategoryIds: blockedCategoryIds ?? this.blockedCategoryIds,
      blockedVideoIds: blockedVideoIds ?? this.blockedVideoIds,
      isActive: isActive ?? this.isActive,
    );
  }

  factory ChildProfileModel.fromJson(Map<String, dynamic> json) {
    final rawLimit = (json['dailyLimitMin'] as num?)?.toInt();
    return ChildProfileModel(
      id: json['id'] as String? ?? '',
      parentId: json['parentId'] as String? ?? '',
      nickname: json['nickname'] as String? ?? 'Child',
      avatarUrl: json['avatarUrl'] as String?,
      ageBand: json['ageBand'] as String? ?? 'PRESCHOOL',
      languagePref: json['languagePref'] as String? ?? 'am',
      dailyLimitMin: (rawLimit == null || rawLimit <= 0) ? null : rawLimit,
      bedtimeStart: json['bedtimeStart'] as String?,
      bedtimeEnd: json['bedtimeEnd'] as String?,
      blockedCategoryIds: (json['blockedCategoryIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      blockedVideoIds: (json['blockedVideoIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'nickname': nickname,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'ageBand': ageBand,
      'languagePref': languagePref,
      'dailyLimitMin': dailyLimitMin,
      if (bedtimeStart != null) 'bedtimeStart': bedtimeStart,
      if (bedtimeEnd != null) 'bedtimeEnd': bedtimeEnd,
      'blockedCategoryIds': blockedCategoryIds,
      'blockedVideoIds': blockedVideoIds,
    };
  }
}
