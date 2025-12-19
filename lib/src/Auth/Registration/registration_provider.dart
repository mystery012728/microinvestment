import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class RegistrationProvider extends ChangeNotifier {
  final usernameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  String? _usernameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;

  bool get obscurePassword => _obscurePassword;
  bool get obscureConfirmPassword => _obscureConfirmPassword;
  bool get isLoading => _isLoading;
  String? get usernameError => _usernameError;
  String? get emailError => _emailError;
  String? get passwordError => _passwordError;
  String? get confirmPasswordError => _confirmPasswordError;

  RegistrationProvider() {
    usernameController.addListener(_validateUsernameRealTime);
    emailController.addListener(_validateEmailRealTime);
    passwordController.addListener(_validatePasswordRealTime);
    confirmPasswordController.addListener(_validateConfirmPasswordRealTime);
  }

  void togglePasswordVisibility() {
    _obscurePassword = !_obscurePassword;
    notifyListeners();
  }

  void toggleConfirmPasswordVisibility() {
    _obscureConfirmPassword = !_obscureConfirmPassword;
    notifyListeners();
  }

  void _validateUsernameRealTime() {
    String value = usernameController.text;
    String? error;
    if (value.isNotEmpty) {
      if (value.contains(' ')) {
        error = 'Username cannot contain spaces';
      } else if (!RegExp(r'^[a-z0-9@]+$').hasMatch(value)) {
        error = 'Only lowercase letters, numbers, and @ allowed';
      } else if (value.length < 3) {
        error = 'Username must be at least 3 characters';
      }
    }
    if (_usernameError != error) {
      _usernameError = error;
      notifyListeners();
    }
  }

  void _validateEmailRealTime() {
    String value = emailController.text;
    String? error;
    if (value.isNotEmpty && !RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$').hasMatch(value)) {
      error = 'Please enter a valid email address';
    }
    if (_emailError != error) {
      _emailError = error;
      notifyListeners();
    }
  }

  void _validatePasswordRealTime() {
    String value = passwordController.text;
    String? error;
    if (value.isNotEmpty) {
      if (value.length < 8) {
        error = 'Password must be at least 8 characters';
      } else if (!RegExp(r'[A-Z]').hasMatch(value)) {
        error = 'Must contain uppercase letter';
      } else if (!RegExp(r'[a-z]').hasMatch(value)) {
        error = 'Must contain lowercase letter';
      } else if (!RegExp(r'[0-9]').hasMatch(value)) {
        error = 'Must contain number';
      } else if (!RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(value)) {
        error = 'Must contain special character';
      }
    }
    if (_passwordError != error) {
      _passwordError = error;
      notifyListeners();
    }

    if (confirmPasswordController.text.isNotEmpty) {
      _validateConfirmPasswordRealTime();
    }
  }

  void _validateConfirmPasswordRealTime() {
    String value = confirmPasswordController.text;
    String? error;
    if (value.isNotEmpty && value != passwordController.text) {
      error = 'Passwords do not match';
    }
    if (_confirmPasswordError != error) {
      _confirmPasswordError = error;
      notifyListeners();
    }
  }

  String? validateUsername(String? value) {
    if (value?.isEmpty ?? true) return 'Username is required';
    return _usernameError;
  }

  String? validateEmail(String? value) {
    if (value?.isEmpty ?? true) return 'Email is required';
    return _emailError;
  }

  String? validatePassword(String? value) {
    if (value?.isEmpty ?? true) return 'Password is required';
    return _passwordError;
  }

  String? validateConfirmPassword(String? value) {
    if (value?.isEmpty ?? true) return 'Please confirm your password';
    return _confirmPasswordError;
  }

  Future<Map<String, dynamic>> register() async {
    _isLoading = true;
    notifyListeners();

    try {
      // Check if username already exists
      final usernameQuery = await FirebaseFirestore.instance
          .collection('users')
          .where('username', isEqualTo: usernameController.text.trim())
          .get();

      if (usernameQuery.docs.isNotEmpty) {
        throw Exception('Username already exists');
      }

      // Create user with Firebase Auth
      final credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text,
      );

      // Prepare user data
      final userData = {
        'username': usernameController.text.trim(),
        'email': emailController.text.trim(),
        'uid': credential.user!.uid,
        'createdAt': FieldValue.serverTimestamp(),
      };

      // Fetch and add current FCM token if available
      try {
        final String? token = await FirebaseMessaging.instance.getToken();
        if (token != null) {
          userData['user_fcm_token'] = token;
          userData['fcm_updated_at'] = FieldValue.serverTimestamp();
          debugPrint('Storing FCM token with user: $token');
        } else {
          debugPrint('FCM token not available during registration');
        }
      } catch (e) {
        debugPrint('Error fetching FCM token during registration: $e');
      }

      // Save user data to Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(credential.user!.uid)
          .set(userData);

      // Sign out the user so they need to login
      await FirebaseAuth.instance.signOut();

      _isLoading = false;
      notifyListeners();

      return {'success': true, 'message': 'Account created successfully! Please sign in.'};
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return {'success': false, 'message': e.toString().replaceAll('Exception: ', '')};
    }
  }

  @override
  void dispose() {
    usernameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }
}
