import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../providers/shop_provider.dart';

class ParentPinDialog extends ConsumerStatefulWidget {
  final String? title;
  final String? subtitle;

  const ParentPinDialog({
    super.key,
    this.title,
    this.subtitle,
  });

  static Future<String?> show(
    BuildContext context, {
    String? title,
    String? subtitle,
  }) {
    return showDialog<String?>(
      context: context,
      barrierDismissible: true,
      builder: (context) => ParentPinDialog(
        title: title,
        subtitle: subtitle,
      ),
    );
  }

  @override
  ConsumerState<ParentPinDialog> createState() => _ParentPinDialogState();
}

class _ParentPinDialogState extends ConsumerState<ParentPinDialog> {
  final TextEditingController _pinController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  void _onDigitPressed(String digit) {
    if (_pinController.text.length < 4) {
      setState(() {
        _errorMessage = null;
        _pinController.text += digit;
      });

      if (_pinController.text.length == 4) {
        _submitPin(_pinController.text);
      }
    }
  }

  void _onDeletePressed() {
    if (_pinController.text.isNotEmpty) {
      setState(() {
        _errorMessage = null;
        _pinController.text =
            _pinController.text.substring(0, _pinController.text.length - 1);
      });
    }
  }

  Future<void> _submitPin(String pin) async {
    setState(() => _isLoading = true);
    final isValid = await ref.read(shopProvider.notifier).verifyPin(pin);
    if (!mounted) return;

    setState(() => _isLoading = false);

    if (isValid) {
      Navigator.of(context).pop(pin);
    } else {
      final tr = ref.read(appStringsProvider);
      setState(() {
        _errorMessage = tr.get('incorrect_parent_pin');
        _pinController.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final cardBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: cardBg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_rounded,
                color: AppColors.primaryDark,
                size: 32,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              widget.title ?? tr.get('parent_authorization'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.subtitle ?? tr.get('enter_pin_complete_purchase'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: subtextColor,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 20),

            // PIN Dots Indicator
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (index) {
                final isFilled = index < _pinController.text.length;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isFilled
                        ? AppColors.primaryDark
                        : (isDark ? const Color(0xFF333333) : const Color(0xFFE0E0E0)),
                  ),
                );
              }),
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Keypad
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: CircularProgressIndicator(color: AppColors.primaryDark),
              )
            else
              Column(
                children: [
                  _buildKeypadRow(['1', '2', '3'], textColor, isDark),
                  const SizedBox(height: 10),
                  _buildKeypadRow(['4', '5', '6'], textColor, isDark),
                  const SizedBox(height: 10),
                  _buildKeypadRow(['7', '8', '9'], textColor, isDark),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(null),
                        icon: const Icon(Icons.close_rounded, color: Colors.grey),
                        iconSize: 24,
                      ),
                      _buildKeypadButton('0', textColor, isDark),
                      IconButton(
                        onPressed: _onDeletePressed,
                        icon: const Icon(Icons.backspace_outlined, color: Colors.grey),
                        iconSize: 24,
                      ),
                    ],
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildKeypadRow(List<String> digits, Color textColor, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits
          .map((d) => _buildKeypadButton(d, textColor, isDark))
          .toList(),
    );
  }

  Widget _buildKeypadButton(String digit, Color textColor, bool isDark) {
    return InkWell(
      onTap: () => _onDigitPressed(digit),
      borderRadius: BorderRadius.circular(30),
      child: Container(
        width: 60,
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF5F5F5),
        ),
        child: Text(
          digit,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
      ),
    );
  }
}
