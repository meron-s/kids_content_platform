import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../providers/creator_provider.dart';

class CreatorStatsScreen extends ConsumerWidget {
  const CreatorStatsScreen({super.key});

  String _formatCount(dynamic val) {
    final n = (val as num?)?.toInt() ?? 0;
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(appStringsProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final state = ref.watch(creatorProvider);

    final bgColor = isDark ? const Color(0xFF121212) : AppColors.background;
    final cardBg = isDark ? const Color(0xFF1E1E1E) : AppColors.surface;
    final cardBorder = isDark ? const Color(0xFF2A2A2A) : AppColors.border;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor =
        isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;

    final profile = state.profile;
    final stats = profile?['stats'] as Map<String, dynamic>?;

    final totalVideos =
        (stats?['totalVideos'] as num?)?.toInt() ?? state.videos.length;
    final published =
        (stats?['publishedVideos'] as num?)?.toInt() ??
        state.videos.where((v) => v.status == 'PUBLISHED').length;
    final inReview =
        (stats?['pendingReviewVideos'] as num?)?.toInt() ??
        state.videos.where((v) => v.status == 'PENDING_REVIEW').length;
    final totalViews = (stats?['totalViews'] as num?)?.toInt() ?? 0;
    final totalWatchMinutes =
        (stats?['totalWatchMinutes'] as num?)?.toInt() ?? 0;
    final totalWatchSec =
        (stats?['totalWatchSec'] as num?)?.toInt() ?? (totalWatchMinutes * 60);
    final totalWatchHours =
        (stats?['totalWatchHours'] as num?)?.toDouble() ??
        (totalWatchMinutes / 60.0);

    final demographics =
        stats?['audienceDemographics'] as Map<String, dynamic>?;
    final ageBands = demographics?['ageBands'] as Map<String, dynamic>? ?? {};
    final languages = demographics?['languages'] as Map<String, dynamic>? ?? {};

    final watchTimeFormatted = totalWatchHours >= 1.0
        ? '${totalWatchHours.toStringAsFixed(1)}h'
        : totalWatchMinutes > 0
            ? '${totalWatchMinutes}m'
            : '${totalWatchSec}s';

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF161616) : Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          tr.get('channel_stats'),
          style: GoogleFonts.outfit(
            color: textColor,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.refresh_rounded,
              color: isDark ? Colors.white70 : AppColors.textPrimary,
              size: 22,
            ),
            tooltip: tr.get('refresh'),
            onPressed: () =>
                ref.read(creatorProvider.notifier).loadCreatorData(),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.read(creatorProvider.notifier).loadCreatorData(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Clean Summary Strip
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr.get('stats_overview_subtitle'),
                      style: GoogleFonts.outfit(
                        color: subtextColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _summaryMetric(
                            label: tr.get('views'),
                            value: _formatCount(totalViews),
                            textColor: textColor,
                            subtextColor: subtextColor,
                          ),
                        ),
                        Container(width: 1, height: 28, color: cardBorder),
                        Expanded(
                          child: _summaryMetric(
                            label: tr.get('watch_time'),
                            value: watchTimeFormatted,
                            textColor: textColor,
                            subtextColor: subtextColor,
                          ),
                        ),
                        Container(width: 1, height: 28, color: cardBorder),
                        Expanded(
                          child: _summaryMetric(
                            label: tr.get('videos'),
                            value: _formatCount(totalVideos),
                            textColor: textColor,
                            subtextColor: subtextColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Audience Demographics Card
              _buildAudienceDemographicsCard(
                tr: tr,
                isDark: isDark,
                cardBg: cardBg,
                cardBorder: cardBorder,
                textColor: textColor,
                subtextColor: subtextColor,
                ageBands: ageBands,
                languages: languages,
              ),
              const SizedBox(height: 16),

              // Content Pipeline Card
              _buildContentPipelineCard(
                tr: tr,
                isDark: isDark,
                cardBg: cardBg,
                cardBorder: cardBorder,
                textColor: textColor,
                subtextColor: subtextColor,
                published: published,
                inReview: inReview,
                totalVideos: totalVideos,
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryMetric({
    required String label,
    required String value,
    required Color textColor,
    required Color subtextColor,
  }) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.outfit(
            color: textColor,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.outfit(
            color: subtextColor,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildAudienceDemographicsCard({
    required AppStrings tr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textColor,
    required Color subtextColor,
    required Map<String, dynamic> ageBands,
    required Map<String, dynamic> languages,
  }) {
    final groups = [
      (
        label: tr.get('age_group_toddler'),
        count: (ageBands['TODDLER'] as num?)?.toInt() ?? 0,
        color: const Color(0xFF42A5F5),
      ),
      (
        label: tr.get('age_group_preschool'),
        count: (ageBands['PRESCHOOL'] as num?)?.toInt() ?? 0,
        color: const Color(0xFF66BB6A),
      ),
      (
        label: tr.get('age_group_school_age'),
        count: (ageBands['SCHOOL_AGE'] as num?)?.toInt() ?? 0,
        color: const Color(0xFFFFA726),
      ),
      (
        label: tr.get('age_group_pre_teen'),
        count: (ageBands['PRE_TEEN'] as num?)?.toInt() ?? 0,
        color: const Color(0xFFAB47BC),
      ),
    ];

    final ageTotal = groups.fold<int>(0, (sum, g) => sum + g.count);

    final langMeta = [
      (key: 'am', label: tr.get('amharic'), color: const Color(0xFF66BB6A)),
      (key: 'om', label: tr.get('afaan_oromoo'), color: const Color(0xFF42A5F5)),
      (key: 'ti', label: tr.get('tigrigna'), color: const Color(0xFFFFA726)),
      (key: 'en', label: tr.get('english'), color: const Color(0xFFAB47BC)),
    ];
    final langEntries = langMeta
        .map(
          (m) => (
            label: m.label,
            color: m.color,
            count: (languages[m.key] as num?)?.toInt() ?? 0,
          ),
        )
        .where((e) => e.count > 0)
        .toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    final langTotal = langEntries.fold<int>(0, (sum, e) => sum + e.count);

    return _buildBreakdownCard(
      cardKey: const ValueKey('audience_demographics_card'),
      title: tr.get('audience_demographics'),
      summaryText: '${_formatCount(ageTotal)} ${tr.get('views')}',
      items: groups,
      total: ageTotal,
      isDark: isDark,
      cardBg: cardBg,
      cardBorder: cardBorder,
      textColor: textColor,
      subtextColor: subtextColor,
      footer: langTotal > 0
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Divider(color: cardBorder, height: 24),
                Text(
                  tr.get('language'),
                  style: GoogleFonts.outfit(
                    color: subtextColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 8,
                  children: langEntries.map((entry) {
                    final pct = ((entry.count / langTotal) * 100).round();
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: entry.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          entry.label,
                          style: GoogleFonts.outfit(
                            color: textColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '$pct%',
                          style: GoogleFonts.outfit(
                            color: subtextColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ],
            )
          : null,
    );
  }

  Widget _buildContentPipelineCard({
    required AppStrings tr,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textColor,
    required Color subtextColor,
    required int published,
    required int inReview,
    required int totalVideos,
  }) {
    final drafts = (totalVideos - published - inReview).clamp(0, totalVideos);
    final items = [
      (
        label: tr.get('published_public'),
        count: published,
        color: AppColors.primaryDark,
      ),
      (
        label: tr.get('in_review_pending'),
        count: inReview,
        color: Colors.amber.shade700,
      ),
      (
        label: tr.get('drafts_inactive'),
        count: drafts,
        color: subtextColor,
      ),
    ];

    return _buildBreakdownCard(
      cardKey: const ValueKey('content_pipeline_card'),
      title: tr.get('content_pipeline'),
      summaryText: '${_formatCount(totalVideos)} ${tr.get('videos')}',
      items: items,
      total: totalVideos,
      isDark: isDark,
      cardBg: cardBg,
      cardBorder: cardBorder,
      textColor: textColor,
      subtextColor: subtextColor,
    );
  }

  Widget _buildBreakdownCard({
    Key? cardKey,
    required String title,
    required String summaryText,
    required List<({String label, int count, Color color})> items,
    required int total,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textColor,
    required Color subtextColor,
    Widget? footer,
  }) {
    final activeItems = items.where((item) => item.count > 0).toList();
    final trackColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.surfaceSubtle;

    return Container(
      key: cardKey,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                summaryText,
                style: GoogleFonts.outfit(
                  color: subtextColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 6,
              child: activeItems.isNotEmpty
                  ? Row(
                      children: [
                        for (int i = 0; i < activeItems.length; i++) ...[
                          if (i > 0) const SizedBox(width: 2),
                          Expanded(
                            flex: activeItems[i].count,
                            child: Container(color: activeItems[i].color),
                          ),
                        ],
                      ],
                    )
                  : Container(color: trackColor),
            ),
          ),
          const SizedBox(height: 16),
          for (int i = 0; i < items.length; i++) ...[
            _breakdownRow(
              label: items[i].label,
              count: items[i].count,
              total: total,
              color: items[i].color,
              trackColor: trackColor,
              textColor: textColor,
              subtextColor: subtextColor,
            ),
            if (i < items.length - 1) const SizedBox(height: 12),
          ],
          ?footer,
        ],
      ),
    );
  }

  Widget _breakdownRow({
    required String label,
    required int count,
    required int total,
    required Color color,
    required Color trackColor,
    required Color textColor,
    required Color subtextColor,
  }) {
    final pct = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
    final pctLabel = total > 0 ? '${(pct * 100).round()}%' : '0%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.outfit(
                  color: textColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _formatCount(count),
              style: GoogleFonts.outfit(
                color: subtextColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 38,
              child: Text(
                pctLabel,
                textAlign: TextAlign.right,
                style: GoogleFonts.outfit(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            backgroundColor: trackColor,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 5,
          ),
        ),
      ],
    );
  }
}
