import 'package:exim_lab/core/functions/whatsapp_utils.dart';
import 'package:exim_lab/core/services/analytics_service.dart';
import 'package:exim_lab/features/coupons/data/models/coupon_models.dart';
import 'package:exim_lab/features/coupons/data/services/coupon_service.dart';
import 'package:exim_lab/features/login/presentations/states/auth_provider.dart';
import 'package:exim_lab/features/payments/presentation/providers/payment_provider.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

bool _sheetOpen = false;

/// Asks the server for waiting offers and shows the activation sheet for each.
/// Does nothing when logged out, when there is no offer, or when already open.
Future<void> checkAndShowCouponOffers(BuildContext context) async {
  if (_sheetOpen || context.read<AuthProvider>().user == null) return;
  final offers = await CouponService().available();
  for (final offer in offers) {
    if (!context.mounted) return;
    await showCouponActivationSheet(context, offer);
  }
}

/// Resolves to true when access was activated (or was already active).
Future<bool> showCouponActivationSheet(
  BuildContext context,
  CouponOffer offer,
) => _show(context, _CouponSheet(offer: offer));

/// The success view on its own, for a preview that says "already redeemed".
Future<void> showCouponSuccess(BuildContext context, CouponResult result) =>
    _show(context, _CouponSheet(result: result));

Future<bool> _show(BuildContext context, Widget sheet) async {
  if (_sheetOpen) return false;
  _sheetOpen = true;
  try {
    final activated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => sheet,
    );
    return activated ?? false;
  } finally {
    _sheetOpen = false;
  }
}

/// Re-reads what the user owns. Premium always comes from the server's status
/// endpoint, never from the redeem response.
Future<void> refreshAccessAfterCoupon(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final payments = context.read<PaymentProvider>();
  await auth.refreshMembershipStatus();
  await payments.refreshEntitlements();
}

class _CouponSheet extends StatefulWidget {
  final CouponOffer? offer;
  final CouponResult? result;

  const _CouponSheet({this.offer, this.result});

  @override
  State<_CouponSheet> createState() => _CouponSheetState();
}

class _CouponSheetState extends State<_CouponSheet> {
  bool _busy = false;
  CouponFailure? _failure;
  late CouponResult? _success = widget.result;

  @override
  void initState() {
    super.initState();
    // Opened straight into the success view: still sync the app's state.
    if (widget.result != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) refreshAccessAfterCoupon(context);
      });
    }
  }

  Future<void> _activate() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    final analytics = context.read<AnalyticsService>();
    final result = await CouponService().redeem(widget.offer!.code);
    if (!mounted) return;

    if (result.isFailure) {
      setState(() {
        _busy = false;
        _failure = result.failure;
      });
      return;
    }

    analytics.logEvent('coupon_redeemed');
    await refreshAccessAfterCoupon(context);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _success = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final success = _success;
    return PopScope(
      canPop: !_busy,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: success != null ? _successView(success) : _offerView(),
      ),
    );
  }

  Widget _offerView() {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final offer = widget.offer!;
    final rupees = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          offer.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          t.translate(
            'coupon_access_${offer.unlocks}',
            args: {'duration': offer.durationLabel},
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (offer.originalPrice > 0) ...[
              Text(
                rupees.format(offer.originalPrice),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
              const SizedBox(width: 14),
            ],
            Text(
              rupees.format(offer.payableAmount),
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: cs.primary,
              ),
            ),
          ],
        ),
        if (_failure != null) ...[
          const SizedBox(height: 16),
          CouponFailureView(
            failure: _failure!,
            code: offer.code,
            onRetry: _activate,
          ),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: _busy ? null : _activate,
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Text(t.translate('coupon_activate')),
          ),
        ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(t.translate('cancel')),
        ),
      ],
    );
  }

  Widget _successView(CouponResult result) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final until = result.validUntil;
    // Always the server's date; never computed on the device.
    final date = until == null
        ? null
        : DateFormat('d MMMM yyyy', t.locale.languageCode).format(until);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.check_circle_rounded,
          size: 72,
          color: Color(0xFF1BA672),
        ),
        const SizedBox(height: 12),
        Text(
          t.translate(
            result.alreadyActive ? 'coupon_already_active' : 'coupon_activated',
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        if (date != null) ...[
          const SizedBox(height: 8),
          Text(
            t.translate('coupon_till_${result.unlocked}', args: {'date': date}),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ],
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.translate('coupon_start_learning')),
          ),
        ),
      ],
    );
  }
}

/// Error text plus, depending on the code, "Contact us" and "Retry".
class CouponFailureView extends StatelessWidget {
  final CouponFailure failure;
  final String code;
  final VoidCallback onRetry;

  const CouponFailureView({
    super.key,
    required this.failure,
    required this.code,
    required this.onRetry,
  });

  void _contactSupport(BuildContext context) {
    // The prefill tells support which number the customer is signed in with.
    final mobile = context.read<AuthProvider>().user?.mobile ?? '';
    final message = AppLocalizations.of(context).translate(
      'coupon_support_message',
      args: {'code': code, 'mobile': mobile},
    );
    WhatsAppUtils.launch(number: failure.supportNumber, message: message);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final key = failure.messageKey;

    return Column(
      children: [
        Text(
          key == null ? failure.message : t.translate(key),
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.error, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          children: [
            if (failure.routesToSupport)
              OutlinedButton.icon(
                onPressed: () => _contactSupport(context),
                icon: const Icon(Icons.chat_rounded, size: 18),
                label: Text(t.translate('coupon_contact_us')),
              ),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(t.translate('coupon_retry')),
            ),
          ],
        ),
      ],
    );
  }
}
