import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../data/models/content_product_model.dart';
import '../providers/shop_provider.dart';
import 'parent_pin_dialog.dart';

class ProductDetailModal extends ConsumerStatefulWidget {
  final ContentProductModel product;

  const ProductDetailModal({super.key, required this.product});

  static Future<bool?> show(BuildContext context, ContentProductModel product) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ProductDetailModal(product: product),
    );
  }

  @override
  ConsumerState<ProductDetailModal> createState() => _ProductDetailModalState();
}

class _ProductDetailModalState extends ConsumerState<ProductDetailModal> {
  String _selectedProvider = 'CHAPA';
  bool _isProcessing = false;

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _handleUnlock(bool isOwned) async {
    final tr = ref.read(appStringsProvider);
    if (isOwned) {
      if (widget.product.itemIds.isNotEmpty) {
        Navigator.of(context).pop();
        context.push('/video/${widget.product.itemIds.first}');
      }
      return;
    }

    // Step 1: Request Parent PIN authorization
    final pin = await ParentPinDialog.show(
      context,
      title: tr.get('parent_security_pin'),
      subtitle: tr.get('confirm_standalone_purchase', {
        'title': widget.product.title,
        'price': widget.product.priceEtb.toStringAsFixed(0),
      }),
    );

    if (pin == null) return; // User cancelled

    setState(() => _isProcessing = true);

    try {
      final checkoutData = await ref.read(shopProvider.notifier).checkout(
            productId: widget.product.id,
            provider: _selectedProvider,
            parentPin: pin,
          );

      if (!mounted) return;
      setState(() => _isProcessing = false);

      final reference = checkoutData['reference'] as String? ?? '';
      final provider = checkoutData['provider'] as String? ?? _selectedProvider;

      // Show Confirmation Dialog
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.flash_on_rounded, color: AppColors.primaryDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr.get('provider_checkout_title', {
                    'provider': provider.replaceAll('_', ' '),
                  }),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr.get('complete_simulated_payment', {
                  'title': widget.product.title,
                }),
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr.get('total_price_etb', {
                        'price': widget.product.priceEtb.toStringAsFixed(0),
                      }),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr.get('reference_code', {'ref': reference}),
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(tr.get('cancel'), style: const TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                tr.get('confirm_payment'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );

      if (confirmed == true && mounted) {
        // Refresh purchases to sync newly unlocked bundle
        await ref.read(shopProvider.notifier).refresh();

        if (!mounted) return;
        AppToast.showSuccess(
          context,
          tr.get('unlocked_successfully', {'title': widget.product.title}),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      AppToast.showError(context, ApiException.extractMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final shopState = ref.watch(shopProvider);
    final isOwned = shopState.isProductPurchased(widget.product.id);

    final cardBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? Colors.white24 : Colors.black12,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              children: [
                // Product Thumbnail
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: widget.product.thumbnailUrl != null
                          ? Image.network(
                              widget.product.thumbnailUrl!,
                              height: 190,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                height: 190,
                                color: AppColors.surfaceSubtle,
                                child: const Icon(Icons.movie_outlined,
                                    size: 48, color: AppColors.primaryDark),
                              ),
                            )
                          : Container(
                              height: 190,
                              color: AppColors.surfaceSubtle,
                              child: const Icon(Icons.movie_outlined,
                                  size: 48, color: AppColors.primaryDark),
                            ),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          widget.product.typeDisplayLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    if (isOwned)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle_rounded,
                                  color: Colors.white, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                ref.watch(appStringsProvider).get('owned_badge'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Title & Price
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.product.title,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                              height: 1.25,
                            ),
                          ),
                          if (widget.product.creatorName != null) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                if (widget.product.creatorVerified) ...[
                                  const Icon(Icons.verified_rounded,
                                      color: AppColors.primaryDark, size: 16),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  widget.product.creatorName!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: subtextColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          ref.watch(appStringsProvider).get('price_etb_label', {
                            'price': widget.product.priceEtb.toStringAsFixed(0),
                          }),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        Text(
                          ref.watch(appStringsProvider).get('lifetime_access'),
                          style: TextStyle(
                            fontSize: 11,
                            color: subtextColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                if (widget.product.description != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    widget.product.description!,
                    style: TextStyle(
                      fontSize: 14,
                      color: subtextColor,
                      height: 1.4,
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // Included Episodes List
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      ref.watch(appStringsProvider).get('included_episodes_count', {
                        'count': '${widget.product.items.length}',
                      }),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    if (isOwned)
                      Text(
                        ref.watch(appStringsProvider).get('tap_to_play'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                if (widget.product.items.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF252525) : const Color(0xFFF9F9F9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Center(
                      child: Text(
                        ref.watch(appStringsProvider).get('contains_exclusive_titles', {
                          'count': '${widget.product.itemCount}',
                        }),
                        style: TextStyle(color: subtextColor, fontSize: 13),
                      ),
                    ),
                  )
                else
                  ...widget.product.items.map((item) {
                    return InkWell(
                      onTap: isOwned
                          ? () {
                              Navigator.of(context).pop();
                              context.push('/video/${item.id}');
                            }
                          : null,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF252525) : const Color(0xFFF8FAF7),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark ? const Color(0xFF333333) : AppColors.border,
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: item.thumbnailUrl != null
                                  ? Image.network(
                                      item.thumbnailUrl!,
                                      width: 64,
                                      height: 48,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Container(
                                        width: 64,
                                        height: 48,
                                        color: Colors.grey.shade300,
                                        child: const Icon(Icons.movie, size: 20),
                                      ),
                                    )
                                  : Container(
                                      width: 64,
                                      height: 48,
                                      color: Colors.grey.shade300,
                                      child: const Icon(Icons.movie, size: 20),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Text(
                                        _formatDuration(item.durationSec),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: subtextColor,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryLight,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          item.ageBand,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primaryDark,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (isOwned)
                              const Icon(
                                Icons.play_circle_fill_rounded,
                                color: AppColors.primaryDark,
                                size: 28,
                              )
                            else
                              const Icon(
                                Icons.lock_outline_rounded,
                                color: Colors.grey,
                                size: 20,
                              ),
                          ],
                        ),
                      ),
                    );
                  }),

                if (!isOwned) ...[
                  const SizedBox(height: 20),
                  Text(
                    ref.watch(appStringsProvider).get('select_payment_method'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildProviderOption(
                          providerKey: 'CHAPA',
                          label: ref.watch(appStringsProvider).get('chapa_ethiopia_label'),
                          color: const Color(0xFF00B074),
                          isDark: isDark,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildProviderOption(
                          providerKey: 'STRIPE',
                          label: ref.watch(appStringsProvider).get('stripe_cards_label'),
                          color: const Color(0xFF635BFF),
                          isDark: isDark,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 30),
              ],
            ),
          ),

          // Bottom Action Button
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardBg,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isOwned ? const Color(0xFF16A34A) : AppColors.primaryDark,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                onPressed: _isProcessing ? null : () => _handleUnlock(isOwned),
                child: _isProcessing
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Text(
                      isOwned
                          ? ref.watch(appStringsProvider).get('watch_now_episodes', {
                              'count': '${widget.product.itemCount}',
                            })
                          : ref.watch(appStringsProvider).get('unlock_for_price', {
                              'price': widget.product.priceEtb.toStringAsFixed(0),
                            }),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProviderOption({
    required String providerKey,
    required String label,
    required Color color,
    required bool isDark,
  }) {
    final isSelected = _selectedProvider == providerKey;
    return GestureDetector(
      onTap: () => setState(() => _selectedProvider = providerKey),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? color
                : (isDark ? const Color(0xFF333333) : AppColors.border),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected ? color : (isDark ? Colors.white70 : AppColors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
