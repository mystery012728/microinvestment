import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

class BiometricProvider extends ChangeNotifier {
  final LocalAuthentication _localAuth = LocalAuthentication();

  bool _isAuthenticating = false;
  String? _error;

  bool get isAuthenticating => _isAuthenticating;
  String? get error => _error;

  Future<bool> authenticateWithBiometrics() async {
    if (_isAuthenticating) return false;

    _isAuthenticating = true;
    _error = null;
    notifyListeners();

    try {
      // Check if device supports biometrics
      final bool canCheckBiometrics = await _localAuth.canCheckBiometrics;
      final bool isDeviceSupported = await _localAuth.isDeviceSupported();

      if (!canCheckBiometrics || !isDeviceSupported) {
        _error = 'Biometric authentication not available on this device';
        _isAuthenticating = false;
        notifyListeners();
        return false;
      }

      // Authenticate
      final bool didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Please authenticate to access your account',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );

      _isAuthenticating = false;
      notifyListeners();

      if (!didAuthenticate) {
        _error = 'Authentication failed. Please try again.';
        notifyListeners();
      }

      return didAuthenticate;
    } catch (e) {
      _error = 'Authentication error: ${e.toString()}';
      _isAuthenticating = false;
      notifyListeners();
      debugPrint('Biometric authentication error: $e');
      return false;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void resetAuthenticating() {
    _isAuthenticating = false;
    notifyListeners();
  }
}
