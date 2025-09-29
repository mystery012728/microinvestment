import 'package:flutter/material.dart';
import 'package:microinvestment/auth/login_screen.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:workmanager/workmanager.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'src/socialActivity/chat/video_call.dart';


import 'browser/in_app_browser_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/notification_provider.dart';
import 'screens/auth_screen.dart';
import 'screens/biometric_screen.dart';
import 'screens/main_screen.dart';
import 'screens/splash_screen.dart';
import 'src/Portfolio/portfolio_provider.dart';
import 'src/WatchList/watchlist_provider.dart';
import 'utils/theme.dart';


// Workmanager background task dispatcher
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    // TODO: Implement background work (e.g., check prices and trigger notifications)
    // Keep it lightweight; avoid heavy network/IO on the main isolate.
    debugPrint('Workmanager executed task: $task with input: $inputData');
    return Future.value(true);
  });
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Workmanager before scheduling tasks
  try {
    await Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: false,
    );
    debugPrint('Workmanager initialized');
  } catch (e) {
    debugPrint('Workmanager initialization error: $e');
  }

  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: "AIzaSyBRkFfZoxl9GfRF6oJ6oiEL89Tf3w5qfMM",
        appId: "1:241983748173:android:c348b39a142c78d4e1c404",
        messagingSenderId: "241983748173",
        projectId: "microinvestment-7bbb4",
      ),
    );
    print('Firebase initialized successfully');
  } catch (e) {
    print('Firebase initialization error: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => InAppBrowserProvider()),
        ChangeNotifierProxyProvider<AuthProvider, PortfolioProvider>(
          create: (_) => PortfolioProvider(),
          update: (_, authProvider, portfolioProvider) {
            portfolioProvider?.setUserUid(authProvider.userUid);
            return portfolioProvider!;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, WatchlistProvider>(
          create: (_) => WatchlistProvider(),
          update: (_, authProvider, watchlistProvider) {
            watchlistProvider?.setUserUid(authProvider.userUid);
            return watchlistProvider!;
          },
        ),
      ],
      child: Consumer<AuthProvider>(
        builder: (context, authProvider, child) {
          return MaterialApp(
            title: 'Investment Tracker',
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.system,
            debugShowCheckedModeBanner: false,
            navigatorKey: navigatorKey,
            home: FutureBuilder(
              future: _initializeApp(authProvider, context),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.done) {
                  Widget targetScreen;

                  if (authProvider.user == null) {
                    targetScreen = const LoginScreen();
                  } else if (authProvider.biometricEnabled &&
                      !authProvider.isAuthenticated) {
                    targetScreen = const BiometricScreen();
                  } else if (authProvider.isAuthenticated) {
                    targetScreen = const MainScreen();
                  } else {
                    targetScreen = const LoginScreen();
                  }

                  return SplashScreen(child: targetScreen);
                }
                return const Scaffold(
                  body: Center(
                    child: CircularProgressIndicator(),
                  ),
                );
              },
            ),
            routes: {
              '/main': (context) => const MainScreen(),
              '/auth': (context) => const AuthScreen(),
              '/register': (context) => const LoginScreen(),
              '/biometric': (context) => const BiometricScreen(),
            },
          );
        },
      ),
    );
  }

  Future<void> _initializeApp(
      AuthProvider authProvider, BuildContext context) async {
    await Future.delayed(Duration.zero);

    final notificationProvider =
    Provider.of<NotificationProvider>(context, listen: false);
    await notificationProvider.initialize();

    // Handle notification taps (background/terminated) for incoming calls
    // 1) App opened from terminated via notification
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _handleMessage(initialMessage);
    }

    // 2) App in background -> user taps notification
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);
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
}
