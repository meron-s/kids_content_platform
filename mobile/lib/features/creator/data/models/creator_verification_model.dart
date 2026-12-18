import '../../../../core/localization/translations.dart';

class CreatorDocumentModel {
  final String id;
  final String documentType;
  final String fileUrl;
  final String status; // 'PENDING', 'VERIFIED', 'REJECTED'
  final String? rejectionReason;
  final DateTime? reviewedAt;
  final DateTime? createdAt;

  const CreatorDocumentModel({
    required this.id,
    required this.documentType,
    required this.fileUrl,
    required this.status,
    this.rejectionReason,
    this.reviewedAt,
    this.createdAt,
  });

  bool get isVerified => status == 'VERIFIED';
  bool get isPending => status == 'PENDING';
  bool get isRejected => status == 'REJECTED';

  String localizedType(AppStrings tr) {
    if (documentType == 'NATIONAL_ID') {
      return tr.get('national_id_document_title');
    }
    return documentType.replaceAll('_', ' ');
  }

  factory CreatorDocumentModel.fromJson(Map<String, dynamic> json) {
    return CreatorDocumentModel(
      id: json['id'] as String? ?? '',
      documentType: json['documentType'] as String? ?? 'NATIONAL_ID',
      fileUrl: json['fileUrl'] as String? ?? '',
      status: json['status'] as String? ?? 'PENDING',
      rejectionReason: json['rejectionReason'] as String?,
      reviewedAt: json['reviewedAt'] != null
          ? DateTime.tryParse(json['reviewedAt'].toString())
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class CreatorVerificationStatusModel {
  final String creatorId;
  final String displayName;
  final String status; // 'PENDING_REVIEW', 'APPROVED', 'REJECTED', 'SUSPENDED'
  final bool isVerified;
  final bool hasGovId;
  final bool hasVerifiedGovId;
  final bool hasPendingGovId;
  final bool canSubmit;
  final List<CreatorDocumentModel> documents;

  const CreatorVerificationStatusModel({
    required this.creatorId,
    required this.displayName,
    required this.status,
    required this.isVerified,
    required this.hasGovId,
    this.hasVerifiedGovId = false,
    this.hasPendingGovId = false,
    required this.canSubmit,
    this.documents = const [],
  });

  factory CreatorVerificationStatusModel.fromJson(Map<String, dynamic> json) {
    final docsList = (json['documents'] as List<dynamic>?)
            ?.map((e) => CreatorDocumentModel.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];

    return CreatorVerificationStatusModel(
      creatorId: json['creatorId'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      status: json['status'] as String? ?? 'PENDING_REVIEW',
      isVerified: json['isVerified'] as bool? ?? false,
      hasGovId: json['hasGovId'] as bool? ??
          docsList.any((d) => d.documentType == 'NATIONAL_ID'),
      hasVerifiedGovId: json['hasVerifiedGovId'] as bool? ??
          docsList.any((d) => d.documentType == 'NATIONAL_ID' && d.isVerified),
      hasPendingGovId: json['hasPendingGovId'] as bool? ??
          docsList.any((d) => d.documentType == 'NATIONAL_ID' && d.isPending),
      canSubmit: json['canSubmit'] as bool? ?? false,
      documents: docsList,
    );
  }
}
