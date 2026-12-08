import 'package:exim_lab/core/functions/api_call.dart';

/// An offer waiting for this customer (`/coupons/available`, `/coupons/preview`).
class CouponOffer {
  final String code;
  final String title;

  /// `premium`, `one_on_one` or `course`. Unknown values are treated as premium.
  final String unlocks;
  final String durationLabel;

  /// Rupees, shown struck through. 0 means "don't show it".
  final num originalPrice;
  final num payableAmount;

  const CouponOffer({
    required this.code,
    required this.title,
    required this.unlocks,
    required this.durationLabel,
    required this.originalPrice,
    required this.payableAmount,
  });

  factory CouponOffer.fromJson(Map<String, dynamic> json) {
    return CouponOffer(
      code: '${json['code'] ?? ''}',
      title: '${json['title'] ?? ''}',
      unlocks: _normaliseUnlocks(json['unlocks']),
      durationLabel: '${json['durationLabel'] ?? ''}',
      originalPrice: _toNum(json['originalPrice']),
      payableAmount: _toNum(json['payableAmount']),
    );
  }

  /// Parses a `/coupons/available` body. Anything unexpected is "no offers".
  static List<CouponOffer> listFromResponse(dynamic json) {
    final data = json is Map ? json['data'] : null;
    final offers = data is Map ? data['offers'] : null;
    if (offers is! List) return const [];
    return offers
        .whereType<Map>()
        .map((e) => CouponOffer.fromJson(Map<String, dynamic>.from(e)))
        .where((o) => o.code.isNotEmpty)
        .toList();
  }
}

String _normaliseUnlocks(dynamic value) {
  final v = '${value ?? ''}';
  return (v == 'one_on_one' || v == 'course') ? v : 'premium';
}

num _toNum(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;

DateTime? _toDate(dynamic v) =>
    v == null ? null : DateTime.tryParse('$v')?.toLocal();

/// A refused preview / redeem. Branch on [code], never on [message].
class CouponFailure {
  final String code;
  final String message;
  final String supportNumber;

  const CouponFailure({
    required this.code,
    this.message = '',
    this.supportNumber = '',
  });

  // Typos (INVALID_CODE) deliberately stay off the support line.
  static const _supportCodes = {
    'NOT_ELIGIBLE',
    'LIMIT_REACHED',
    'TOO_MANY_ATTEMPTS',
    'GRANT_FAILED',
  };

  /// The number only ever comes from the server — never hardcoded.
  bool get routesToSupport =>
      _supportCodes.contains(code) && supportNumber.isNotEmpty;

  /// Localisation key for codes with fixed wording; null means "show the
  /// server's [message]".
  String? get messageKey {
    switch (code) {
      case 'INVALID_CODE':
        return 'coupon_err_invalid';
      case 'CODE_EXPIRED':
        return 'coupon_err_expired';
      case 'LIMIT_REACHED':
        return 'coupon_err_limit';
      case 'TOO_MANY_ATTEMPTS':
        return 'coupon_err_too_many';
      // The login is missing or expired: the server's wording is technical.
      case 'NO_TOKEN':
      case 'INVALID_TOKEN':
      case 'TOKEN_EXPIRED':
        return 'coupon_err_login';
      // Its message may be a stack trace: never shown.
      case 'SERVER_ERROR':
        return 'coupon_err_generic';
      // NOT_ELIGIBLE, GRANT_FAILED, and codes this app doesn't know yet
      // (an expired login, a new rule): the server's own words say why.
      default:
        return message.isEmpty ? 'coupon_err_generic' : null;
    }
  }
}

/// Outcome of a preview or redeem call. Exactly one of the three is true:
/// [failure] set, [offer] set (preview), or access is active (redeem).
class CouponResult {
  final CouponOffer? offer;
  final CouponFailure? failure;
  final String unlocked;
  final DateTime? validUntil;
  final bool alreadyActive;

  const CouponResult({
    this.offer,
    this.failure,
    this.unlocked = 'premium',
    this.validUntil,
    this.alreadyActive = false,
  });

  bool get isFailure => failure != null;

  /// `ALREADY_REDEEMED` arrives with HTTP 200 and is a success.
  static CouponResult? _alreadyRedeemed(Map body) {
    final data = body['data'] is Map ? body['data'] as Map : const {};
    if ((body['code'] ?? data['code']) != 'ALREADY_REDEEMED') return null;
    return CouponResult(
      alreadyActive: true,
      unlocked: _normaliseUnlocks(body['unlocks'] ?? data['unlocked']),
      validUntil: _toDate(body['validUntil'] ?? data['validUntil']),
    );
  }

  static CouponResult fromPreview(dynamic body) {
    if (body is! Map) return const CouponResult(failure: _unknownFailure);
    final already = _alreadyRedeemed(body);
    if (already != null) return already;
    final data = body['data'];
    if (body['success'] == false || data is! Map) {
      return CouponResult(failure: _failureFromBody(body));
    }
    return CouponResult(
      offer: CouponOffer.fromJson(Map<String, dynamic>.from(data)),
    );
  }

  static CouponResult fromRedeem(dynamic body) {
    if (body is! Map) return const CouponResult(failure: _unknownFailure);
    final already = _alreadyRedeemed(body);
    if (already != null) return already;
    if (body['success'] != true) {
      return CouponResult(failure: _failureFromBody(body));
    }
    final data = body['data'] is Map ? body['data'] as Map : const {};
    return CouponResult(
      unlocked: _normaliseUnlocks(data['unlocked']),
      validUntil: _toDate(data['validUntil']),
    );
  }

  /// For non-2xx responses, which `callApi` raises as [ApiException].
  static CouponResult fromException(ApiException e) {
    final body = e.data;
    if (body != null) {
      return _alreadyRedeemed(body) ??
          CouponResult(failure: _failureFromBody(body));
    }
    // No body: offline or timed out. The message says which.
    return CouponResult(
      failure: CouponFailure(code: e.code ?? 'NETWORK', message: e.message),
    );
  }

  static const _unknownFailure = CouponFailure(code: 'SERVER_ERROR');

  static CouponFailure _failureFromBody(Map body) {
    return CouponFailure(
      code: '${body['code'] ?? 'SERVER_ERROR'}',
      message: '${body['message'] ?? ''}',
      supportNumber: '${body['supportNumber'] ?? ''}',
    );
  }
}
