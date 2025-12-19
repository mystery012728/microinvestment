import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:io';
import 'dart:typed_data';
import '../../authProvider/auth_provider.dart' as custom_auth;
import 'package:provider/provider.dart';
import '../BottomBar/main_provider.dart';
import '../Auth/Login/login_screen.dart';

class SettingsProvider extends ChangeNotifier {
  final ImagePicker _picker = ImagePicker();

  // State variables
  String _userId = '';
  File? _selectedImage;
  Uint8List? _profileImageBytes;
  bool _isUploading = false;
  bool _biometricEnabled = false;
  String _displayName = 'User';
  bool _isInitialized = false;

  // Getters
  String get userId => _userId;
  File? get selectedImage => _selectedImage;
  Uint8List? get profileImageBytes => _profileImageBytes;
  bool get isUploading => _isUploading;
  bool get biometricEnabled => _biometricEnabled;
  String get displayName => _displayName;
  bool get isInitialized => _isInitialized;

  /// Initialize the provider with user data
  Future<void> initialize(String uid) async {
    if (_isInitialized && _userId == uid) return;

    _userId = uid;
    _isInitialized = true;

    // Listen to user profile changes
    FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen(_onUserDataChanged);

    notifyListeners();
  }

  /// Handle user data changes from Firestore
  void _onUserDataChanged(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (snapshot.exists) {
      final data = snapshot.data() as Map<String, dynamic>;

      // Update profile image
      final dynamic bytesField = data['user_profile_image_bytes'];
      if (bytesField is Uint8List) {
        _profileImageBytes = bytesField;
      } else if (bytesField is Blob) {
        _profileImageBytes = bytesField.bytes;
      } else if (bytesField is List) {
        try {
          _profileImageBytes = Uint8List.fromList(bytesField.cast<int>());
        } catch (e) {
          _profileImageBytes = null;
        }
      }

      // Update biometric status
      _biometricEnabled = data['biometricEnabled'] ?? false;

      // Update display name
      _displayName = data['displayName'] ?? data['email'] ?? 'User';

      notifyListeners();
    }
  }

  /// Show image source selection sheet
  Future<void> showImageSourceSheet(BuildContext context) async {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: Icon(Icons.photo_camera, size: 24.sp),
              title: const Text('Camera'),
              onTap: () async {
                Navigator.pop(context);
                await pickImage(context, ImageSource.camera);
              },
            ),
            ListTile(
              leading: Icon(Icons.photo_library, size: 24.sp),
              title: const Text('Gallery'),
              onTap: () async {
                Navigator.pop(context);
                await pickImage(context, ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Pick image from camera or gallery
  Future<void> pickImage(BuildContext context, ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1024,
      );

      if (picked == null) return;

      final file = File(picked.path);
      _selectedImage = file;
      notifyListeners();

      await _showPreviewDialog(context, file);
    } catch (e) {
      if (context.mounted) {
        _showSnackBar(context, 'Failed to pick image: $e', Colors.red);
      }
    }
  }

  /// Show image preview dialog
  Future<void> _showPreviewDialog(BuildContext context, File file) async {
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: const Text('Preview'),
        content: SizedBox(
          width: 300.w,
          child: Image.file(file, fit: BoxFit.contain),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _isUploading
                ? null
                : () async {
              Navigator.pop(context);
              await uploadAndSaveImage(context, file);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  /// Upload and save profile image
  Future<void> uploadAndSaveImage(BuildContext context, File file) async {
    try {
      _isUploading = true;
      notifyListeners();

      final originalBytes = await file.readAsBytes();
      final List<int> compressedList = await FlutterImageCompress.compressWithList(
        originalBytes,
        quality: 75,
        minWidth: 256,
        minHeight: 256,
        format: CompressFormat.jpeg,
      );

      final Uint8List compressed = Uint8List.fromList(compressedList);

      await FirebaseFirestore.instance.collection('users').doc(_userId).set({
        'user_profile_image_bytes': compressed,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      _profileImageBytes = compressed;

      if (context.mounted) {
        _showSnackBar(context, 'Profile image updated', Colors.green);
      }
    } catch (e) {
      if (context.mounted) {
        _showSnackBar(context, 'Upload failed: $e', Colors.red);
      }
    } finally {
      _isUploading = false;
      notifyListeners();
    }
  }

  /// Toggle biometric authentication
  Future<void> toggleBiometric(
      BuildContext context,
      custom_auth.AuthProvider authProvider,
      bool value,
      ) async {
    try {
      if (value) {
        final success = await authProvider.authenticateWithBiometrics();
        if (success) {
          await _saveBiometricStatus(true);
          await authProvider.enableBiometric();
          if (context.mounted) {
            _showSnackBar(context, 'Biometric authentication enabled', Colors.green);
          }
        }
      } else {
        await _saveBiometricStatus(false);
        await authProvider.disableBiometric();
        if (context.mounted) {
          _showSnackBar(context, 'Biometric authentication disabled', Colors.orange);
        }
      }
    } catch (e) {
      if (context.mounted) {
        _showSnackBar(context, 'Error: ${e.toString()}', Colors.red);
      }
    }
  }

  /// Save biometric status to Firestore
  Future<void> _saveBiometricStatus(bool enabled) async {
    if (_userId.isNotEmpty) {
      await FirebaseFirestore.instance.collection('users').doc(_userId).set({
        'biometricEnabled': enabled,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      _biometricEnabled = enabled;
      notifyListeners();
    }
  }

  /// Show change password dialog
  void showChangePasswordDialog(BuildContext context, custom_auth.AuthProvider authProvider) {
    final emailController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: const Text('Reset Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enter your email to receive a password reset link:'),
            SizedBox(height: 16.h),
            TextField(
              controller: emailController,
              decoration: InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (emailController.text.trim().isNotEmpty) {
                Navigator.pop(context);
                final success = await authProvider.resetPassword(emailController.text.trim());
                if (context.mounted) {
                  _showSnackBar(
                    context,
                    success ? 'Password reset email sent!' : 'Failed to send reset email',
                    success ? Colors.green : Colors.red,
                  );
                }
              }
            },
            child: const Text('Send Reset Link'),
          ),
        ],
      ),
    );
  }

  /// Show information dialog
  void showInfoDialog(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: Text(title),
        content: SingleChildScrollView(child: Text(content)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// Logout user
  Future<void> logout(BuildContext context, custom_auth.AuthProvider authProvider) async {
    final confirmLogout = await _showLogoutDialog(context);

    if (confirmLogout == true) {
      try {
        await authProvider.signOut();

        // Reset bottom navigation state so next login starts from default tab
        if (context.mounted) {
          final mainProvider = context.read<MainProvider>();
          mainProvider.reset();
        }

        if (context.mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            PageRouteBuilder(
              pageBuilder: (context, animation, _) => const LoginScreen(),
              transitionsBuilder: (context, animation, _, child) =>
                  FadeTransition(opacity: animation, child: child),
            ),
                (route) => false,
          );
        }
      } catch (e) {
        if (context.mounted) {
          _showSnackBar(context, 'Error during logout: ${e.toString()}', Colors.red);
        }
      }
    }
  }

  /// Show logout confirmation dialog
  Future<bool?> _showLogoutDialog(BuildContext context) => showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
      title: const Text('Confirm Logout'),
      content: const Text('Are you sure you want to log out?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('Logout'),
        ),
      ],
    ),
  );

  /// Show snackbar message
  void _showSnackBar(BuildContext context, String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  /// Reset provider state
  void reset() {
    _userId = '';
    _selectedImage = null;
    _profileImageBytes = null;
    _isUploading = false;
    _biometricEnabled = false;
    _displayName = 'User';
    _isInitialized = false;
    notifyListeners();
  }

  @override
  void dispose() {
    super.dispose();
  }
}
