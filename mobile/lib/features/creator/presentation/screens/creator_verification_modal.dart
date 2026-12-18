import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/network/api_exceptions.dart';
import '../providers/creator_provider.dart';
import '../../data/models/creator_verification_model.dart';

class CreatorVerificationModal extends ConsumerStatefulWidget {
  const CreatorVerificationModal({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const CreatorVerificationModal(),
    );
  }

  @override
  ConsumerState<CreatorVerificationModal> createState() =>
      _CreatorVerificationModalState();
}

class _CreatorVerificationModalState
    extends ConsumerState<CreatorVerificationModal> {
  final ImagePicker _picker = ImagePicker();
  bool _isUploadingDoc = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(creatorProvider.notifier).refreshVerificationStatus();
    });
  }

  Future<void> _pickAndUploadDocument(String documentType) async {
    final tr = ref.read(appStringsProvider);

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: AppColors.primary),
                title: Text(tr.get('take_photo_doc'), style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: AppColors.secondary),
                title: Text(tr.get('choose_from_gallery'), style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;

    final pickedFile = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1600,
    );

    if (pickedFile == null) return;

    setState(() => _isUploadingDoc = true);

    try {
      final bytes = await File(pickedFile.path).readAsBytes();
      final base64String = base64Encode(bytes);
      final ext = pickedFile.path.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
      final mime = 'image/$ext';
      final mediaData = 'data:$mime;base64,$base64String';

      final success = await ref
          .read(creatorProvider.notifier)
          .uploadVerificationDocument(
            documentType: documentType,
            mediaData: mediaData,
            contentType: mime,
          );

      if (!mounted) return;
      setState(() => _isUploadingDoc = false);

      if (success) {
        AppToast.showSuccess(context, tr.get('document_uploaded_success'));
      } else {
        final err = ref.read(creatorProvider).errorMessage;
        AppToast.showError(
          context,
          (err != null && err.isNotEmpty) ? err : tr.get('error'),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingDoc = false);
        AppToast.showError(context, ApiException.extractMessage(e));
      }
    }
  }

  Future<void> _handleSubmitVerification() async {
    final tr = ref.read(appStringsProvider);
    setState(() => _isUploadingDoc = true);
    final success = await ref.read(creatorProvider.notifier).submitVerification();
    if (!mounted) return;
    setState(() => _isUploadingDoc = false);

    if (success) {
      AppToast.showSuccess(context, tr.get('verification_submitted_success'));
    } else {
      final err = ref.read(creatorProvider).errorMessage;
      AppToast.showError(
        context,
        (err != null && err.isNotEmpty) ? err : tr.get('verification_submit_failed'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final creatorState = ref.watch(creatorProvider);
    final vStatus = creatorState.verificationStatus;

    final cardBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final dividerColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;

    final isVerified = vStatus?.isVerified ?? false;
    final isPendingReview = vStatus?.status == 'PENDING_REVIEW';
    final isRejected = vStatus?.status == 'REJECTED';

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF121212) : AppColors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Modal drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),

            // Top Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.verified_user_rounded,
                      color: AppColors.primaryDark,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr.get('creator_identity_verification'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        Text(
                          tr.get('verification_status'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: subtextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: subtextColor),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: dividerColor),

            // Scrollable Content
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Status Alert Card
                    _buildStatusBanner(
                      isVerified: isVerified,
                      isPendingReview: isPendingReview,
                      isRejected: isRejected,
                      isDark: isDark,
                      textColor: textColor,
                    ),
                    const SizedBox(height: 20),

                    // When already verified by Admin, show only approved status banner text (no upload/change UI)
                    if (!isVerified) ...[
                      Text(
                        tr.get('required_verification_documents'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tr.get('upload_kyc_subtitle'),
                        style: TextStyle(
                          fontSize: 12,
                          color: subtextColor,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Upload National ID Card (Only National ID required)
                      _buildDocUploadCard(
                        title: tr.get('national_id'),
                        subtitle: tr.get('upload_kyc_signup_hint'),
                        icon: Icons.badge_rounded,
                        documentType: 'NATIONAL_ID',
                        isVerifiedDoc: vStatus?.hasVerifiedGovId ?? false,
                        isPendingDoc: vStatus?.hasPendingGovId ?? false,
                        isDark: isDark,
                        cardBg: cardBg,
                        textColor: textColor,
                        subtextColor: subtextColor,
                        uploadLabel: tr.get('upload'),
                        onUpload: () => _pickAndUploadDocument('NATIONAL_ID'),
                      ),
                      const SizedBox(height: 20),

                      // Uploaded Documents List
                      if (vStatus != null && vStatus.documents.isNotEmpty) ...[
                        Text(
                          '${tr.get('uploaded_documents')} (${vStatus.documents.length})',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...vStatus.documents.map(
                          (doc) => _buildDocumentItem(
                            doc: doc,
                            tr: tr,
                            isDark: isDark,
                            cardBg: cardBg,
                            textColor: textColor,
                            subtextColor: subtextColor,
                            dividerColor: dividerColor,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ],

                    // Submit Verification Button
                    if (!isVerified) ...[
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        onPressed: (_isUploadingDoc || isPendingReview || !(vStatus?.canSubmit ?? false))
                            ? null
                            : _handleSubmitVerification,
                        child: _isUploadingDoc
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: AppColors.textPrimary,
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isPendingReview ? Icons.hourglass_top_rounded : Icons.check_circle_outline_rounded,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    isPendingReview
                                        ? tr.get('verification_under_review')
                                        : tr.get('submit_verification_review'),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ],
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBanner({
    required bool isVerified,
    required bool isPendingReview,
    required bool isRejected,
    required bool isDark,
    required Color textColor,
  }) {
    final tr = ref.watch(appStringsProvider);
    if (isVerified) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E351A) : AppColors.primaryLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primaryDark),
        ),
        child: Row(
          children: [
            const Icon(Icons.verified_rounded, color: AppColors.primaryDark, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.get('verified_creator'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tr.get('kyc_files_approved'),
                    style: TextStyle(fontSize: 12, color: textColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (isPendingReview) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFB300).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFB300)),
        ),
        child: Row(
          children: [
            const Icon(Icons.hourglass_top_rounded, color: Color(0xFFFF8F00), size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.get('verification_under_review'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFFF8F00),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tr.get('upload_kyc_subtitle'),
                    style: TextStyle(fontSize: 12, color: textColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (isRejected) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.accent),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.accent, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.get('rejected'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tr.get('upload_kyc_subtitle'),
                    style: TextStyle(fontSize: 12, color: textColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.secondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.secondary),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.secondary, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr.get('verification_required_desc'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocUploadCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required String documentType,
    required bool isVerifiedDoc,
    required bool isPendingDoc,
    required bool isDark,
    required Color cardBg,
    required Color textColor,
    required Color subtextColor,
    required String uploadLabel,
    required VoidCallback onUpload,
  }) {
    final accentColor = isVerifiedDoc
        ? AppColors.primaryDark
        : isPendingDoc
            ? const Color(0xFFFF8F00)
            : subtextColor;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isVerifiedDoc
              ? AppColors.primaryDark
              : isPendingDoc
                  ? const Color(0xFFFFB300)
                  : (isDark ? const Color(0xFF2E2E2E) : AppColors.border),
          width: (isVerifiedDoc || isPendingDoc) ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (isVerifiedDoc || isPendingDoc)
                  ? accentColor.withValues(alpha: 0.15)
                  : (isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: accentColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ),
                    if (isVerifiedDoc) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.check_circle_rounded, size: 15, color: AppColors.primaryDark),
                    ] else if (isPendingDoc) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.hourglass_top_rounded, size: 15, color: Color(0xFFFF8F00)),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11, color: subtextColor),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: (isVerifiedDoc || isPendingDoc) ? accentColor : textColor,
              side: BorderSide(
                color: (isVerifiedDoc || isPendingDoc) ? accentColor : AppColors.border,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onPressed: onUpload,
            child: Text(
              uploadLabel,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentItem({
    required CreatorDocumentModel doc,
    required AppStrings tr,
    required bool isDark,
    required Color cardBg,
    required Color textColor,
    required Color subtextColor,
    required Color dividerColor,
  }) {
    Color statusColor;
    String statusLabel;
    IconData statusIcon;

    if (doc.isVerified) {
      statusColor = AppColors.primaryDark;
      statusLabel = tr.get('verified');
      statusIcon = Icons.check_circle_rounded;
    } else if (doc.isRejected) {
      statusColor = AppColors.accent;
      statusLabel = tr.get('rejected');
      statusIcon = Icons.cancel_rounded;
    } else {
      statusColor = const Color(0xFFFF9800);
      statusLabel = tr.get('pending');
      statusIcon = Icons.hourglass_top_rounded;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: dividerColor),
      ),
      child: Row(
        children: [
          Icon(Icons.description_outlined, color: subtextColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.localizedType(tr),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                if (doc.rejectionReason != null && doc.rejectionReason!.isNotEmpty)
                  Text(
                    tr.get('rejection_reason_prefix', {'reason': doc.rejectionReason!}),
                    style: const TextStyle(fontSize: 11, color: AppColors.accent),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(statusIcon, size: 12, color: statusColor),
                const SizedBox(width: 4),
                Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: statusColor,
                  ),
                ),
              ],
            ),
          ),
          if (!doc.isVerified) ...[
            const SizedBox(width: 6),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.grey),
              onPressed: () async {
                await ref
                    .read(creatorProvider.notifier)
                    .deleteVerificationDocument(doc.id);
              },
            ),
          ],
        ],
      ),
    );
  }
}
