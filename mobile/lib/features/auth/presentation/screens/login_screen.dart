import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/kid_button.dart';
import '../../../../core/widgets/language_toggle_button.dart';
import '../../../parent/presentation/providers/parent_provider.dart';
import '../../../subscription/presentation/providers/subscription_provider.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isCreatorMode = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _toggleMode(bool isCreator) {
    if (_isCreatorMode == isCreator) return;
    setState(() {
      _isCreatorMode = isCreator;
      _passwordController.clear();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final phone = _phoneController.text.trim();
    final password = _passwordController.text;

    final success = await ref.read(authProvider.notifier).login(
          identifier: phone,
          password: password,
        );

    if (success && mounted) {
      final user = ref.read(authProvider).user;
      if (user?.role == 'CREATOR') {
        context.go('/creator-studio');
      } else {
        final parentNotifier = ref.read(parentProvider.notifier);
        if (ref.read(parentProvider).children.isEmpty) {
          await parentNotifier.loadChildren(showLoading: false);
        }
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
    } else if (!success && mounted) {
      final err = ref.read(authProvider).errorMessage;
      if (err != null && err.isNotEmpty) {
        AppToast.showError(context, err);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final authState = ref.watch(authProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;
    final inputFill = isDark ? const Color(0xFF262626) : const Color(0xFFF7FAF2);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Header Illustration
              Container(
                height: 204,
                color: !_isCreatorMode
                    ? (isDark ? const Color(0xFF172216) : const Color(0xFFF2F8EA))
                    : (isDark ? const Color(0xFF161E2C) : const Color(0xFFEEF4FE)),
                child: Stack(
                  children: [
                    const Positioned(
                      top: 12,
                      right: 16,
                      child: LanguageToggleButton(),
                    ),
                    Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        child: Container(
                          key: ValueKey(_isCreatorMode),
                          width: 132,
                          height: 132,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: cardBg,
                            border: Border.all(
                              color: (_isCreatorMode ? Colors.blueAccent : AppColors.primary)
                                  .withValues(alpha: 0.35),
                              width: 2.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: Transform.scale(
                              scale: 1.18,
                              child: Image.asset(
                                _isCreatorMode
                                    ? 'assets/logos/creator_login_hero.png'
                                    : 'assets/logos/family_login_hero.png',
                                fit: BoxFit.cover,
                                semanticLabel: _isCreatorMode
                                    ? tr.get('creator_studio')
                                    : tr.get('family_streaming'),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Main Form Card
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                  border: Border(top: BorderSide(color: borderColor)),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.35)
                          : const Color(0x08000000),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Mode Switcher
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF262626) : AppColors.background,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _toggleMode(false),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 9),
                                  decoration: BoxDecoration(
                                    color: !_isCreatorMode ? AppColors.primary : Colors.transparent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Center(
                                    child: Text(
                                      tr.get('family_streaming'),
                                      style: TextStyle(
                                        color: !_isCreatorMode ? AppColors.textPrimary : subtextColor,
                                        fontWeight: !_isCreatorMode ? FontWeight.w800 : FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _toggleMode(true),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 9),
                                  decoration: BoxDecoration(
                                    color: _isCreatorMode ? AppColors.primary : Colors.transparent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Center(
                                    child: Text(
                                      tr.get('creator_studio'),
                                      style: TextStyle(
                                        color: _isCreatorMode ? AppColors.textPrimary : subtextColor,
                                        fontWeight: _isCreatorMode ? FontWeight.w800 : FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      Text(
                        _isCreatorMode
                            ? tr.get('sign_in_creator_title')
                            : tr.get('sign_in_title'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                          height: 1.2,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 22),

                      if (authState.errorMessage != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.accent.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            authState.errorMessage!,
                            style: const TextStyle(
                              color: AppColors.accent,
                              fontSize: 13,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Phone Number Input
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: _isCreatorMode ? TextInputType.emailAddress : TextInputType.phone,
                        style: TextStyle(color: textColor, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: tr.get('phone_number_hint'),
                          labelText: tr.get('phone_number'),
                          hintStyle: TextStyle(color: subtextColor.withValues(alpha: 0.6)),
                          filled: true,
                          fillColor: inputFill,
                          prefixIcon: Icon(
                            Icons.phone_android_rounded,
                            color: subtextColor,
                          ),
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
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return tr.get('enter_phone_error');
                          }
                          if (!_isCreatorMode) {
                            final digits = val.replaceAll(RegExp(r'\D'), '');
                            if (digits.length < 9) {
                              return tr.get('invalid_phone_error');
                            }
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Password Input (4-digit numeric for parents and creators)
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        style: TextStyle(color: textColor, fontSize: 14),
                        decoration: InputDecoration(
                          counterText: '',
                          labelText: _isCreatorMode
                              ? tr.get('creator_password')
                              : tr.get('four_digit_password'),
                          hintText: tr.get('enter_four_digit_password'),
                          hintStyle: TextStyle(color: subtextColor.withValues(alpha: 0.6)),
                          filled: true,
                          fillColor: inputFill,
                          prefixIcon: Icon(
                            Icons.lock_outline_rounded,
                            color: subtextColor,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: subtextColor,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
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
                        validator: (val) {
                          if (val == null || val.isEmpty) {
                            return tr.get('enter_password_error');
                          }
                          if (!RegExp(r'^\d{4}$').hasMatch(val.trim())) {
                            return tr.get('password_must_be_4_digits');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),

                      KidButton(
                        label: _isCreatorMode ? tr.get('sign_in_as_creator') : tr.get('sign_in'),
                        isLoading: authState.isLoading,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 16),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "${tr.get('dont_have_account')} ",
                            style: TextStyle(
                              color: subtextColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _isCreatorMode
                                ? context.push('/register?role=creator')
                                : context.push('/register'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                              child: Text(
                                _isCreatorMode
                                    ? tr.get('register_creator')
                                    : tr.get('register'),
                                style: const TextStyle(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
