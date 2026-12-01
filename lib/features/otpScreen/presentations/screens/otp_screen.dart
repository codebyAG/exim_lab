import 'dart:async';

import 'package:animate_do/animate_do.dart';
import 'package:exim_lab/features/coupons/data/services/coupon_service.dart';
import 'package:exim_lab/features/coupons/presentation/screens/coupon_code_screen.dart';
import 'package:exim_lab/features/login/presentations/states/auth_provider.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:exim_lab/features/dashboard/presentation/screens/dashboard.dart';
import 'package:exim_lab/features/module_manager/presentation/providers/module_provider.dart';
import 'package:provider/provider.dart';
import 'package:smart_auth/smart_auth.dart';
import 'package:flutter/foundation.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  String _otp = "";
  int _resendSeconds = 30;
  Timer? _resendTimer;
  final TextEditingController _pinController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _startResendTimer();
    _initSmsListener();
  }

  Future<void> _initSmsListener() async {
    try {
      final res = await SmartAuth.instance.getSmsWithUserConsentApi();

      if (!mounted) return;

      final code = res.data?.code;
      if (code != null) {
        setState(() {
          _pinController.text = code;
          _otp = code;
        });
        _handleVerify();
      }
    } catch (e) {
      if (kDebugMode) {
        print("OTP AutoFill Error: $e");
      }
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _pinController.dispose();
    // In SmartAuth 3.x, remove listeners to be safe
    SmartAuth.instance.removeUserConsentApiListener();
    super.dispose();
  }

  void _startResendTimer() {
    _resendSeconds = 30;
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_resendSeconds > 0) {
          _resendSeconds--;
        } else {
          timer.cancel();
        }
      });
    });
  }

  void _handleResend() async {
    if (_resendSeconds > 0) return;
    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.sendOtp(
      authProvider.currentMobile ?? '',
    );
    if (success && mounted) {
      _startResendTimer();
    }
  }

  void _handleVerify() async {
    final t = AppLocalizations.of(context);
    if (_otp.length != 4) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(t.translate('enter_valid_otp'))));
      return;
    }

    final authProvider = context.read<AuthProvider>();
    // Taken before the awaits: Back may remove this screen while they run,
    // and a signed-in user must still reach the dashboard.
    final navigator = Navigator.of(context);
    final moduleProvider = context.read<ModuleProvider>();
    final success = await authProvider.verifyOtp(_otp);

    if (success) {
      // 🚀 REFRESH MODULES FOR THE NEW USER
      await moduleProvider.fetchModules();

      // New signups with no offer waiting get a skippable code step. When an
      // offer is waiting, the dashboard shows the activation sheet itself.
      final askForCode =
          authProvider.isNewUser &&
          (await CouponService().available().timeout(
            const Duration(seconds: 5),
            onTimeout: () => const [],
          )).isEmpty;

      if (!navigator.mounted) return;
      void openDashboard() => navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => DashboardScreen()),
        (route) => false,
      );

      if (askForCode) {
        navigator.pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => CouponCodeScreen(onDone: openDashboard),
          ),
          (route) => false,
        );
      } else {
        openDashboard();
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            authProvider.error ?? t.translate('verification_failed'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final t = AppLocalizations.of(context);
    final phone = context.read<AuthProvider>().currentMobile;
    final isSubmitting = context.watch<AuthProvider>().isLoading;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: cs.surface,
      body: Stack(
        children: [
          SafeArea(
            child: CustomScrollView(
              physics: const ClampingScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // BACK
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: Icon(Icons.arrow_back, color: cs.onSurface),
                          padding: EdgeInsets.zero,
                        ),

                        const SizedBox(height: 20),

                        // BRAND MARK
                        FadeInDown(
                          duration: const Duration(milliseconds: 600),
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: cs.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.lock_open_rounded,
                              color: cs.primary,
                              size: 28,
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // HEADER
                        FadeInDown(
                          delay: const Duration(milliseconds: 100),
                          duration: const Duration(milliseconds: 600),
                          child: Text(
                            t.translate('verify_number'),
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        // SUBTITLE — with phone number
                        FadeInDown(
                          delay: const Duration(milliseconds: 200),
                          duration: const Duration(milliseconds: 600),
                          child: phone != null
                              ? RichText(
                                  text: TextSpan(
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      color: cs.onSurface.withValues(
                                        alpha: 0.55,
                                      ),
                                    ),
                                    children: [
                                      TextSpan(
                                        text: '${t.translate('otp_sent_to')}  ',
                                      ),
                                      TextSpan(
                                        text: '+91 $phone',
                                        style: TextStyle(
                                          color: cs.onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : Text(
                                  t.translate('otp_subtitle'),
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: cs.onSurface.withValues(alpha: 0.55),
                                  ),
                                ),
                        ),

                        const SizedBox(height: 44),

                        // OTP FIELD — box shape
                        FadeInLeft(
                          delay: const Duration(milliseconds: 350),
                          duration: const Duration(milliseconds: 500),
                          child: PinCodeTextField(
                            controller: _pinController,
                            appContext: context,
                            length: 4,
                            keyboardType: TextInputType.number,
                            autoFocus: true,
                            animationType: AnimationType.scale,
                            cursorColor: cs.primary,
                            textStyle: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: cs.onSurface,
                            ),
                            pinTheme: PinTheme(
                              shape: PinCodeFieldShape.box,
                              borderRadius: BorderRadius.circular(14),
                              fieldHeight: 60,
                              fieldWidth: 60,
                              activeFillColor: cs.primary.withValues(
                                alpha: 0.08,
                              ),
                              selectedFillColor: cs.primary.withValues(
                                alpha: 0.08,
                              ),
                              inactiveFillColor: cs.onSurface.withValues(
                                alpha: 0.04,
                              ),
                              activeColor: cs.primary,
                              selectedColor: cs.primary,
                              inactiveColor: cs.outline.withValues(alpha: 0.5),
                              borderWidth: 1.5,
                            ),
                            enableActiveFill: true,
                            onChanged: (value) {
                              setState(() => _otp = value);
                              if (value.length == 4) {
                                _handleVerify();
                              }
                            },
                          ),
                        ),

                        const SizedBox(height: 16),

                        // RESEND
                        FadeInLeft(
                          delay: const Duration(milliseconds: 450),
                          duration: const Duration(milliseconds: 500),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _resendSeconds > 0
                                  ? null
                                  : _handleResend,
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                _resendSeconds > 0
                                    ? '${t.translate('resend_otp')} (${_resendSeconds}s)'
                                    : t.translate('resend_otp'),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: _resendSeconds > 0
                                      ? cs.onSurface.withValues(alpha: 0.35)
                                      : cs.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 36),

                        // VERIFY BUTTON
                        Consumer<AuthProvider>(
                          builder: (context, provider, child) {
                            return FadeInUp(
                              delay: const Duration(milliseconds: 550),
                              duration: const Duration(milliseconds: 500),
                              child: SizedBox(
                                width: double.infinity,
                                height: 56,
                                child: ElevatedButton(
                                  onPressed: provider.isLoading
                                      ? null
                                      : _handleVerify,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: cs.primary,
                                    foregroundColor: cs.onPrimary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    elevation: 0,
                                  ),
                                  child: provider.isLoading
                                      ? SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            color: cs.onPrimary,
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      : Text(
                                          t.translate('verify'),
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                ),
                              ),
                            );
                          },
                        ),

                        const Spacer(),

                        // FOOTER
                        Padding(
                          padding: const EdgeInsets.only(bottom: 20),
                          child: Center(
                            child: FadeInUp(
                              delay: const Duration(milliseconds: 700),
                              duration: const Duration(milliseconds: 500),
                              child: Text(
                                t.translate('otp_footer'),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: cs.onSurface.withValues(alpha: 0.4),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 🔄 Dialog-style blocking loader while verifying OTP
          if (isSubmitting)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.3),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                        color: cs.primary,
                        strokeWidth: 3,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
