import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ForgotPasswordProvider extends ChangeNotifier {
  final emailController = TextEditingController();

  bool _isLoading = false;

  bool get isLoading => _isLoading;

  String? validateEmail(String? value) {
    if (value?.isEmpty ?? true) return 'Email is required';
    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value!)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  Future<Map<String, dynamic>> resetPassword() async {
    _isLoading = true;
    notifyListeners();

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: emailController.text.trim(),
      );

      _isLoading = false;
      notifyListeners();

      return {
        'success': true,
        'message': 'Password reset email sent! Check your inbox.'
      };
    } catch (e) {
      _isLoading = false;
      notifyListeners();

      String errorMessage = 'Failed to send reset email. Please try again.';
      if (e.toString().contains('user-not-found')) {
        errorMessage = 'No account found with this email address';
      }

      return {'success': false, 'message': errorMessage};
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }
}
