
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../parent/presentation/providers/parent_provider.dart';
import '../../../subscription/presentation/providers/subscription_provider.dart';

class AppLoadingScreen extends ConsumerStatefulWidget {
  const AppLoadingScreen({super.key});

  @override
  ConsumerState<AppLoadingScreen> createState() => _AppLoadingScreenState();
}

class _AppLoadingScreenState extends ConsumerState<AppLoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loaderController;
  late final Animation<double> _loaderProgress;

  @override
  void initState() {
    super.initState();

    _loaderController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _loaderProgress = CurvedAnimation(
      parent: _loaderController,
      curve: Curves.easeInOutCubic,
    );

    _loaderController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startInitializationAndNavigate();
    });
  }

  Future<void> _startInitializationAndNavigate() async {
    await Future.wait([
      Future.delayed(const Duration(milliseconds: 1800)),
      ref.read(authProvider.notifier).initialized,
    ]);

    if (!mounted) return;

    final authState = ref.read(authProvider);

    if (!authState.isAuthenticated) {
      context.go('/login');
      return;
    }

    if (authState.user?.role == 'CREATOR') {
      context.go('/creator-studio');
      return;
    }

    final parentNotifier = ref.read(parentProvider.notifier);
    await Future.wait([
      ref.read(subscriptionProvider.notifier).loadSubscriptionData(),
      if (ref.read(parentProvider).children.isEmpty)
        parentNotifier.loadChildren(showLoading: false),
    ]);
    if (!mounted) return;

    final hasActiveSub = ref.read(subscriptionProvider).hasActiveSubscription;
    if (!hasActiveSub) {
      context.go('/subscription-pay');
      return;
    }

    final children = ref.read(parentProvider).children;
    if (children.length == 1) {
      await parentNotifier.selectActiveChild(children.first);
      if (!mounted) return;
      context.go('/kids-home');
    } else if (children.isEmpty) {
      context.go('/kids-home');
    } else {
      context.go('/select-child');
    }
  }

  @override
  void dispose() {
    _loaderController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: AnimatedBuilder(
              animation: _loaderProgress,
              builder: (context, _) {
                final progress = _loaderProgress.value.clamp(0.0, 1.0);

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final totalWidth = constraints.maxWidth;
                    const trackHeight = 16.0;
                    const knobSize = 26.0;

                    final filledWidth = totalWidth * progress;
                    final knobLeft = ((totalWidth - knobSize) * progress)
                        .clamp(0.0, totalWidth - knobSize);

                    return SizedBox(
                      height: knobSize + 4,
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          // Background Track
                          Container(
                            width: totalWidth,
                            height: trackHeight,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2F1FB),
                              borderRadius: BorderRadius.circular(
                                trackHeight / 2,
                              ),
                            ),
                          ),

                          // Animated Progress Fill
                          if (filledWidth > 0)
                            Container(
                              width: filledWidth,
                              height: trackHeight,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  trackHeight / 2,
                                ),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF1E9FE3),
                                    Color(0xFF5ACBFD),
                                    Color(0xFF81D4FA),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF2196F3)
                                        .withValues(alpha: 0.35),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),

                          // Moving Loader Handle
                          Positioned(
                            left: knobLeft,
                            child: Container(
                              width: knobSize,
                              height: knobSize,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF0D47A1),
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF2196F3)
                                        .withValues(alpha: 0.45),
                                    blurRadius: 8,
                                    spreadRadius: 1,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.star_rounded,
                                  size: 15,
                                  color: Color(0xFFFFB703),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
