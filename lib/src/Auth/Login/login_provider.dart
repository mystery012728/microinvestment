import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class LoginProvider extends ChangeNotifier {
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;

  bool get obscurePassword => _obscurePassword;
  bool get isLoading => _isLoading;

  void togglePasswordVisibility() {
    _obscurePassword = !_obscurePassword;
    notifyListeners();
  }

  String? validateUsername(String? value) {
    if (value?.isEmpty ?? true) return 'Username is required';
    if (!RegExp(r'^[a-z0-9@]+$').hasMatch(value!)) {
      return 'Username can only contain lowercase letters, numbers, and @';
    }
    return null;
  }

  String? validatePassword(String? value) {
    if (value?.isEmpty ?? true) return 'Password is required';
    if (value!.length < 8) return 'Password must be at least 8 characters';
    if (!RegExp(r'[A-Z]').hasMatch(value)) return 'Must contain uppercase letter';
    if (!RegExp(r'[a-z]').hasMatch(value)) return 'Must contain lowercase letter';
    if (!RegExp(r'[0-9]').hasMatch(value)) return 'Must contain number';
    if (!RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(value)) return 'Must contain special character';
    return null;
  }

  Future<Map<String, dynamic>> login() async {
    _isLoading = true;
    notifyListeners();

    try {
      // Fetch user by username
      final userQuery = await FirebaseFirestore.instance
          .collection('users')
          .where('username', isEqualTo: usernameController.text.trim())
          .get();

      if (userQuery.docs.isEmpty) {
        throw Exception('Username not found');
      }

      final email = userQuery.docs.first.data()['email'] as String;

      // Sign in with email and password
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: passwordController.text,
      );

      // Update FCM token after successful login
      try {
        final String? token = await FirebaseMessaging.instance.getToken();
        final String uid = FirebaseAuth.instance.currentUser!.uid;

        if (token != null) {
          await FirebaseFirestore.instance.collection('users').doc(uid).update({
            'user_fcm_token': token,
            'fcm_updated_at': FieldValue.serverTimestamp(),
          });
          debugPrint('Updated user FCM token after login: $token');
        } else {
          debugPrint('FCM token not available after login');
        }
      } catch (e) {
        debugPrint('Error updating FCM token after login: $e');
      }

      _isLoading = false;
      notifyListeners();

      return {'success': true, 'message': 'Login successful!'};
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return {'success': false, 'message': e.toString().replaceAll('Exception: ', '')};
    }
  }

  @override
  void dispose() {
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }
}
