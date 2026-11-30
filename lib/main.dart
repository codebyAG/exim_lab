import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:exim_lab/core/services/firebase_messaging_service.dart';
import 'package:exim_lab/core/services/notification_router.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_in_app_messaging/firebase_in_app_messaging.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:exim_lab/core/services/analytics_service.dart';
import 'package:exim_lab/firebase_options.dart'; // User needs to generate this
import 'package:exim_lab/core/theme/light_theme.dart';
import 'package:exim_lab/core/theme/dark_theme.dart';
import 'package:exim_lab/core/theme/theme_provider.dart';
import 'package:exim_lab/features/courses/presentation/states/course_details_state.dart';
import 'package:exim_lab/features/courses/presentation/states/course_state.dart';
import 'package:exim_lab/features/freevideos/presentation/states/free_video_state.dart';

import 'package:exim_lab/localization/app_localization.dart';
import 'package:exim_lab/localization/locale_provider.dart';
import 'package:flutter/material.dart';
import 'package:exim_lab/features/splash/presentation/screens/splash_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:exim_lab/features/login/presentations/states/auth_provider.dart';
import 'package:exim_lab/features/quiz/presentation/states/quiz_provider.dart';
import 'package:exim_lab/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:provider/provider.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:sizer/sizer.dart';
import 'dart:developer';

import 'package:exim_lab/features/news/data/services/news_service.dart';
import 'package:exim_lab/features/news/presentation/providers/news_provider.dart';
import 'package:exim_lab/features/notifications/presentation/providers/notifications_provider.dart';
import 'package:exim_lab/features/module_manager/presentation/providers/module_provider.dart';
import 'package:exim_lab/features/module_manager/data/services/module_service.dart';

import 'package:exim_lab/features/dashboard/presentation/providers/exchange_rate_provider.dart';
import 'package:exim_lab/features/shorts/data/services/shorts_service.dart';
import 'package:exim_lab/features/shorts/presentation/providers/shorts_provider.dart';

import 'package:exim_lab/features/chat/presentation/providers/chat_provider.dart';

import 'package:exim_lab/features/dashboard/data/services/referrer_service.dart';
import 'package:exim_lab/features/payments/presentation/providers/payment_provider.dart';
import 'package:exim_lab/features/app_content/presentation/providers/app_content_provider.dart';

import 'package:exim_lab/features/journey/presentation/providers/journey_provider.dart';
import 'package:exim_lab/core/providers/config_provider.dart';
import 'dart:async';
import 'package:exim_lab/core/widgets/floating_help_button.dart';
import 'package:exim_lab/features/premium/presentation/providers/premium_provider.dart';
import 'package:exim_lab/features/one_on_one/presentation/providers/one_on_one_provider.dart';
import 'package:exim_lab/features/profile_questions/presentation/providers/profile_questions_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final newsService = NewsService();
  // Moved AnalyticsService creation after Firebase.initializeApp to avoid early instance access

  // 🔥 Firebase Init
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseAnalytics.instance;
    FirebaseInAppMessaging.instance.setAutomaticDataCollectionEnabled(true);
  } catch (e) {
    log(
      "⚠️ Firebase initialization failed (Missing firebase_options.dart?): $e",
    );
  }

  final analyticsService = AnalyticsService();

  // 🔔 Awesome Notifications Init
  AwesomeNotifications().initialize(
    null, // icon: null uses default app icon
    [
      NotificationChannel(
        channelGroupKey: 'basic_test',
        channelKey: 'basic',
        channelName: 'Basic notifications',
        channelDescription: 'Notification channel for basic tests',
        channelShowBadge: true,
        importance: NotificationImportance.High,
      ),
    ],
  );

  // 🔔 Notification tap → in-app routing (e.g. news details)
  AwesomeNotifications().setListeners(
    onActionReceivedMethod: NotificationRouter.onActionReceived,
  );

  // 📨 Firebase Messaging Setup. Not awaited: the permission dialog and the
  // network calls must not hold back the first screen.
  FirebaseMessaging.onBackgroundMessage(
    FirebaseMessagingService.firebaseBackgroundMessage,
  );
  unawaited(_setupMessaging());

  // 🔒 LOCK ORIENTATION (PORTRAIT ONLY)
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final themeProvider = ThemeProvider();
  await themeProvider.loadTheme();

  final localeProvider = LocaleProvider();
  await localeProvider.loadLocale();

  final moduleProvider = ModuleProvider(ModuleService());
  // Removed await moduleProvider.fetchModules() — handled in Splash/Dashboard

  final shortsProvider = ShortsProvider(ShortsService());
  // await shortsProvider.fetchShorts(); // Maybe await this too if critical, or let it load in background

  // 📊 Check Install Referrer (Public API - No Token)
  ReferrerService().trackInstallSource();

  final configProvider = ConfigProvider();
  unawaited(configProvider.loadConfig());

  // Payments: config is public; entitlements + pending-order recovery run in
  // the background here and again on every app resume.
  final paymentProvider = PaymentProvider();
  final authProvider = AuthProvider();
  paymentProvider.onPremiumChanged = authProvider.refreshMembershipStatus;
  unawaited(paymentProvider.refresh());

  // Home media manifest: serves cached files instantly, syncs in background.
  final appContentProvider = AppContentProvider();
  unawaited(appContentProvider.load());

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => themeProvider),
        ChangeNotifierProvider(create: (_) => localeProvider),
        ChangeNotifierProvider(create: (_) => CoursesState()),
        ChangeNotifierProvider(create: (_) => CourseDetailsState()),
        ChangeNotifierProvider(create: (_) => FreeVideosState()..load()),
        ChangeNotifierProvider(create: (_) => QuizProvider()),
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider.value(value: shortsProvider),
        ChangeNotifierProvider(create: (_) => ExchangeRateProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
        ChangeNotifierProvider(create: (_) => JourneyProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => NewsProvider(newsService)),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ChangeNotifierProvider(create: (_) => PremiumProvider()),
        ChangeNotifierProvider(create: (_) => OneOnOneProvider()),
        ChangeNotifierProvider(create: (_) => ProfileQuestionsProvider()),
        ChangeNotifierProvider.value(value: configProvider),
        ChangeNotifierProvider.value(value: paymentProvider),
        ChangeNotifierProvider.value(value: appContentProvider),
        ChangeNotifierProvider.value(value: moduleProvider),
        Provider.value(value: analyticsService),
      ],
      child: const EximLabApp(),
    ),
  );
}

Future<void> _setupMessaging() async {
  try {
    final messaging = FirebaseMessagingService();
    // Tap routing first: it doesn't depend on the permission answer.
    await messaging.setupInteractedMessage();
    await messaging.setupFirebase();
    await messaging.setupTokenSync(); // Listen for refresh
    await messaging.getFirebaseToken();
    await messaging.subsScribetoAlltopic();
  } catch (e) {
    log("⚠️ Messaging setup failed: $e");
  }
}

class EximLabApp extends StatelessWidget {
  const EximLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final localeProvider = context.watch<LocaleProvider>();

    return Sizer(
      builder: (context, orientation, deviceType) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorKey: NotificationRouter.navigatorKey,
          title: 'Import Export',
          // 🌗 THEME
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: themeProvider.themeMode,

          // 🌍 LOCALIZATION
          locale: localeProvider.locale,
          supportedLocales: const [Locale('en'), Locale('hi')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          navigatorObservers: [
            context.read<AnalyticsService>().getAnalyticsObserver(),
            context.read<AnalyticsService>().getCustomObserver(),
          ],

          // 🆘 Global draggable help button over every screen
          builder: (context, child) =>
              FloatingHelpButton(child: child ?? const SizedBox()),

          home: const SplashScreen(),
        );
      },
    );
  }
}
