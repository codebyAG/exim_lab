import 'package:exim_lab/core/functions/api_call.dart';
import 'package:exim_lab/features/coupons/data/models/coupon_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('available offers', () {
    test('parses an offer and treats an unknown unlock type as premium', () {
      final offers = CouponOffer.listFromResponse({
        'success': true,
        'data': {
          'offers': [
            {
              'code': 'HANDHOLD3M',
              'unlocks': 'new_thing',
              'originalPrice': 4999,
            },
          ],
        },
      });
      expect(offers.single.code, 'HANDHOLD3M');
      expect(offers.single.unlocks, 'premium');
      expect(offers.single.originalPrice, 4999);
    });

    test('anything unexpected means no offers', () {
      expect(CouponOffer.listFromResponse(null), isEmpty);
      expect(CouponOffer.listFromResponse({'data': {}}), isEmpty);
    });
  });

  group('redeem', () {
    test('reads what was unlocked', () {
      final r = CouponResult.fromRedeem({
        'success': true,
        'data': {
          'unlocked': 'premium',
          'validUntil': '2027-02-28T09:12:44.000Z',
        },
      });
      expect(r.isFailure, isFalse);
      expect(r.alreadyActive, isFalse);
      expect(r.validUntil, isNotNull);
    });

    test('ALREADY_REDEEMED is a success, wherever validUntil sits', () {
      for (final body in [
        {
          'success': false,
          'code': 'ALREADY_REDEEMED',
          'validUntil': '2027-02-28T09:12:44.000Z',
        },
        {
          'success': true,
          'data': {
            'code': 'ALREADY_REDEEMED',
            'validUntil': '2027-02-28T09:12:44.000Z',
          },
        },
      ]) {
        final r = CouponResult.fromRedeem(body);
        expect(r.isFailure, isFalse);
        expect(r.alreadyActive, isTrue);
        expect(r.validUntil, isNotNull);
      }
    });
  });

  group('support routing', () {
    CouponFailure failure(String code, {String number = '918510040076'}) =>
        CouponResult.fromException(
          ApiException(
            message: 'x',
            code: code,
            data: {'code': code, 'message': 'x', 'supportNumber': number},
          ),
        ).failure!;

    test('a typo never opens support', () {
      expect(failure('INVALID_CODE').routesToSupport, isFalse);
      expect(failure('CODE_EXPIRED').routesToSupport, isFalse);
    });

    test('eligibility problems do, using the server number', () {
      expect(failure('NOT_ELIGIBLE').routesToSupport, isTrue);
      expect(failure('LIMIT_REACHED').supportNumber, '918510040076');
    });

    test('no number from the server means no support button', () {
      expect(failure('NOT_ELIGIBLE', number: '').routesToSupport, isFalse);
    });

    test('a network error becomes a generic failure', () {
      final r = CouponResult.fromException(ApiException(message: 'offline'));
      expect(r.failure!.messageKey, 'coupon_err_generic');
    });
  });
}
