import 'package:exim_lab/features/coupons/data/models/coupon_models.dart';
import 'package:exim_lab/features/coupons/data/services/coupon_service.dart';
import 'package:exim_lab/features/coupons/presentation/widgets/coupon_activation_sheet.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Manual code entry. Pops when activated.
///
/// With [onDone] set this is the after-signup step: it always shows Skip and
/// calls [onDone] instead of popping.
class CouponCodeScreen extends StatefulWidget {
  final VoidCallback? onDone;

  const CouponCodeScreen({super.key, this.onDone});

  @override
  State<CouponCodeScreen> createState() => _CouponCodeScreenState();
}

class _CouponCodeScreenState extends State<CouponCodeScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  CouponFailure? _failure;

  bool get _isSignupStep => widget.onDone != null;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    if (_isSignupStep) {
      widget.onDone!();
    } else {
      Navigator.maybePop(context);
    }
  }

  Future<void> _apply() async {
    final code = _controller.text.trim();
    if (code.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _failure = null;
    });

    final result = await CouponService().preview(code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failure = result.failure;
    });

    if (result.isFailure) return;

    final offer = result.offer;
    if (offer == null) {
      // Already redeemed: confirm their access rather than showing an error.
      await showCouponSuccess(context, result);
      if (mounted) _finish();
      return;
    }
    final activated = await showCouponActivationSheet(context, offer);
    if (activated && mounted) _finish();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.translate('coupon_title')),
        automaticallyImplyLeading: !_isSignupStep,
        actions: [
          if (_isSignupStep)
            TextButton(
              onPressed: _finish,
              child: Text(t.translate('coupon_skip')),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.card_giftcard_rounded, size: 64, color: cs.primary),
              const SizedBox(height: 16),
              Text(
                t.translate('coupon_subtitle'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.deny(RegExp(r'\s')),
                ],
                onSubmitted: (_) => _apply(),
                decoration: InputDecoration(
                  labelText: t.translate('coupon_field_label'),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (_failure != null) ...[
                const SizedBox(height: 16),
                CouponFailureView(
                  failure: _failure!,
                  code: _controller.text.trim(),
                  onRetry: _apply,
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _apply,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : Text(t.translate('coupon_apply')),
                ),
              ),
              if (_isSignupStep)
                TextButton(
                  onPressed: _finish,
                  child: Text(t.translate('coupon_skip')),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
