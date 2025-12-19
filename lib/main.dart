import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'authProvider/auth_provider.dart';
import 'src/socialActivity/chat/VideoCall/video_call.dart';
import 'utils/theme.dart';
import 'core/all_routes.dart';
import 'core/all_providers.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final FlutterLocalNotificationsPlugin _fln = FlutterLocalNotificationsPlugin();
const AndroidNotificationChannel _androidChannel = AndroidNotificationChannel(
  'microinvestment_channel',
  'MicroInvestment Notifications',
  description: 'General notifications for chat and calls',
  importance: Importance.high,
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: "AIzaSyBRkFfZoxl9GfRF6oJ6oiEL89Tf3w5qfMM",
        appId: "1:241983748173:android:c348b39a142c78d4e1c404",
        messagingSenderId: "241983748173",
        projectId: "microinvestment-7bbb4",
      ),
    );
    debugPrint('Firebase initialized successfully');
  } catch (e) {
    debugPrint('Firebase initialization error: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  static bool _messagingInitialized = false;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: allProviderList(),
      child: Consumer<AuthProvider>(
        builder: (context, authProvider, child) {
          return ScreenUtilInit(
            designSize: const Size(360, 690), // Base design size (standard mobile)
            minTextAdapt: true,
            splitScreenMode: true,
            useInheritedMediaQuery: true,
            rebuildFactor: (old, data) => true,
            builder: (context, child) {
              // Ensure notification handlers are registered once without blocking UI
              if (!_messagingInitialized) {
                _messagingInitialized = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _initializeApp(authProvider, context);
                });
              }
              return MaterialApp(
                title: 'Investment Tracker',
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: ThemeMode.system,
                debugShowCheckedModeBanner: false,
                navigatorKey: navigatorKey,
                initialRoute: Routes.splash,
                onGenerateRoute: Routes.generateRoutes,
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _initializeApp(
      AuthProvider authProvider, BuildContext context) async {
    await Future.delayed(Duration.zero);

    // final notificationProvider =
    // Provider.of<NotificationProvider>(context, listen: false);
    // await notificationProvider.initialize();

    // Handle notification taps (background/terminated) for incoming calls
    // 1) App opened from terminated via notification
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _handleMessage(initialMessage);
    }

    // 2) App in background -> user taps notification
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);

    // 3) Foreground messages -> show local notification
    await _initLocalNotifications();
    // Request runtime notification permission (Android 13+ and iOS)
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );
      await _fln.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Notification permission request error: $e');
    }
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final notif = message.notification;
      final data = message.data;
      final title = notif?.title ?? data['senderUsername'] ?? data['fromUsername'] ?? data['responderUsername'] ?? 'Notification';
      final body = notif?.body ?? '';

      // Only show a local notification in foreground. System handles background/terminated.
      await _fln.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannel.id,
            _androidChannel.name,
            channelDescription: _androidChannel.description,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: data['type'] ?? 'generic',
      );
    });
  }

  void _handleMessage(RemoteMessage message) {
    final data = message.data;
    if (data['type'] == 'incoming_call') {
      final channelName = data['channelName'] ?? '';
      final callerId = data['callerId'] ?? '';
      final callerName = data['callerName'] ?? 'Caller';
      final receiverId = data['receiverId'] ?? '';
      final receiverName = data['receiverName'] ?? 'You';

      if (channelName.isEmpty) return;
      final ctx = navigatorKey.currentState?.overlay?.context;
      if (ctx == null) return;

      Navigator.of(ctx).push(
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            callerId: callerId,
            callerName: callerName,
            receiverId: receiverId,
            receiverName: receiverName,
            channelName: channelName,
          ),
        ),
      );
    }
  }

  Future<void> _initLocalNotifications() async {
    // Use default app icon. '@mipmap/ic_launcher' always exists unless you've renamed it.
    const initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initializationSettingsIOS = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    try {
      await _fln.initialize(initSettings,
          onDidReceiveNotificationResponse: (NotificationResponse response) async {
            // Handle taps on local notifications if needed (navigate to chat, etc.)
            // We rely on FCM onMessageOpenedApp for system notifications; local taps can be extended later.
          });
    } catch (e, st) {
      debugPrint('LocalNotifications initialize error: $e\n$st');
    }

    // Android channel setup
    try {
      await _fln.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_androidChannel);
    } catch (e) {
      debugPrint('Create notification channel error: $e');
    }
  }
}
