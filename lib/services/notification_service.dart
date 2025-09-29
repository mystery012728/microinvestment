// import 'dart:convert';
// import 'dart:io';
// import 'package:firebase_messaging/firebase_messaging.dart';
// import 'package:flutter/foundation.dart';
// import 'package:flutter_local_notifications/flutter_local_notifications.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import 'package:permission_handler/permission_handler.dart';
// import 'package:timezone/timezone.dart' as tz;
// import 'package:timezone/data/latest.dart' as tz;
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
//
// class NotificationService {
//   static final NotificationService _instance = NotificationService._internal();
//   factory NotificationService() => _instance;
//   NotificationService._internal();
//
//   final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
//   final FlutterLocalNotificationsPlugin _localNotifications =
//       FlutterLocalNotificationsPlugin();
//
//   String? _fcmToken;
//   bool _isInitialized = false;
//
//   // Getters
//   String? get fcmToken => _fcmToken;
//   bool get isInitialized => _isInitialized;
//
//   /// Initialize notification service
//   Future<void> initialize() async {
//     if (_isInitialized) return;
//
//     try {
//       // Request permissions
//       await _requestPermissions();
//
//       // Initialize local notifications
//       await _initializeLocalNotifications();
//
//       // Initialize Firebase messaging
//       await _initializeFirebaseMessaging();
//
//       // Get FCM token
//       await _getFcmToken();
//
//       // Set up message handlers
//       _setupMessageHandlers();
//
//       _isInitialized = true;
//       debugPrint('NotificationService initialized successfully');
//     } catch (e) {
//       debugPrint('Error initializing NotificationService: $e');
//       rethrow;
//     }
//   }
//
//   /// Request notification permissions
//   Future<void> _requestPermissions() async {
//     // Request notification permissions
//     NotificationSettings settings = await _firebaseMessaging.requestPermission(
//       alert: true,
//       announcement: false,
//       badge: true,
//       carPlay: false,
//       criticalAlert: false,
//       provisional: false,
//       sound: true,
//     );
//
//     debugPrint('User granted permission: ${settings.authorizationStatus}');
//
//     // Request additional permissions for Android
//     if (Platform.isAndroid) {
//       await Permission.notification.request();
//     }
//   }
//
//   /// Initialize local notifications
//   Future<void> _initializeLocalNotifications() async {
//     const AndroidInitializationSettings initializationSettingsAndroid =
//         AndroidInitializationSettings('@mipmap/ic_launcher');
//
//     const DarwinInitializationSettings initializationSettingsIOS =
//         DarwinInitializationSettings(
//       requestAlertPermission: true,
//       requestBadgePermission: true,
//       requestSoundPermission: true,
//     );
//
//     const InitializationSettings initializationSettings =
//         InitializationSettings(
//       android: initializationSettingsAndroid,
//       iOS: initializationSettingsIOS,
//     );
//
//     await _localNotifications.initialize(
//       initializationSettings,
//       onDidReceiveNotificationResponse: _onNotificationTapped,
//     );
//   }
//
//   /// Initialize Firebase messaging
//   Future<void> _initializeFirebaseMessaging() async {
//     // Set up foreground message handler
//     FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
//
//     // Set up background message handler
//     FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
//
//     // Handle notification when app is opened from terminated state
//     FirebaseMessaging.instance.getInitialMessage().then(_handleInitialMessage);
//
//     // Handle notification when app is in background
//     FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);
//   }
//
//   /// Get FCM token
//   Future<void> _getFcmToken() async {
//     try {
//       _fcmToken = await _firebaseMessaging.getToken();
//       debugPrint('FCM Token: $_fcmToken');
//
//       // Save token to local storage
//       if (_fcmToken != null) {
//         await _saveFcmToken(_fcmToken!);
//         await _syncTokenToFirestore(_fcmToken!);
//       }
//
//       // Listen for token refresh
//       _firebaseMessaging.onTokenRefresh.listen((newToken) {
//         _fcmToken = newToken;
//         _saveFcmToken(newToken);
//         debugPrint('FCM Token refreshed: $newToken');
//         _syncTokenToFirestore(newToken);
//       });
//     } catch (e) {
//       debugPrint('Error getting FCM token: $e');
//     }
//   }
//
//   /// Sync token to Firestore for the currently signed-in user
//   Future<void> _syncTokenToFirestore(String token) async {
//     try {
//       final User? user = FirebaseAuth.instance.currentUser;
//       if (user == null) return; // not logged in
//
//       await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
//         'user_fcm_token': token,
//         'fcm_updated_at': FieldValue.serverTimestamp(),
//       }, SetOptions(merge: true));
//       debugPrint('Synced FCM token to Firestore for uid ${user.uid}');
//     } catch (e) {
//       debugPrint('Error syncing FCM token to Firestore: $e');
//     }
//   }
//
//   /// Save FCM token to local storage
//   Future<void> _saveFcmToken(String token) async {
//     try {
//       SharedPreferences prefs = await SharedPreferences.getInstance();
//       await prefs.setString('fcm_token', token);
//     } catch (e) {
//       debugPrint('Error saving FCM token: $e');
//     }
//   }
//
//   /// Get saved FCM token from local storage
//   Future<String?> getSavedFcmToken() async {
//     try {
//       SharedPreferences prefs = await SharedPreferences.getInstance();
//       return prefs.getString('fcm_token');
//     } catch (e) {
//       debugPrint('Error getting saved FCM token: $e');
//       return null;
//     }
//   }
//
//   /// Set up message handlers
//   void _setupMessageHandlers() {
//     // Handle foreground messages
//     FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
//
//     // Handle background messages
//     FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
//
//     // Handle when app is opened from notification
//     FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);
//   }
//
//   /// Handle foreground messages
//   void _handleForegroundMessage(RemoteMessage message) {
//     debugPrint('Got a message whilst in the foreground!');
//     debugPrint('Message data: ${message.data}');
//
//     if (message.notification != null) {
//       debugPrint(
//           'Message also contained a notification: ${message.notification}');
//       _showLocalNotification(message);
//     }
//   }
//
//   /// Handle initial message when app is opened from terminated state
//   void _handleInitialMessage(RemoteMessage? message) {
//     if (message != null) {
//       debugPrint(
//           'App opened from terminated state with message: ${message.data}');
//       // Handle the message data as needed
//     }
//   }
//
//   /// Handle message when app is opened from background
//   void _handleMessageOpenedApp(RemoteMessage message) {
//     debugPrint('App opened from background with message: ${message.data}');
//     // Handle the message data as needed
//   }
//
//   /// Show local notification
//   Future<void> _showLocalNotification(RemoteMessage message) async {
//     const AndroidNotificationDetails androidPlatformChannelSpecifics =
//         AndroidNotificationDetails(
//       'microinvestment_channel',
//       'MicroInvestment Notifications',
//       channelDescription: 'Notifications for MicroInvestment app',
//       importance: Importance.max,
//       priority: Priority.high,
//       showWhen: true,
//       enableVibration: true,
//       playSound: true,
//     );
//
//     const DarwinNotificationDetails iOSPlatformChannelSpecifics =
//         DarwinNotificationDetails(
//       presentAlert: true,
//       presentBadge: true,
//       presentSound: true,
//     );
//
//     const NotificationDetails platformChannelSpecifics = NotificationDetails(
//       android: androidPlatformChannelSpecifics,
//       iOS: iOSPlatformChannelSpecifics,
//     );
//
//     await _localNotifications.show(
//       DateTime.now().millisecondsSinceEpoch.remainder(100000),
//       message.notification?.title ?? 'New Notification',
//       message.notification?.body ?? '',
//       platformChannelSpecifics,
//       payload: json.encode(message.data),
//     );
//   }
//
//   /// Show custom local notification
//   Future<void> showCustomNotification({
//     required String title,
//     required String body,
//     String? payload,
//     Map<String, dynamic>? data,
//   }) async {
//     const AndroidNotificationDetails androidPlatformChannelSpecifics =
//         AndroidNotificationDetails(
//       'microinvestment_channel',
//       'MicroInvestment Notifications',
//       channelDescription: 'Notifications for MicroInvestment app',
//       importance: Importance.max,
//       priority: Priority.high,
//       showWhen: true,
//       enableVibration: true,
//       playSound: true,
//     );
//
//     const DarwinNotificationDetails iOSPlatformChannelSpecifics =
//         DarwinNotificationDetails(
//       presentAlert: true,
//       presentBadge: true,
//       presentSound: true,
//     );
//
//     const NotificationDetails platformChannelSpecifics = NotificationDetails(
//       android: androidPlatformChannelSpecifics,
//       iOS: iOSPlatformChannelSpecifics,
//     );
//
//     await _localNotifications.show(
//       DateTime.now().millisecondsSinceEpoch.remainder(100000),
//       title,
//       body,
//       platformChannelSpecifics,
//       payload: payload ?? json.encode(data ?? {}),
//     );
//   }
//
//   /// Show notification for portfolio updates
//   Future<void> showPortfolioNotification({
//     required String assetName,
//     required double changePercent,
//     required bool isPositive,
//   }) async {
//     String title = 'Portfolio Update';
//     String body =
//         '$assetName ${isPositive ? '+' : ''}${changePercent.toStringAsFixed(2)}%';
//
//     await showCustomNotification(
//       title: title,
//       body: body,
//       data: {
//         'type': 'portfolio_update',
//         'asset_name': assetName,
//         'change_percent': changePercent,
//         'is_positive': isPositive,
//       },
//     );
//   }
//
//   /// Show notification for watchlist alerts
//   Future<void> showWatchlistNotification({
//     required String assetName,
//     required double currentPrice,
//     required double targetPrice,
//     required String alertType,
//   }) async {
//     String title = 'Watchlist Alert';
//     String body = '$assetName is now at \$${currentPrice.toStringAsFixed(2)}';
//
//     await showCustomNotification(
//       title: title,
//       body: body,
//       data: {
//         'type': 'watchlist_alert',
//         'asset_name': assetName,
//         'current_price': currentPrice,
//         'target_price': targetPrice,
//         'alert_type': alertType,
//       },
//     );
//   }
//
//   /// Show notification for news updates
//   Future<void> showNewsNotification({
//     required String title,
//     required String summary,
//   }) async {
//     await showCustomNotification(
//       title: 'Market News',
//       body: title,
//       data: {
//         'type': 'news_update',
//         'title': title,
//         'summary': summary,
//       },
//     );
//   }
//
//   /// Handle notification tap
//   void _onNotificationTapped(NotificationResponse response) {
//     debugPrint('Notification tapped: ${response.payload}');
//
//     if (response.payload != null) {
//       try {
//         Map<String, dynamic> data = json.decode(response.payload!);
//         _handleNotificationData(data);
//       } catch (e) {
//         debugPrint('Error parsing notification payload: $e');
//       }
//     }
//   }
//
//   /// Handle notification data
//   void _handleNotificationData(Map<String, dynamic> data) {
//     String? type = data['type'];
//
//     switch (type) {
//       case 'portfolio_update':
//         // Navigate to portfolio screen
//         debugPrint('Portfolio update notification tapped');
//         break;
//       case 'watchlist_alert':
//         // Navigate to watchlist screen
//         debugPrint('Watchlist alert notification tapped');
//         break;
//       case 'news_update':
//         // Navigate to news screen
//         debugPrint('News update notification tapped');
//         break;
//       default:
//         debugPrint('Unknown notification type: $type');
//     }
//   }
//
//   /// Subscribe to topics
//   Future<void> subscribeToTopic(String topic) async {
//     try {
//       await _firebaseMessaging.subscribeToTopic(topic);
//       debugPrint('Subscribed to topic: $topic');
//     } catch (e) {
//       debugPrint('Error subscribing to topic: $e');
//     }
//   }
//
//   /// Unsubscribe from topics
//   Future<void> unsubscribeFromTopic(String topic) async {
//     try {
//       await _firebaseMessaging.unsubscribeFromTopic(topic);
//       debugPrint('Unsubscribed from topic: $topic');
//     } catch (e) {
//       debugPrint('Error unsubscribing from topic: $e');
//     }
//   }
//
//   /// Get all scheduled notifications
//   Future<List<PendingNotificationRequest>> getScheduledNotifications() async {
//     return await _localNotifications.pendingNotificationRequests();
//   }
//
//   /// Cancel all notifications
//   Future<void> cancelAllNotifications() async {
//     await _localNotifications.cancelAll();
//   }
//
//   /// Cancel specific notification
//   Future<void> cancelNotification(int id) async {
//     await _localNotifications.cancel(id);
//   }
//
//   /// Schedule notification
//   Future<void> scheduleNotification({
//     required int id,
//     required String title,
//     required String body,
//     required DateTime scheduledDate,
//     String? payload,
//   }) async {
//     const AndroidNotificationDetails androidPlatformChannelSpecifics =
//         AndroidNotificationDetails(
//       'microinvestment_channel',
//       'MicroInvestment Notifications',
//       channelDescription: 'Notifications for MicroInvestment app',
//       importance: Importance.max,
//       priority: Priority.high,
//     );
//
//     const DarwinNotificationDetails iOSPlatformChannelSpecifics =
//         DarwinNotificationDetails();
//
//     const NotificationDetails platformChannelSpecifics = NotificationDetails(
//       android: androidPlatformChannelSpecifics,
//       iOS: iOSPlatformChannelSpecifics,
//     );
//
//     await _localNotifications.zonedSchedule(
//       id,
//       title,
//       body,
//       tz.TZDateTime.from(scheduledDate, tz.local),
//       platformChannelSpecifics,
//       androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
//       uiLocalNotificationDateInterpretation:
//           UILocalNotificationDateInterpretation.absoluteTime,
//       payload: payload,
//     );
//   }
//
//   /// Dispose resources
//   void dispose() {
//     // Clean up any resources if needed
//     _isInitialized = false;
//   }
//
//   /// Test notification method for demonstration
//   Future<void> testNotification() async {
//     await showCustomNotification(
//       title: 'Test Notification',
//       body: 'This is a test notification from MicroInvestment app!',
//       data: {
//         'type': 'test',
//         'timestamp': DateTime.now().toIso8601String(),
//       },
//     );
//   }
// }
//
// // Background message handler
// @pragma('vm:entry-point')
// Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
//   debugPrint('Handling a background message: ${message.messageId}');
//   debugPrint('Message data: ${message.data}');
//
//   // You can perform background tasks here
//   // For example, update local database, sync data, etc.
// }
