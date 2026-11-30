import 'dart:developer' as developer;
import 'package:flutter/material.dart';
import 'package:exim_lab/features/login/data/data_sources/auth_data_source.dart';
import 'package:exim_lab/features/login/data/models/user_model.dart';
import 'package:exim_lab/core/services/shared_pref_service.dart';
import 'package:exim_lab/core/services/analytics_service.dart';
import 'package:exim_lab/core/constants/analytics_constants.dart';
import 'package:exim_lab/features/payments/data/services/payment_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:io';

class AuthProvider extends ChangeNotifier {
  final AuthDataSource _dataSource = AuthDataSource();
  final SharedPrefService _sharedPrefService = SharedPrefService();
  final AnalyticsService _analytics = AnalyticsService();

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  String? _otpMessage;
  String? get otpMessage => _otpMessage;

  String? _currentMobile;
  String? get currentMobile => _currentMobile;

  UserModel? _user;
  UserModel? get user => _user;

  /// True when the number being verified had no account before this OTP.
  bool _isNewUser = false;
  bool get isNewUser => _isNewUser;

  AuthProvider() {
    _loadUser();
  }

  Future<void> _loadUser() async {
    _user = await _sharedPrefService.getUser();
    if (_user != null) {
      await _analytics.setUserId(_user!.id);
      _analytics.setUserMobile(_user!.mobile);
      await _analytics.setUserProperty(name: 'role', value: _user!.role);
      await _analytics.setUserProperty(
        name: AnalyticsConstants.phoneNumber,
        value: _user!.mobile,
      );
    }
    notifyListeners();
  }

  Future<bool> checkLoginStatus() async {
    final token = await _sharedPrefService.getToken();
    if (token != null && token.isNotEmpty) {
      if (_user == null) {
        await _loadUser();
      }
      return true;
    }
    return false;
  }

  Future<bool> sendOtp(String mobile) async {
    _isLoading = true;
    _error = null;
    _currentMobile = mobile;
    notifyListeners();

    try {
      final response = await _dataSource.sendOtp(mobile);
      _otpMessage = response['message'];
      // Strict `== false`: an absent flag must not put the code step in the way.
      _isNewUser = response['userExists'] == false;

      // 💡 Prevent tour for existing users
      if (response['userExists'] == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('dashboard_v3_tour_seen', true);
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> verifyOtp(String otp) async {
    if (_currentMobile == null) {
      _error = "Mobile number missing. Please try login again.";
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final fcmToken = await _sharedPrefService.getFcmToken();
      final deviceId = await _getDeviceId();

      final response = await _dataSource.verifyOtp(
        mobile: _currentMobile!,
        otp: otp,
        fcmToken: fcmToken,
        deviceId: deviceId,
      );

      if (response['user'] != null) {
        _user = UserModel.fromJson(response['user']);
        await _sharedPrefService.saveUser(_user!);
      }



      if (response['token'] != null) {
        await _sharedPrefService.saveToken(response['token']);
        await refreshMembershipStatus(); // Refresh premium status on login
      }

      // 📊 ANALYTICS
      if (_user != null) {
        await _analytics.setUserId(_user!.id);
        _analytics.setUserMobile(_user!.mobile);
        await _analytics.setUserProperty(name: 'role', value: _user!.role);
        await _analytics.setUserProperty(
          name: AnalyticsConstants.phoneNumber,
          value: _user!.mobile,
        );
        await _analytics.logLogin(method: 'otp');
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _sharedPrefService.clearUser();
    await _sharedPrefService.clearToken();
    await _sharedPrefService.clearTourStatus();
    await _analytics.logLogout();
    _user = null;
    notifyListeners();
  }

  Future<String?> _getDeviceId() async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        return androidInfo.id; // unique ID on Android
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        return iosInfo.identifierForVendor; // unique ID on iOS
      }
    } catch (e) {
      // ignore
    }
    return null;
  }

  Future<void> fetchProfile() async {
    try {
      final response = await _dataSource.getProfile();
      // Assuming response is UserModel compatible or has 'data'
      // If response is the user object directly:
      if (response['data'] != null) {
        _user = UserModel.fromJson(response['data']);
        await _sharedPrefService.saveUser(_user!);
        await refreshMembershipStatus(); // Refresh premium status
        notifyListeners();
      } else if (response['_id'] != null) {
        // Direct object
        _user = UserModel.fromJson(response);
        await _sharedPrefService.saveUser(_user!);
        // Update analytics properties on profile fetch too
        _analytics.setUserMobile(_user!.mobile);
        await _analytics.setUserProperty(
          name: AnalyticsConstants.phoneNumber,
          value: _user!.mobile,
        );
        await refreshMembershipStatus(); // Refresh premium status
        notifyListeners();
      }
    } catch (e) {
      // Fetch Profile Error: $e
    }
  }

  Future<bool> updateProfile(Map<String, dynamic> data) async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await _dataSource.updateProfile(data);
      if (response['data'] != null) {
        _user = UserModel.fromJson(response['data']);
        await _sharedPrefService.saveUser(_user!);
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        // Some APIs return "success": true without data, or updated user
        await fetchProfile(); // Refresh to be safe
        _isLoading = false;
        notifyListeners();
        return true;
      }
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> refreshMembershipStatus() async {
    try {
      if (_user == null) return;
      final response = await _dataSource.checkMembership();
      final isActive = response['active'] == true;

      // A premium bought in-app lives in /payments/entitlements. Treat the
      // user as premium if EITHER source says so, so a successful payment
      // unlocks the app even if the subscription record lags behind.
      bool? paidPremium;
      try {
        final ent = await PaymentService().fetchEntitlements();
        paidPremium =
            ent.isPremium &&
            (ent.premiumUntil == null ||
                ent.premiumUntil!.isAfter(DateTime.now()));
      } catch (_) {
        // Unknown (offline etc.): never downgrade a paying user on a failure.
        paidPremium = null;
      }
      final premium =
          isActive || (paidPremium ?? (_user?.isPremium ?? false));

      developer.log(
        'Membership Check Result -> active: $isActive, paid: $paidPremium',
        name: 'AUTH',
      );

      if ((response['active'] != null || paidPremium != null) &&
          _user != null) {
        final updatedUser = UserModel(
          id: _user!.id,
          name: _user!.name,
          mobile: _user!.mobile,
          role: _user!.role,
          organizationId: _user!.organizationId,
          email: _user!.email,
          avatarUrl: _user!.avatarUrl,
          isPremium: premium,
          stats: _user!.stats,
          interestedIn: _user!.interestedIn,
        );
        _user = updatedUser;
        await _sharedPrefService.saveUser(_user!);
        notifyListeners();
      }
    } catch (e) {
      // Membership Check Error
    }
  }
}
