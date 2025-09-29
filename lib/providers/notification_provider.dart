import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationProvider with ChangeNotifier {

  bool _isInitialized = false;
  bool _portfolioNotifications = true;
  bool _watchlistNotifications = true;
  bool _newsNotifications = true;
  bool _marketAlerts = true;
  String? _fcmToken;

  // Getters
  bool get isInitialized => _isInitialized;
  bool get portfolioNotifications => _portfolioNotifications;
  bool get watchlistNotifications => _watchlistNotifications;
  bool get newsNotifications => _newsNotifications;
  bool get marketAlerts => _marketAlerts;
  String? get fcmToken => _fcmToken;

  /// Initialize notification provider
  Future<void> initialize() async {
    try {
      await _loadNotificationSettings();
      await _loadFcmToken();

      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error initializing NotificationProvider: $e');
    }
  }

  /// Load notification settings from local storage
  Future<void> _loadNotificationSettings() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      _portfolioNotifications =
          prefs.getBool('portfolio_notifications') ?? true;
      _watchlistNotifications =
          prefs.getBool('watchlist_notifications') ?? true;
      _newsNotifications = prefs.getBool('news_notifications') ?? true;
      _marketAlerts = prefs.getBool('market_alerts') ?? true;
    } catch (e) {
      debugPrint('Error loading notification settings: $e');
    }
  }

  /// Load FCM token from local storage
  Future<void> _loadFcmToken() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      _fcmToken = prefs.getString('fcm_token');
    } catch (e) {
      debugPrint('Error loading FCM token: $e');
    }
  }

  /// Save notification settings to local storage
  Future<void> _saveNotificationSettings() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool('portfolio_notifications', _portfolioNotifications);
      await prefs.setBool('watchlist_notifications', _watchlistNotifications);
      await prefs.setBool('news_notifications', _newsNotifications);
      await prefs.setBool('market_alerts', _marketAlerts);
    } catch (e) {
      debugPrint('Error saving notification settings: $e');
    }
  }

  /// Update portfolio notifications setting
  Future<void> updatePortfolioNotifications(bool enabled) async {
    _portfolioNotifications = enabled;
    await _saveNotificationSettings();
    notifyListeners();
  }

  /// Update watchlist notifications setting
  Future<void> updateWatchlistNotifications(bool enabled) async {
    _watchlistNotifications = enabled;
    await _saveNotificationSettings();
    notifyListeners();
  }

  /// Update news notifications setting
  Future<void> updateNewsNotifications(bool enabled) async {
    _newsNotifications = enabled;
    await _saveNotificationSettings();
    notifyListeners();
  }

  /// Update market alerts setting
  Future<void> updateMarketAlerts(bool enabled) async {
    _marketAlerts = enabled;
    await _saveNotificationSettings();
    notifyListeners();
  }

  /// Show portfolio notification
  Future<void> showPortfolioNotification({
    required String assetName,
    required double changePercent,
    required bool isPositive,
  }) async {
    if (!_portfolioNotifications) return;
    // No-op: NotificationService removed
  }

  /// Show watchlist notification
  Future<void> showWatchlistNotification({
    required String assetName,
    required double currentPrice,
    required double targetPrice,
    required String alertType,
  }) async {
    if (!_watchlistNotifications) return;
    // No-op
  }

  /// Show news notification
  Future<void> showNewsNotification({
    required String title,
    required String summary,
  }) async {
    if (!_newsNotifications) return;
    // No-op
  }

  /// Show market alert notification
  Future<void> showMarketAlertNotification({
    required String title,
    required String message,
  }) async {
    if (!_marketAlerts) return;
    // No-op
  }

  /// Subscribe to notification topics
  Future<void> subscribeToTopics() async {
    try {
      // No-op
    } catch (e) {
      debugPrint('Error subscribing to topics: $e');
    }
  }

  /// Unsubscribe from notification topics
  Future<void> unsubscribeFromTopics() async {
    try {
      // No-op
    } catch (e) {
      debugPrint('Error unsubscribing from topics: $e');
    }
  }

  /// Get FCM token
  Future<String?> getFcmToken() async {
    try {
      // Token managed by Splash; optionally read from local storage
      SharedPreferences prefs = await SharedPreferences.getInstance();
      _fcmToken = prefs.getString('fcm_token');
      return _fcmToken;
    } catch (e) {
      debugPrint('Error getting FCM token: $e');
      return null;
    }
  }

  /// Schedule a notification
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  }) async {
    // No-op
  }

  /// Cancel all notifications
  Future<void> cancelAllNotifications() async {
    // No-op
  }

  /// Cancel specific notification
  Future<void> cancelNotification(int id) async {
    // No-op
  }

  /// Get scheduled notifications
  Future<List<dynamic>> getScheduledNotifications() async {
    return [];
  }

  /// Dispose provider
  @override
  void dispose() {
    super.dispose();
  }
}
