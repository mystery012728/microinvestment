import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/notification_service.dart';

class NotificationProvider with ChangeNotifier {
  final NotificationService _notificationService = NotificationService();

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
      await _notificationService.initialize();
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
      _fcmToken = await _notificationService.getSavedFcmToken();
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

    await _notificationService.showPortfolioNotification(
      assetName: assetName,
      changePercent: changePercent,
      isPositive: isPositive,
    );
  }

  /// Show watchlist notification
  Future<void> showWatchlistNotification({
    required String assetName,
    required double currentPrice,
    required double targetPrice,
    required String alertType,
  }) async {
    if (!_watchlistNotifications) return;

    await _notificationService.showWatchlistNotification(
      assetName: assetName,
      currentPrice: currentPrice,
      targetPrice: targetPrice,
      alertType: alertType,
    );
  }

  /// Show news notification
  Future<void> showNewsNotification({
    required String title,
    required String summary,
  }) async {
    if (!_newsNotifications) return;

    await _notificationService.showNewsNotification(
      title: title,
      summary: summary,
    );
  }

  /// Show market alert notification
  Future<void> showMarketAlertNotification({
    required String title,
    required String message,
  }) async {
    if (!_marketAlerts) return;

    await _notificationService.showCustomNotification(
      title: title,
      body: message,
      data: {
        'type': 'market_alert',
        'title': title,
        'message': message,
      },
    );
  }

  /// Subscribe to notification topics
  Future<void> subscribeToTopics() async {
    try {
      if (_portfolioNotifications) {
        await _notificationService.subscribeToTopic('portfolio_updates');
      }
      if (_watchlistNotifications) {
        await _notificationService.subscribeToTopic('watchlist_alerts');
      }
      if (_newsNotifications) {
        await _notificationService.subscribeToTopic('market_news');
      }
      if (_marketAlerts) {
        await _notificationService.subscribeToTopic('market_alerts');
      }
    } catch (e) {
      debugPrint('Error subscribing to topics: $e');
    }
  }

  /// Unsubscribe from notification topics
  Future<void> unsubscribeFromTopics() async {
    try {
      await _notificationService.unsubscribeFromTopic('portfolio_updates');
      await _notificationService.unsubscribeFromTopic('watchlist_alerts');
      await _notificationService.unsubscribeFromTopic('market_news');
      await _notificationService.unsubscribeFromTopic('market_alerts');
    } catch (e) {
      debugPrint('Error unsubscribing from topics: $e');
    }
  }

  /// Get FCM token
  Future<String?> getFcmToken() async {
    try {
      _fcmToken = _notificationService.fcmToken;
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
    await _notificationService.scheduleNotification(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      payload: payload,
    );
  }

  /// Cancel all notifications
  Future<void> cancelAllNotifications() async {
    await _notificationService.cancelAllNotifications();
  }

  /// Cancel specific notification
  Future<void> cancelNotification(int id) async {
    await _notificationService.cancelNotification(id);
  }

  /// Get scheduled notifications
  Future<List<dynamic>> getScheduledNotifications() async {
    return await _notificationService.getScheduledNotifications();
  }

  /// Dispose provider
  @override
  void dispose() {
    _notificationService.dispose();
    super.dispose();
  }
}
