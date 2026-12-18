import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/app_toast.dart';
import '../providers/creator_provider.dart';
import '../../data/models/creator_ledger_model.dart';

class CreatorPayoutModal extends ConsumerStatefulWidget {
  final int initialTab;

  const CreatorPayoutModal({super.key, this.initialTab = 0});

  static Future<void> show(BuildContext context, {int initialTab = 0}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CreatorPayoutModal(initialTab: initialTab),
    );
  }

  @override
  ConsumerState<CreatorPayoutModal> createState() => _CreatorPayoutModalState();
}

class _CreatorPayoutModalState extends ConsumerState<CreatorPayoutModal>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _selectedMethod = 'TELEBIRR';
  final _amountController = TextEditingController();
  final _accountController = TextEditingController();
  final _accountNameController = TextEditingController();
  final _notesController = TextEditingController();
  bool _initializedFields = false;
  bool _initializedAmount = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab,
    );
    Future.microtask(() {
      ref.read(creatorProvider.notifier).refreshBalance();
      ref.read(creatorProvider.notifier).refreshPayouts();
      ref.read(creatorProvider.notifier).loadLedgerHistory();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _amountController.dispose();
    _accountController.dispose();
    _accountNameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _syncProfileDefaults(Map<String, dynamic>? profile) {
    if (_initializedFields || profile == null) return;
    _initializedFields = true;
    final pref = (profile['paymentPref'] as String? ?? 'TELEBIRR')
        .toUpperCase();
    _selectedMethod = (pref == 'CBE' || pref == 'CBE_BIRR')
        ? 'CBE_BIRR'
        : 'TELEBIRR';
    final phone =
        profile['paymentPhone'] as String? ?? profile['phone'] as String? ?? '';
    final bankAcc = profile['paymentAccount'] as String? ?? '';
    _accountController.text =
        _selectedMethod == 'CBE_BIRR' && bankAcc.isNotEmpty
        ? bankAcc
        : (phone.isNotEmpty ? phone : bankAcc);
    final telebirrHolder = (profile['telebirrAccountName'] as String? ?? '')
        .trim();
    final cbeHolder = (profile['cbeAccountName'] as String? ?? '').trim();
    final fallbackName =
        (profile['paymentName'] as String? ??
                profile['displayName'] as String? ??
                '')
            .trim();
    _accountNameController.text = _selectedMethod == 'CBE_BIRR'
        ? (cbeHolder.isNotEmpty ? cbeHolder : fallbackName)
        : (telebirrHolder.isNotEmpty ? telebirrHolder : fallbackName);
  }

  Future<void> _submitPayoutRequest(
    AppStrings tr,
    double availableBalance,
  ) async {
    final parsedAmount = double.tryParse(_amountController.text.trim()) ?? 0.0;
    if (availableBalance <= 0) {
      AppToast.showError(context, tr.get('insufficient_balance_payout'));
      return;
    }
    if (parsedAmount <= 0 || parsedAmount > availableBalance) {
      AppToast.showError(context, tr.get('payout_amount_invalid'));
      return;
    }

    final account = _accountController.text.trim();
    if (account.isEmpty) {
      AppToast.showError(
        context,
        _selectedMethod == 'CBE_BIRR'
            ? tr.get('cbe_account_label')
            : tr.get('payout_phone_label'),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final success = await ref
        .read(creatorProvider.notifier)
        .requestPayout(
          amount: parsedAmount,
          paymentMethod: _selectedMethod,
          paymentAccount: account,
          accountName: _accountNameController.text.trim(),
          notes: _notesController.text.trim(),
        );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      _notesController.clear();
      _initializedAmount = false;
      AppToast.showSuccess(context, tr.get('payout_request_sent'));
      _tabController.animateTo(1);
    } else {
      final err = ref.read(creatorProvider).errorMessage;
      AppToast.showError(
        context,
        (err != null && err.isNotEmpty) ? err : tr.get('something_went_wrong'),
      );
    }
  }

  String _statusLabel(AppStrings tr, String status) {
    switch (status.toUpperCase()) {
      case 'DISBURSED':
        return tr.get('paid');
      case 'APPROVED':
        return tr.get('approved');
      case 'REJECTED':
        return tr.get('rejected');
      default:
        return tr.get('pending_review');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final creatorState = ref.watch(creatorProvider);
    _syncProfileDefaults(creatorState.profile);

    final cardBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark
        ? const Color(0xFFB0B0B0)
        : AppColors.textSecondary;
    final dividerColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;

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
          children: [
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

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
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
                          tr.get('payouts_and_settlements'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        Text(
                          tr.get('ready_for_admin_payouts'),
                          style: TextStyle(fontSize: 11.5, color: subtextColor),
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

            TabBar(
              controller: _tabController,
              labelColor: AppColors.primaryDark,
              unselectedLabelColor: subtextColor,
              indicatorColor: AppColors.primaryDark,
              indicatorWeight: 3,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
              tabs: [
                Tab(text: tr.get('request_payout')),
                Tab(text: tr.get('payment_history')),
              ],
            ),
            Divider(height: 1, color: dividerColor),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildRequestPayoutTab(
                    tr: tr,
                    creatorState: creatorState,
                    isDark: isDark,
                    cardBg: cardBg,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    dividerColor: dividerColor,
                  ),
                  _buildHistoryTab(
                    tr: tr,
                    payouts: creatorState.payouts,
                    ledgerEntries: creatorState.ledgerEntries,
                    isDark: isDark,
                    cardBg: cardBg,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    dividerColor: dividerColor,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestPayoutTab({
    required AppStrings tr,
    required CreatorState creatorState,
    required bool isDark,
    required Color cardBg,
    required Color textColor,
    required Color subtextColor,
    required Color dividerColor,
  }) {
    final profile = creatorState.profile;
    final stats = profile?['stats'] as Map<String, dynamic>?;
    final monetization = stats?['monetization'] as Map<String, dynamic>?;
    final minHours =
        (monetization?['minWatchHours'] as num?)?.toDouble() ?? 10.0;
    final curHours =
        (monetization?['currentWatchHours'] as num?)?.toDouble() ??
        (stats?['totalWatchHours'] as num?)?.toDouble() ??
        0.0;
    final hoursAboveThreshold =
        (monetization?['watchHoursAboveThreshold'] as num?)?.toDouble() ??
        (curHours > minHours ? curHours - minHours : 0.0);
    final meetsHours =
        (monetization?['meetsWatchHours'] as bool?) ?? (curHours >= minHours);
    final isMonetized =
        (monetization?['isMonetized'] as bool?) ??
        (creatorState.isVerified && meetsHours);
    final ratio = minHours > 0 ? (curHours / minHours).clamp(0.0, 1.0) : 1.0;

    final availableBalance =
        creatorState.balance?.currentBalance ??
        (stats?['currentBalance'] as num?)?.toDouble() ??
        0.0;
    final totalPaid =
        (stats?['totalPaidEtb'] as num?)?.toDouble() ??
        creatorState.balance?.totalWithdrawn ??
        0.0;
    final pendingPayout =
        creatorState.balance?.pendingWithdrawals ??
        (stats?['pendingPayoutsEtb'] as num?)?.toDouble() ??
        0.0;

    if (!_initializedAmount && availableBalance > 0) {
      _initializedAmount = true;
      _amountController.text = availableBalance.toStringAsFixed(2);
    } else if (availableBalance <= 0 && _amountController.text.isNotEmpty) {
      _amountController.clear();
    }

    final hasPendingRequest = creatorState.payouts.any(
      (p) => p.isPending || p.isApproved,
    );
    final canRequest =
        creatorState.isVerified &&
        meetsHours &&
        availableBalance > 0 &&
        !hasPendingRequest;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [AppColors.primaryDarkContainer, const Color(0xFF0E1D2B)]
                    : [AppColors.primaryLight, const Color(0xFFF3FAFF)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.primaryDark.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr.get('available_balance').toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primaryDark,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${availableBalance.toStringAsFixed(2)} ETB',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 44,
                      color: AppColors.primaryDark.withValues(alpha: 0.25),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr.get('total_paid').toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              color: subtextColor,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${totalPaid.toStringAsFixed(2)} ETB',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF00B074),
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (pendingPayout > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFB703).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.hourglass_top_rounded,
                          size: 14,
                          color: Color(0xFFE65100),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${tr.get('pending_payout')}: ${pendingPayout.toStringAsFixed(2)} ETB',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFE65100),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      tr.get('monetization_eligibility'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (isMonetized
                                    ? const Color(0xFF00B074)
                                    : const Color(0xFFFFB703))
                                .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isMonetized
                            ? tr.get('ready_for_admin_payouts')
                            : tr.get('pending'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: isMonetized
                              ? const Color(0xFF00B074)
                              : const Color(0xFFE65100),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    backgroundColor: isDark
                        ? const Color(0xFF2B2B2B)
                        : AppColors.surfaceSubtle,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isMonetized
                          ? const Color(0xFF00B074)
                          : AppColors.primaryDark,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${curHours.toStringAsFixed(2)} / ${minHours % 1 == 0 ? minHours.toStringAsFixed(0) : minHours.toStringAsFixed(1)} ${tr.get('watch_hours')}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                if (meetsHours) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${tr.get('hours_above_threshold')}: ${hoursAboveThreshold.toStringAsFixed(2)} ${tr.get('hrs_unit')}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF00B074),
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  '${tr.get('verification_status')}: ${creatorState.isVerified ? tr.get('verified') : tr.get('pending_review')}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: creatorState.isVerified
                        ? const Color(0xFF00B074)
                        : subtextColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Payout Request Form Card (Telebirr & CBE with real logos only)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr.get('request_payout'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr.get('payout_request_desc'),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: subtextColor,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: _buildProviderTile(
                        id: 'TELEBIRR',
                        label: tr.get('telebirr') == 'telebirr'
                            ? (tr.isAmharic ? 'ቴሌብር' : 'Telebirr')
                            : tr.get('telebirr'),
                        logoAsset: 'assets/logos/tele_birr.png',
                        color: const Color(0xFF0072CE),
                        isDark: isDark,
                        dividerColor: dividerColor,
                        textColor: textColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildProviderTile(
                        id: 'CBE_BIRR',
                        label: tr.get('cbe'),
                        logoAsset: 'assets/logos/cbe.jpeg',
                        color: const Color(0xFF7A1D5A),
                        isDark: isDark,
                        dividerColor: dividerColor,
                        textColor: textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                TextField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: InputDecoration(
                    labelText: tr.get('payout_amount_etb'),
                    suffixText: 'ETB',
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF252525)
                        : AppColors.surfaceSubtle,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _accountController,
                  keyboardType: _selectedMethod == 'CBE_BIRR'
                      ? TextInputType.number
                      : TextInputType.phone,
                  style: TextStyle(color: textColor, fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: _selectedMethod == 'CBE_BIRR'
                        ? (tr.get('cbe_account_number_label') ==
                                  'cbe_account_number_label'
                              ? (tr.isAmharic
                                    ? 'የሲቢኢ ሂሳብ ቁጥር'
                                    : 'CBE Account Number')
                              : tr.get('cbe_account_number_label'))
                        : (tr.get('telebirr_account_label') ==
                                  'telebirr_account_label'
                              ? (tr.isAmharic
                                    ? 'የቴሌብር ስልክ ቁጥር'
                                    : 'Telebirr Number')
                              : tr.get('telebirr_account_label')),
                    prefixIcon: Padding(
                      padding: const EdgeInsets.all(10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.asset(
                          _selectedMethod == 'CBE_BIRR'
                              ? 'assets/logos/cbe.jpeg'
                              : 'assets/logos/tele_birr.png',
                          width: 20,
                          height: 20,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF252525)
                        : AppColors.surfaceSubtle,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _accountNameController,
                  style: TextStyle(color: textColor, fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: tr.get('payout_holder_full_name'),
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF252525)
                        : AppColors.surfaceSubtle,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesController,
                  maxLines: 2,
                  style: TextStyle(color: textColor, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: tr.get('payout_notes_optional'),
                    hintText: tr.get('payout_notes_hint'),
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF252525)
                        : AppColors.surfaceSubtle,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                ElevatedButton(
                  onPressed: (!canRequest || _isSubmitting)
                      ? null
                      : () => _submitPayoutRequest(tr, availableBalance),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: const Color(0xFF191D17),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          tr.get('submit_payout_request'),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
                if (!creatorState.isVerified) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr.get('verification_required_desc'),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.accent,
                    ),
                  ),
                ] else if (hasPendingRequest) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr.get('verification_under_review'),
                    style: TextStyle(fontSize: 11, color: subtextColor),
                  ),
                ] else if (availableBalance <= 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr.get('insufficient_balance_payout'),
                    style: TextStyle(
                      fontSize: 11,
                      color: subtextColor,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProviderTile({
    required String id,
    required String label,
    required String logoAsset,
    required Color color,
    required bool isDark,
    required Color dividerColor,
    required Color textColor,
  }) {
    final isSelected = _selectedMethod == id;
    return GestureDetector(
      onTap: () {
        final profile = ref.read(creatorProvider).profile;
        final savedPhone =
            (profile?['paymentPhone'] as String? ??
                    profile?['phone'] as String? ??
                    '')
                .trim();
        final savedCbe = (profile?['paymentAccount'] as String? ?? '').trim();
        final telebirrHolder =
            (profile?['telebirrAccountName'] as String? ?? '').trim();
        final cbeHolder = (profile?['cbeAccountName'] as String? ?? '').trim();
        final fallbackName =
            (profile?['paymentName'] as String? ??
                    profile?['displayName'] as String? ??
                    '')
                .trim();
        setState(() {
          _selectedMethod = id;
          if (id == 'CBE_BIRR') {
            if (savedCbe.isNotEmpty) _accountController.text = savedCbe;
            _accountNameController.text = cbeHolder.isNotEmpty
                ? cbeHolder
                : fallbackName;
          } else {
            if (savedPhone.isNotEmpty) _accountController.text = savedPhone;
            _accountNameController.text = telebirrHolder.isNotEmpty
                ? telebirrHolder
                : fallbackName;
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: isDark ? 0.28 : 0.12)
              : (isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? color : dividerColor,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                logoAsset,
                width: 22,
                height: 22,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected
                      ? (isDark ? Colors.white : color)
                      : textColor,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryTab({
    required AppStrings tr,
    required List<CreatorWithdrawalModel> payouts,
    required List<LedgerEntryModel> ledgerEntries,
    required bool isDark,
    required Color cardBg,
    required Color textColor,
    required Color subtextColor,
    required Color dividerColor,
  }) {
    if (payouts.isEmpty && ledgerEntries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.receipt_long_rounded,
                size: 48,
                color: subtextColor.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 12),
              Text(
                tr.get('no_payout_activity'),
                style: TextStyle(fontWeight: FontWeight.w800, color: textColor),
              ),
              const SizedBox(height: 4),
              Text(
                tr.get('no_payout_activity_desc'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: subtextColor),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: payouts.length,
      itemBuilder: (context, index) {
        final p = payouts[index];
        Color statusColor;
        if (p.isDisbursed) {
          statusColor = const Color(0xFF00B074);
        } else if (p.isRejected) {
          statusColor = AppColors.accent;
        } else if (p.isApproved) {
          statusColor = const Color(0xFF0072CE);
        } else {
          statusColor = const Color(0xFFFF9800);
        }

        final isCbe = p.paymentMethod.toUpperCase().contains('CBE');
        final logoAsset = isCbe
            ? 'assets/logos/cbe.jpeg'
            : 'assets/logos/tele_birr.png';
        final methodLabel = isCbe
            ? (tr.get('cbe') == 'cbe'
                  ? (tr.isAmharic ? 'ሲቢኢ ብር' : 'CBE Birr')
                  : tr.get('cbe'))
            : (tr.get('telebirr') == 'telebirr'
                  ? (tr.isAmharic ? 'ቴሌብር' : 'Telebirr')
                  : tr.get('telebirr'));

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      p.amount > 0
                          ? '${p.amount.toStringAsFixed(2)} ETB'
                          : tr.get('pending_admin_calculation'),
                      style: TextStyle(
                        fontSize: p.amount > 0 ? 16 : 13,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _statusLabel(tr, p.status),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: Image.asset(
                      logoAsset,
                      width: 18,
                      height: 18,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$methodLabel • ${p.paymentAccount}',
                    style: TextStyle(
                      fontSize: 12,
                      color: subtextColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (p.transactionRef != null && p.transactionRef!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  tr.get('ref_prefix', {'ref': p.transactionRef!}),
                  style: TextStyle(
                    fontSize: 11,
                    color: subtextColor,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
              if (p.notes != null && p.notes!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  p.notes!,
                  style: TextStyle(fontSize: 11.5, color: textColor),
                ),
              ],
              if (p.rejectionReason != null &&
                  p.rejectionReason!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '${tr.get('rejected')}: ${p.rejectionReason}',
                  style: const TextStyle(fontSize: 11, color: AppColors.accent),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
