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

    test('a network error says what went wrong', () {
      final r = CouponResult.fromException(
        ApiException(message: 'No internet connection.'),
      );
      expect(r.failure!.messageKey, isNull);
      expect(r.failure!.message, 'No internet connection.');
    });

    test('a code this app does not know shows the server message', () {
      final r = CouponResult.fromException(
        ApiException(
          message: 'This code is paused for now',
          statusCode: 400,
          code: 'CODE_PAUSED',
          data: {
            'success': false,
            'code': 'CODE_PAUSED',
            'message': 'This code is paused for now',
          },
        ),
      );
      expect(r.failure!.messageKey, isNull);
      expect(r.failure!.message, 'This code is paused for now');
    });

    test('a missing login asks to log in again', () {
      final r = CouponResult.fromException(
        ApiException(
          message: 'No token provided or invalid format',
          statusCode: 401,
          code: 'NO_TOKEN',
          data: {
            'success': false,
            'code': 'NO_TOKEN',
            'message': 'No token provided or invalid format',
          },
        ),
      );
      expect(r.failure!.messageKey, 'coupon_err_login');
    });

    test('a server crash stays generic, its message is never shown', () {
      final r = CouponResult.fromException(
        ApiException(
          message: 'TypeError: x is undefined',
          statusCode: 500,
          code: 'SERVER_ERROR',
          data: {
            'success': false,
            'code': 'SERVER_ERROR',
            'message': 'TypeError: x is undefined',
          },
        ),
      );
      expect(r.failure!.messageKey, 'coupon_err_generic');
    });

    test('the live NOT_ELIGIBLE answer shows its own message', () {
      final r = CouponResult.fromException(
        ApiException(
          message: "This code isn't available for your number (••••3792)",
          statusCode: 400,
          code: 'NOT_ELIGIBLE',
          data: {
            'success': false,
            'code': 'NOT_ELIGIBLE',
            'message': "This code isn't available for your number (••••3792)",
            'validUntil': null,
            'supportNumber': '917011691604',
          },
        ),
      );
      expect(r.failure!.messageKey, isNull);
      expect(r.failure!.message, contains('••••3792'));
      expect(r.failure!.routesToSupport, isTrue);
    });
  });
}
