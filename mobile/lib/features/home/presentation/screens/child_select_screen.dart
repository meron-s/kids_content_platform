import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/age_band_badge.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../parent/presentation/providers/parent_provider.dart';

class ChildSelectScreen extends ConsumerStatefulWidget {
  const ChildSelectScreen({super.key});

  @override
  ConsumerState<ChildSelectScreen> createState() => _ChildSelectScreenState();
}

class _ChildSelectScreenState extends ConsumerState<ChildSelectScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final parentState = ref.read(parentProvider);
      if (parentState.children.isEmpty && !parentState.isLoading) {
        ref.read(parentProvider.notifier).loadChildren();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final tr = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (authState.user?.role == 'CREATOR') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.go('/creator-studio');
      });
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    final parentState = ref.watch(parentProvider);
    final textColor = theme.colorScheme.onSurface;
    final subtextColor = textColor.withValues(alpha: 0.65);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          tr.get('whos_watching'),
          style: TextStyle(fontWeight: FontWeight.w800, color: textColor),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.logout_rounded, color: subtextColor),
            tooltip: tr.get('log_out'),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) {
                context.go('/login');
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings_rounded, color: AppColors.primaryDark),
            tooltip: tr.get('settings_and_controls'),
            onPressed: () {
              if (context.mounted) {
                context.push('/parent-dashboard');
              }
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(parentProvider.notifier).loadChildren(showLoading: false),
        color: AppColors.primary,
        child: (parentState.isLoading && parentState.children.isEmpty)
            ? const ChildProfileGridSkeleton()
            : parentState.children.isEmpty
                ? ListView(
                    children: [
                      SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.child_care_rounded, size: 72, color: subtextColor),
                            const SizedBox(height: 16),
                            Text(
                              tr.get('no_children_yet'),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.textPrimary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              onPressed: () {
                                if (context.mounted) {
                                  context.push('/parent-dashboard');
                                }
                              },
                              child: Text(
                                tr.get('add_child_profile'),
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          tr.get('choose_profile'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: subtextColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 28),
                        Expanded(
                          child: GridView.builder(
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 20,
                              crossAxisSpacing: 20,
                              childAspectRatio: 0.85,
                            ),
                            itemCount: parentState.children.length,
                            itemBuilder: (context, index) {
                              final child = parentState.children[index];
                              final color = AppColors.getAgeBandColor(child.ageBand);
                              final avatarUrl = child.avatarUrl?.trim() ?? '';

                              return InkWell(
                                borderRadius: BorderRadius.circular(24),
                                onTap: () async {
                                  await ref
                                      .read(parentProvider.notifier)
                                      .selectActiveChild(child);
                                  if (context.mounted) {
                                    context.go('/kids-home');
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: theme.cardColor.withValues(alpha: isDark ? 0.98 : 0.94),
                                    borderRadius: BorderRadius.circular(28),
                                    border: Border.all(
                                      color: color.withValues(alpha: 0.34),
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
                                        blurRadius: 20,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 92,
                                        height: 92,
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: color.withValues(alpha: 0.12),
                                          border: Border.all(color: color.withValues(alpha: 0.42), width: 1.5),
                                        ),
                                        child: ClipOval(
                                          child: avatarUrl.isNotEmpty
                                              ? Image.network(
                                                  ApiEndpoints.resolveUrl(avatarUrl),
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, _, _) => Icon(Icons.face_rounded, size: 46, color: color),
                                                )
                                              : Icon(Icons.face_rounded, size: 46, color: color),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.10),
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: Text(
                                        child.nickname,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                          color: textColor,
                                        ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      AgeBandBadge(ageBand: child.ageBand),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}
