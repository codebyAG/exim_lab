// ignore_for_file: use_build_context_synchronously
import 'dart:async';

import 'package:exim_lab/features/coupons/data/models/coupon_models.dart';
import 'package:exim_lab/features/coupons/data/services/coupon_service.dart';
import 'package:exim_lab/features/coupons/presentation/widgets/coupon_activation_sheet.dart';
import 'package:exim_lab/features/login/presentations/states/auth_provider.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:exim_lab/features/premium/presentation/providers/premium_provider.dart';
import 'package:exim_lab/core/services/notification_router.dart';
import 'package:exim_lab/features/payments/presentation/providers/payment_provider.dart';
import 'package:exim_lab/features/payments/presentation/widgets/payment_success_dialog.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Bottom sheet that runs the in-app checkout.
///
/// The WhatsApp CTA is kept as a fallback via [onWhatsApp]; callers decide
/// whether to show this sheet at all (only when `PaymentProvider.enabled`).
///
/// One coupon box serves both kinds of code: an activation code (paid offline)
/// unlocks for free, anything else goes to the payment as a discount code.
///
/// Returns the final [PaymentOutcome], or null if dismissed.
Future<PaymentOutcome?> showCheckoutSheet(
  BuildContext context, {
  required String productType,
  String? productId,
  required String title,
  String? priceLabel,
  VoidCallback? onWhatsApp,
}) {
  return showModalBottomSheet<PaymentOutcome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => CheckoutSheet(
      productType: productType,
      productId: productId,
      title: title,
      priceLabel: priceLabel,
      onWhatsApp: onWhatsApp,
    ),
  );
}

@visibleForTesting
class CheckoutSheet extends StatefulWidget {
  final String productType;
  final String? productId;
  final String title;
  final String? priceLabel;
  final VoidCallback? onWhatsApp;

  final CouponService? couponService;

  const CheckoutSheet({
    super.key,
    required this.productType,
    this.productId,
    required this.title,
    this.priceLabel,
    this.onWhatsApp,
    this.couponService,
  });

  @override
  State<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<CheckoutSheet> {
  late final CouponService _coupons = widget.couponService ?? CouponService();
  final _coupon = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _couponError;

  /// A free activation offer for this customer: pay button becomes Activate.
  CouponOffer? _offer;
  CouponFailure? _failure;

  /// The code last checked and found not to be an activation code.
  String? _discountCode;

  String get _code => _coupon.text.trim();

  @override
  void initState() {
    super.initState();
    _loadLinkedOffer();
  }

  /// A code staff linked to this customer's number needs no typing.
  Future<void> _loadLinkedOffer() async {
    final offers = await _coupons.available();
    if (!mounted || _offer != null || _code.isNotEmpty) return;
    for (final offer in offers) {
      if (offer.unlocks == widget.productType) {
        setState(() {
          _offer = offer;
          _coupon.text = offer.code;
        });
        return;
      }
    }
  }

  void _onCodeChanged(String _) {
    setState(() {
      _offer = null;
      _failure = null;
      _discountCode = null;
      _couponError = null;
      _error = null;
    });
  }

  /// Finds out what kind of code was typed. Returns true when payment should
  /// go ahead with it.
  Future<bool> _checkCode() async {
    final code = _code;
    if (code.isEmpty || code == _discountCode) return true;
    setState(() {
      _busy = true;
      _failure = null;
      _couponError = null;
      _error = null;
    });
    final result = await _coupons.preview(code);
    if (!mounted) return false;

    final failure = result.failure;
    // Not an activation code: it may still be a discount code, which the
    // payment order validates.
    final isDiscount = failure?.code == 'INVALID_CODE';
    setState(() {
      _busy = false;
      _offer = result.offer;
      _discountCode = isDiscount ? code : null;
      _failure = isDiscount ? null : failure;
    });
    if (isDiscount) return true;
    if (!result.isFailure && result.offer == null) _finishActivation(result);
    return false;
  }

  Future<void> _activate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    final result = await _coupons.redeem(_offer!.code);
    if (!mounted) return;
    if (result.isFailure) {
      setState(() {
        _busy = false;
        _failure = result.failure;
      });
      return;
    }
    _finishActivation(result);
  }

  void _finishActivation(CouponResult result) {
    final navigator = Navigator.of(context);
    unawaited(refreshAccessAfterCoupon(context));
    navigator.pop(PaymentOutcome.success);
    final rootContext = NotificationRouter.navigatorKey.currentContext;
    if (rootContext != null) {
      unawaited(showCouponSuccess(rootContext, result));
    }
  }

  @override
  void dispose() {
    _coupon.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    if (_busy) return;
    // Never charge someone whose code turns out to be free.
    if (!await _checkCode() || !mounted) return;
    // Capture before awaiting: the sheet may be popped by then.
    final payments = context.read<PaymentProvider>();
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final perks =
        context.read<PremiumProvider>().config?.pricing?.benefits ??
        const <String>[];

    setState(() {
      _busy = true;
      _error = null;
      _couponError = null;
    });

    final attempt = await payments.pay(
      productType: widget.productType,
      productId: widget.productId,
      couponCode: _coupon.text,
    );
    if (!mounted) return;

    switch (attempt.outcome) {
      case PaymentOutcome.success:
        unawaited(auth.refreshMembershipStatus());
        navigator.pop(attempt.outcome);
        // Celebration instead of a plain toast. Shown only after the backend
        // verified the payment (PaymentOutcome.success).
        final rootContext = NotificationRouter.navigatorKey.currentContext;
        if (rootContext != null) {
          unawaited(
            // App-root context (not this sheet's), so it outlives the sheet.
            showPaymentSuccessDialog(
              rootContext,
              productType: widget.productType,
              validUntil: attempt.result?.accessEndsAt,
              perks: perks,
              amountPaise: attempt.result?.amount,
            ),
          );
        }
        return;
      case PaymentOutcome.pending:
        unawaited(auth.refreshMembershipStatus());
        messenger.showSnackBar(SnackBar(content: Text(attempt.message)));
        navigator.pop(attempt.outcome);
        return;
      case PaymentOutcome.cancelled:
        break; // user backed out; stay on the sheet, no error
      case PaymentOutcome.couponError:
        _couponError = attempt.message;
      case PaymentOutcome.disabled:
        _error = 'Online payment is unavailable right now.';
      case PaymentOutcome.unavailable:
      case PaymentOutcome.failed:
        _error = attempt.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final t = AppLocalizations.of(context);
    final offer = _offer;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (offer != null) ...[
              const SizedBox(height: 4),
              Text(
                '${offer.title} · ${t.translate('coupon_access_${offer.unlocks}', args: {'duration': offer.durationLabel})}',
                style: tt.bodyMedium,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  if (widget.priceLabel != null) ...[
                    Text(
                      widget.priceLabel!,
                      style: tt.titleMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Text(
                    '₹${offer.payableAmount}',
                    style: tt.headlineSmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ] else if (widget.priceLabel != null) ...[
              const SizedBox(height: 4),
              Text(
                widget.priceLabel!,
                style: tt.titleMedium?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _coupon,
              enabled: !_busy,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              onChanged: _onCodeChanged,
              onSubmitted: (_) => _checkCode(),
              decoration: InputDecoration(
                labelText: t.translate('coupon_field_label'),
                errorText: _couponError,
                helperText: _discountCode != null
                    ? t.translate('coupon_checked_at_payment')
                    : null,
                helperMaxLines: 2,
                border: const OutlineInputBorder(),
                suffixIcon: offer != null
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF1BA672),
                      )
                    : TextButton(
                        onPressed: _busy || _code.isEmpty ? null : _checkCode,
                        child: Text(t.translate('coupon_apply_short')),
                      ),
              ),
            ),
            if (_failure != null) ...[
              const SizedBox(height: 12),
              CouponFailureView(
                failure: _failure!,
                code: _code,
                onRetry: offer != null ? _activate : _checkCode,
              ),
            ],
            if (_error != null && _error!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: cs.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy
                  ? null
                  : offer != null
                  ? _activate
                  : _pay,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      offer != null
                          ? t.translate('coupon_activate')
                          : 'Pay securely',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
            ),
            if (widget.onWhatsApp != null && offer == null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        widget.onWhatsApp!();
                      },
                icon: const Icon(Icons.chat_outlined),
                label: const Text('Chat on WhatsApp instead'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
