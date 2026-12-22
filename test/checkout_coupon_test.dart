import 'package:exim_lab/features/coupons/data/models/coupon_models.dart';
import 'package:exim_lab/features/coupons/data/services/coupon_service.dart';
import 'package:exim_lab/features/login/presentations/states/auth_provider.dart';
import 'package:exim_lab/features/payments/presentation/providers/payment_provider.dart';
import 'package:exim_lab/features/payments/presentation/widgets/checkout_sheet.dart';
import 'package:exim_lab/features/premium/data/models/premium_config_model.dart';
import 'package:exim_lab/features/premium/presentation/providers/premium_provider.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

const _offer = CouponOffer(
  code: 'HANDHOLD',
  title: 'Hand-holding Program',
  unlocks: 'premium',
  durationLabel: '3 Months',
  originalPrice: 5000,
  payableAmount: 0,
);

class _Coupons extends Fake implements CouponService {
  List<CouponOffer> linked = const [];
  CouponResult previewResult = const CouponResult(offer: _offer);
  final redeemed = <String>[];

  @override
  Future<List<CouponOffer>> available() async => linked;

  @override
  Future<CouponResult> preview(String code) async => previewResult;

  @override
  Future<CouponResult> redeem(String code) async {
    redeemed.add(code);
    return const CouponResult();
  }
}

class _Payments extends Fake implements PaymentProvider {
  final paidWith = <String?>[];
  final plansPaid = <String?>[];

  @override
  bool get enabled => true;

  @override
  Future<PaymentAttempt> pay({
    required String productType,
    String? productId,
    String? planId,
    String? couponCode,
  }) async {
    paidWith.add(couponCode);
    plansPaid.add(planId);
    return const PaymentAttempt(PaymentOutcome.cancelled);
  }

  @override
  Future<void> refreshEntitlements() async {}
}

class _Auth extends Fake implements AuthProvider {
  @override
  Future<void> refreshMembershipStatus() async {}
}

class _Premium extends Fake implements PremiumProvider {
  _Premium([this.plans = const []]);
  final List<Map<String, dynamic>> plans;

  @override
  PremiumConfig? get config =>
      plans.isEmpty ? null : PremiumConfig.fromJson({'plans': plans});

  @override
  Future<void> load({bool force = false}) async {}
}

const _plans = [
  {'id': '30d', 'durationDays': 30, 'label': '1 Month', 'price': 399},
  {'id': '90d', 'durationDays': 90, 'label': '3 Months', 'price': 999},
  {'id': '365d', 'durationDays': 365, 'label': '1 Year', 'price': 4999, 'badge': 'Best value'},
];

Future<void> _pump(
  WidgetTester tester,
  _Coupons coupons,
  _Payments payments, {
  List<Map<String, dynamic>> plans = const [],
}) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<PaymentProvider>.value(value: payments),
        Provider<AuthProvider>.value(value: _Auth()),
        Provider<PremiumProvider>.value(value: _Premium(plans)),
      ],
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: Scaffold(
          body: CheckoutSheet(
            productType: 'premium',
            title: 'GO PREMIUM',
            priceLabel: '₹5000',
            couponService: coupons,
          ),
        ),
      ),
    ),
  );
  await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
  await tester.pumpAndSettle();
}

void main() {
  // The fakes are plain values; nothing here needs to listen to them.
  Provider.debugCheckInvalidValueType = null;
  // A language file cached by one test never completes in the next.
  tearDown(rootBundle.clear);

  testWidgets('a linked offer shows Activate without typing', (tester) async {
    final coupons = _Coupons()..linked = const [_offer];
    await _pump(tester, coupons, _Payments());

    expect(find.text('Activate Now'), findsOneWidget);
    expect(find.text('Pay securely'), findsNothing);
    expect(find.text('₹0'), findsOneWidget);
  });

  testWidgets('an activation code is never charged', (tester) async {
    final coupons = _Coupons();
    final payments = _Payments();
    await _pump(tester, coupons, payments);

    // "Pay securely" pressed with the code typed but not applied.
    await tester.enterText(find.byType(TextField), 'HANDHOLD');
    await tester.pump();
    await tester.tap(find.text('Pay securely'));
    await tester.pumpAndSettle();

    expect(payments.paidWith, isEmpty);
    await tester.tap(find.text('Activate Now'));
    await tester.pump();
    expect(coupons.redeemed, ['HANDHOLD']);
  });

  testWidgets('any other code goes to payment as a discount', (tester) async {
    final coupons = _Coupons()
      ..previewResult = const CouponResult(
        failure: CouponFailure(code: 'INVALID_CODE'),
      );
    final payments = _Payments();
    await _pump(tester, coupons, payments);

    await tester.enterText(find.byType(TextField), 'SAVE10');
    await tester.pump();
    await tester.tap(find.text('Pay securely'));
    await tester.pumpAndSettle();

    expect(payments.paidWith, ['SAVE10']);
  });

  testWidgets('a code for another number does not start a payment', (
    tester,
  ) async {
    final coupons = _Coupons()
      ..previewResult = const CouponResult(
        failure: CouponFailure(
          code: 'NOT_ELIGIBLE',
          message: 'Not for your number',
          supportNumber: '919999999999',
        ),
      );
    final payments = _Payments();
    await _pump(tester, coupons, payments);

    await tester.enterText(find.byType(TextField), 'HANDHOLD');
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Not for your number'), findsOneWidget);
    expect(find.text('Contact us'), findsOneWidget);
    expect(payments.paidWith, isEmpty);
  });

  testWidgets('every plan is listed and the badged one is preselected', (
    tester,
  ) async {
    await _pump(tester, _Coupons(), _Payments(), plans: _plans);

    expect(find.text('1 Month'), findsOneWidget);
    expect(find.text('3 Months'), findsOneWidget);
    expect(find.text('1 Year'), findsOneWidget);
    expect(find.text('Pay ₹4,999 securely'), findsOneWidget);
  });

  testWidgets('the pay button follows the chosen plan and sends planId', (
    tester,
  ) async {
    final payments = _Payments();
    await _pump(tester, _Coupons(), payments, plans: _plans);

    await tester.tap(find.text('3 Months'));
    await tester.pump();
    expect(find.text('Pay ₹999 securely'), findsOneWidget);

    await tester.tap(find.text('Pay ₹999 securely'));
    await tester.pumpAndSettle();
    expect(payments.plansPaid, ['90d']);
  });

  testWidgets('a free activation offer hides the plans', (tester) async {
    final coupons = _Coupons()..linked = const [_offer];
    await _pump(tester, coupons, _Payments(), plans: _plans);

    expect(find.text('1 Month'), findsNothing);
    expect(find.text('Activate Now'), findsOneWidget);
  });
}
