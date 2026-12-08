import 'package:exim_lab/core/constants/api_constants.dart';
import 'package:exim_lab/core/functions/api_call.dart';
import 'package:exim_lab/core/services/analytics_service.dart';
import 'package:exim_lab/features/coupons/data/models/coupon_models.dart';

class CouponService {
  /// Never throws: an error is the same as "no offers", so it can't block
  /// the home screen.
  Future<List<CouponOffer>> available() async {
    try {
      return await callApi<List<CouponOffer>>(
        ApiConstants.couponsAvailable,
        logErrorEvent: false,
        parser: CouponOffer.listFromResponse,
      );
    } catch (_) {
      return const [];
    }
  }

  /// Consumes nothing — safe to call before showing the activation sheet.
  Future<CouponResult> preview(String code) =>
      _post(ApiConstants.couponsPreview, code, CouponResult.fromPreview);

  Future<CouponResult> redeem(String code) =>
      _post(ApiConstants.couponsRedeem, code, CouponResult.fromRedeem);

  Future<CouponResult> _post(
    String url,
    String code,
    CouponResult Function(dynamic) parse,
  ) async {
    CouponResult result;
    try {
      result = await callApi<CouponResult>(
        url,
        methodType: MethodType.post,
        logErrorEvent: false,
        requestData: {'code': code.trim()},
        parser: parse,
      );
    } on ApiException catch (e) {
      result = CouponResult.fromException(e);
    }
    final failure = result.failure;
    if (failure != null) {
      // Which errors people actually hit, so a vague one can be traced.
      AnalyticsService().logEvent(
        'coupon_error',
        parameters: {
          'code': failure.code,
          'step': url.endsWith('redeem') ? 'redeem' : 'preview',
        },
      );
    }
    return result;
  }
}
