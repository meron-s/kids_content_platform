import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';

class PinVerificationDialog extends ConsumerStatefulWidget {
  final String? title;
  final String? reason;

  const PinVerificationDialog({
    super.key,
    this.title,
    this.reason,
  });

  static Future<bool> show(
    BuildContext context, {
    String? title,
    String? reason,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PinVerificationDialog(title: title, reason: reason),
    );
    return result ?? false;
  }

  @override
  ConsumerState<PinVerificationDialog> createState() =>
      _PinVerificationDialogState();
}

class _PinVerificationDialogState extends ConsumerState<PinVerificationDialog> {
  final _pinController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final tr = ref.read(appStringsProvider);
    final pin = _pinController.text.trim();
    if (pin.length != 4) {
      setState(() => _errorMessage = tr.get('pin_must_be_4_digits'));
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authRepo = ref.read(authRepositoryProvider);
      final isValid = await authRepo.verifyParentPin(pin);
      if (isValid && mounted) {
        Navigator.of(context).pop(true);
      } else if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = tr.get('incorrect_pin');
        });
      }
    } catch (e) {
      if (mounted) {
        final msg = ApiException.extractMessage(e);
        setState(() {
          _isLoading = false;
          _errorMessage = msg;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final dialogBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;
    final inputBg = isDark ? const Color(0xFF2A2A2A) : AppColors.surfaceSubtle;
    final iconBg = isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight;

    return AlertDialog(
      backgroundColor: dialogBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: borderColor, width: 1),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.lock_rounded,
              color: AppColors.primaryDark,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              widget.title ?? tr.get('parent_gate_title'),
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: textColor,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.reason ?? tr.get('parent_gate_reason'),
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: subtextColor,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _pinController,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: true,
            textAlign: TextAlign.center,
            autofocus: true,
            style: GoogleFonts.outfit(
              fontSize: 26,
              letterSpacing: 10,
              fontWeight: FontWeight.w900,
              color: textColor,
            ),
            onChanged: (val) {
              if (_errorMessage != null) {
                setState(() => _errorMessage = null);
              }
              if (val.trim().length == 4) {
                _verify();
              }
            },
            onSubmitted: (_) => _verify(),
            decoration: InputDecoration(
              counterText: '',
              hintText: '••••',
              hintStyle: TextStyle(
                color: subtextColor.withValues(alpha: 0.5),
                letterSpacing: 10,
              ),
              filled: true,
              fillColor: inputBg,
              errorText: _errorMessage,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.primary, width: 2),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            tr.get('cancel'),
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w700,
              color: subtextColor,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: const Color(0xFF191D17),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: _isLoading ? null : _verify,
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF191D17),
                  ),
                )
              : Text(
                  tr.get('confirm'),
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
        ),
      ],
    );
  }
}
