import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../router/app_router.dart';

enum ToastType {
  info,
  success,
  error,
}

/// A modern, beautiful top-toast banner utility with zero icons and smooth entrance.
class AppToast {
  static OverlayEntry? _activeEntry;
  static Timer? _activeTimer;
  static _TopToastWidgetState? _activeState;

  static void show(
    BuildContext? context,
    String message, {
    ToastType type = ToastType.info,
    Duration duration = const Duration(milliseconds: 3200),
  }) {
    final ctx = context ?? rootNavigatorKey.currentContext;
    if (ctx == null) return;

    final overlay = Overlay.maybeOf(ctx, rootOverlay: true);
    if (overlay == null) return;

    // Dismiss existing toast
    _activeTimer?.cancel();
    if (_activeState != null && _activeState!.mounted) {
      _activeState!.dismiss();
    } else {
      _activeEntry?.remove();
    }
    _activeEntry = null;
    _activeState = null;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _TopToastWidget(
        key: GlobalKey<_TopToastWidgetState>(),
        message: message,
        type: type,
        onDismissComplete: () {
          _activeTimer?.cancel();
          entry.remove();
          if (_activeEntry == entry) {
            _activeEntry = null;
            _activeState = null;
          }
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);

    _activeTimer = Timer(duration, () {
      if (_activeState != null && _activeState!.mounted) {
        _activeState!.dismiss();
      } else {
        entry.remove();
        if (_activeEntry == entry) {
          _activeEntry = null;
          _activeState = null;
        }
      }
    });
  }

  static void showSuccess(BuildContext? context, String message) {
    show(context, message, type: ToastType.success);
  }

  static void showError(BuildContext? context, String message) {
    show(context, message, type: ToastType.error);
  }

  static void showInfo(BuildContext? context, String message) {
    show(context, message, type: ToastType.info);
  }
}

class _TopToastWidget extends StatefulWidget {
  final String message;
  final ToastType type;
  final VoidCallback onDismissComplete;

  const _TopToastWidget({
    super.key,
    required this.message,
    required this.type,
    required this.onDismissComplete,
  });

  @override
  State<_TopToastWidget> createState() => _TopToastWidgetState();
}

class _TopToastWidgetState extends State<_TopToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    AppToast._activeState = this;

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
      reverseDuration: const Duration(milliseconds: 250),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.8),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _controller.forward();
  }

  void dismiss() {
    if (!mounted) return;
    _controller.reverse().then((_) {
      widget.onDismissComplete();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    Color bg;
    Color border;
    Color textColor = Colors.white;

    switch (widget.type) {
      case ToastType.success:
        bg = const Color(0xFF0F5132); // Rich polished emerald
        border = const Color(0xFF198754);
        break;
      case ToastType.error:
        bg = const Color(0xFF842029); // Rich polished crimson
        border = const Color(0xFFDC3545);
        break;
      case ToastType.info:
        bg = const Color(0xFF1E242B); // Sleek modern dark graphite
        border = const Color(0xFF374151);
        break;
    }

    return Positioned(
      top: topPadding + 10,
      left: 16,
      right: 16,
      child: Material(
        type: MaterialType.transparency,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SlideTransition(
              position: _slideAnimation,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: GestureDetector(
                  onTap: dismiss,
                  onVerticalDragUpdate: (details) {
                    if (details.primaryDelta != null && details.primaryDelta! < -4) {
                      dismiss();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: border.withValues(alpha: 0.6), width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.28),
                          blurRadius: 18,
                          spreadRadius: 1,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Text(
                      widget.message,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        color: textColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
