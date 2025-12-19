import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SplashProvider extends ChangeNotifier {
  String? _fcmToken;
  bool _isInitialized = false;

  String? get fcmToken => _fcmToken;
  bool get isInitialized => _isInitialized;

  Future<void> initialize() async {
    await _generateFCMToken();
    _isInitialized = true;
    notifyListeners();
  }

  /// Save token to SharedPreferences for later retrieval
  Future<void> _saveTokenLocally(String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('fcm_token', token);
    } catch (e) {
      debugPrint('Error saving FCM token locally: $e');
    }
  }

  /// Initialize FCM and generate token
  Future<void> _generateFCMToken() async {
    try {
      // Request notification permissions
      NotificationSettings settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        // Get FCM token
        String? token = await FirebaseMessaging.instance.getToken();
        _fcmToken = token;
        notifyListeners();

        // Store token globally for later use during registration
        FCMTokenStorage.token = token;

        // If token available, persist locally and update Firestore for logged-in user
        if (token != null) {
          await _saveTokenLocally(token);
          await _updateUserFcmToken(token);
        }

        // Listen for token refresh and update Firestore
        FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
          FCMTokenStorage.token = newToken;
          _fcmToken = newToken;
          notifyListeners();

          await _saveTokenLocally(newToken);
          await _updateUserFcmToken(newToken);
          debugPrint('FCM Token refreshed: $newToken');
        });

        debugPrint('FCM Token generated: $token');
      } else {
        debugPrint('Notification permission denied');
      }
    } catch (e) {
      debugPrint('Error generating FCM token: $e');
    }
  }

  /// Update the current user's FCM token in Firestore if logged in
  Future<void> _updateUserFcmToken(String token) async {
    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) return; // Not logged in yet

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'user_fcm_token': token,
        'fcm_updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error updating user FCM token: $e');
    }
  }
}

// FCM Token Storage Class
class FCMTokenStorage {
  static String? token;
}
