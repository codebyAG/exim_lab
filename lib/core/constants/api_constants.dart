class ApiConstants {
  ApiConstants._();

  // 🌐 BASE URL
  static const String baseUrl = 'http://52.35.230.229:3006';
  static const String aiChathost = 'http://52.35.230.229:3004';

  // 📌 ENDPOINTS
  static const String courses = '/api/courses';
  static const String myCourses = '/api/courses/my';

  static const String aiChat = "$aiChathost/api/chat";

  // 🧠 QUIZ API
  static const String quizTopics = '$baseUrl/api/quizzes/topics';
  static const String getAllQuestions =
      '$baseUrl/api/quizzes/topics/getAllQuestions';
  static const String quizAttempts = '$baseUrl/api/quizzes/attempts';

  // 🔑 AUTH API
  static const String auth = '$baseUrl/api/auth';
  static const String verifyOtp = '$baseUrl/api/auth/verify-otp';
  static const String userProfile = '$baseUrl/api/user/profile';
  static const String dashboard = '$baseUrl/api/dashboard';
  static const String dashboardSections = '$baseUrl/api/dashboard/sections';
  static const String dashboardBanners = '$baseUrl/api/dashboard/banners';
  static const String appOpen = '$baseUrl/api/app-open';
  static String appOpenPopupDismiss(String popupId) =>
      '$baseUrl/api/app-open/popup/${Uri.encodeComponent(popupId)}/dismiss';
  static const String dashboardPopular =
      '$baseUrl/api/dashboard/courses/popular';
  static const String dashboardRecommended =
      '$baseUrl/api/dashboard/courses/recommended';
  static const String dashboardContinue = '$baseUrl/api/dashboard/continue';
  static const String dashboardFreeVideos =
      '$baseUrl/api/dashboard/free-videos';
  static const String dashboardShorts = '$baseUrl/api/dashboard/shorts';
  static const String exchangeRates = '$baseUrl/api/dashboard/exchange-rates';
  static const String news = '$baseUrl/api/news';
  static const String notifications = '$baseUrl/api/notifications';
  static const String appModules = '$baseUrl/api/app-modules';
  static const String shortVideos = '$baseUrl/api/short-videos';
  static const String logAnalytics = '$baseUrl/api/analytics/track';
  static const String logEventImmediate = '$baseUrl/api/analytics/log-event';
  static const String logInstall = '$baseUrl/api/analytics/log-install';
  static const String checkMembership = '$baseUrl/api/subscriptions/me/status';
  static const String socialLinks = '$baseUrl/api/config/social-links';
  static const String seminarHome = '$baseUrl/api/seminars/home';
  static const String seminarDetail = '$baseUrl/api/seminars';

  // ❓ PROFILE QUESTIONS (home banner + lead capture)
  static const String profileQuestions = '$baseUrl/api/profile-questions';
  static const String profileQuestionsAnswers =
      '$baseUrl/api/profile-questions/answers';

  // 🤖 AI ASSISTANT
  static const String assistantStarters = '$baseUrl/api/assistant/starters';
  static const String assistantChat = '$baseUrl/api/assistant/chat';
  static const String assistantConversations =
      '$baseUrl/api/assistant/conversations';

  // 👤 FOUNDER API
  static const String founder = '$baseUrl/api/founder';

  // 🗺️ JOURNEY API
  static const String journeyConfig = '$baseUrl/api/journey/config';
  static const String journeyProgress = '$baseUrl/api/journey/progress';

  // 💬 COMMUNITY CHAT API
  static const String chatRooms = '$baseUrl/api/chat/rooms';
  static String chatMessages(dynamic roomId, {String? cursor, int limit = 50}) {
    String url = '$baseUrl/api/chat/rooms/$roomId/messages?limit=$limit';
    if (cursor != null) url += '&cursor=$cursor';
    return url;
  }

  static String chatSendMessage(dynamic roomId) =>
      '$baseUrl/api/chat/rooms/$roomId/messages';

  // 💎 PREMIUM FEATURES PAGE
  static const String premiumFeaturesConfig =
      '$baseUrl/api/premium-features/config';

  // 🤝 ONE-ON-ONE CLASSES PAGE
  static const String oneOnOneConfig = '$baseUrl/api/one-on-one/config';

  // 💳 PAYMENTS (Razorpay)
  static const String paymentsConfig = '$baseUrl/api/payments/config';
  static const String paymentsOrder = '$baseUrl/api/payments/order';
  static const String paymentsVerify = '$baseUrl/api/payments/verify';
  static const String paymentsFailed = '$baseUrl/api/payments/failed';
  static const String paymentsEntitlements =
      '$baseUrl/api/payments/entitlements';
  static String paymentsStatus(String orderId) =>
      '$baseUrl/api/payments/status/$orderId';

  // 🎟 COUPONS (offline buyers activate without payment)
  static const String couponsAvailable = '$baseUrl/api/coupons/available';
  static const String couponsPreview = '$baseUrl/api/coupons/preview';
  static const String couponsRedeem = '$baseUrl/api/coupons/redeem';

  // 📼 WEBINAR REPLAY
  static const String webinarReplayCurrent =
      '$baseUrl/api/webinar-replay/current';
  static String webinarReplayComments(String webinarId) =>
      '$baseUrl/api/webinar-replay/$webinarId/comments';

  // 🎞 APP CONTENT (hero / testimonials / success stories manifest)
  static const String appContentManifest = '$baseUrl/api/app-content/manifest';

  // ⏱ TIMEOUTS
  static const int connectTimeout = 15000;
  static const int receiveTimeout = 15000;
}
