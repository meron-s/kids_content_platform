class CreatorVideoModel {
  final String id;
  final String title;
  final String? description;
  final String videoType;
  final String ageBand;
  final String language;
  final String status;
  final String? thumbnailUrl;
  final List<String> tags;
  final int viewsCount;
  final int likesCount;
  final int durationSeconds;
  final DateTime createdAt;

  CreatorVideoModel({
    required this.id,
    required this.title,
    this.description,
    this.videoType = 'LONG_FORM',
    this.ageBand = 'PRESCHOOL',
    this.language = 'am',
    required this.status,
    this.thumbnailUrl,
    this.tags = const [],
    this.viewsCount = 0,
    this.likesCount = 0,
    this.durationSeconds = 0,
    required this.createdAt,
  });

  factory CreatorVideoModel.fromJson(Map<String, dynamic> json) {
    return CreatorVideoModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Untitled',
      description: json['description'] as String?,
      videoType: json['videoType'] as String? ?? 'LONG_FORM',
      ageBand: json['ageBand'] as String? ?? 'PRESCHOOL',
      language: json['language'] as String? ?? 'am',
      status: json['status'] as String? ?? 'DRAFT',
      thumbnailUrl: json['thumbnailUrl'] as String?,
      tags:
          (json['tags'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      viewsCount: (json['viewsCount'] as num?)?.toInt() ?? 0,
      likesCount: (json['likesCount'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
