import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microinvestment/src/Settings/CurrencyConvertor/currancy_convertor_screen.dart';
import 'package:microinvestment/src/Settings/Wallet/wallet_screen.dart';
import 'package:provider/provider.dart';
import '../../authProvider/auth_provider.dart' as custom_auth;
import '../Auth/Login/login_screen.dart';
import 'settings_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<custom_auth.AuthProvider>();
      final settingsProvider = context.read<SettingsProvider>();
      if (authProvider.user != null) {
        settingsProvider.initialize(authProvider.user!.uid);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        title: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 12.w),
            child: Text(
              'Settings',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 20.sp,
              ),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(20.r),
        child: Consumer<custom_auth.AuthProvider>(
          builder: (context, authProvider, child) => Column(
            children: [
              if (authProvider.user != null) ...[
                _buildProfileSection(context),
                SizedBox(height: 16.h),
                _buildAccountSection(context, authProvider),
                SizedBox(height: 24.h),
              ],
              _buildWalletSection(context),
              SizedBox(height: 24.h),
              _buildSecuritySection(context, authProvider),
              SizedBox(height: 24.h),
              _buildAppInfoSection(context),
              SizedBox(height: 32.h),
              if (authProvider.error != null)
                _buildErrorContainer(context, authProvider),
              _buildLogoutButton(context, authProvider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileSection(BuildContext context) {
    return Consumer2<SettingsProvider, custom_auth.AuthProvider>(
      builder: (context, settingsProvider, authProvider, child) {
        return _buildSection(context, 'Profile', [
          Padding(
            padding: EdgeInsets.symmetric(vertical: 16.h),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 40.r,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundImage: settingsProvider.profileImageBytes != null
                            ? MemoryImage(settingsProvider.profileImageBytes!)
                            : null,
                        child: (settingsProvider.profileImageBytes == null)
                            ? Text(
                          settingsProvider.displayName.isNotEmpty
                              ? settingsProvider.displayName[0].toUpperCase()
                              : 'U',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 28.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                            : null,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Material(
                          color: Theme.of(context).colorScheme.primary,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => settingsProvider.showImageSourceSheet(context),
                            child: Padding(
                              padding: EdgeInsets.all(6.r),
                              child: Icon(Icons.edit, color: Colors.white, size: 18.sp),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  if (settingsProvider.isUploading)
                    SizedBox(
                      height: 16.h,
                      width: 16.w,
                      child: CircularProgressIndicator(strokeWidth: 2.w),
                    ),
                ],
              ),
            ),
          ),
        ]);
      },
    );
  }

  Widget _buildAccountSection(BuildContext context, custom_auth.AuthProvider authProvider) {
    return _buildSection(context, 'Account', [
      _buildTile(
        context,
        Icons.person_rounded,
        'Email',
        authProvider.user?.email ?? 'No email',
      ),
      _buildTile(
        context,
        Icons.verified_user_rounded,
        'Account Status',
        authProvider.user?.emailVerified == true ? 'Verified' : 'Not verified',
        trailing: authProvider.user?.emailVerified != true
            ? _buildButton(
          context,
          'Verify',
              () => _sendEmailVerification(context, authProvider),
        )
            : Icon(Icons.check_circle_rounded, color: Colors.green, size: 24.sp),
      ),
    ]);
  }

  Widget _buildWalletSection(BuildContext context) {
    return _buildSection(context, 'Finance', [
      _buildTile(
        context,
        Icons.account_balance_wallet_rounded,
        'Wallet',
        'Manage your wallet and transactions',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const WalletScreen()),
        ),
      ),
      _buildTile(
        context,
        Icons.account_balance_wallet_rounded,
        'Currency',
        'Manage your Currancy and Convert if needed',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CurrencyConvertorScreen()),
        ),
      ),
    ]);
  }

  Widget _buildSecuritySection(BuildContext context, custom_auth.AuthProvider authProvider) {
    return Consumer<SettingsProvider>(
      builder: (context, settingsProvider, child) {
        return _buildSection(context, 'Security', [
          FutureBuilder<bool>(
            future: authProvider.checkBiometricSupport(),
            builder: (context, biometricSnapshot) {
              final isSupported = biometricSnapshot.data ?? false;
              return _buildTile(
                context,
                Icons.fingerprint_rounded,
                'Biometric Authentication',
                isSupported
                    ? (settingsProvider.biometricEnabled ? 'Enabled' : 'Disabled')
                    : 'Not supported',
                trailing: isSupported
                    ? Switch.adaptive(
                  value: settingsProvider.biometricEnabled,
                  onChanged: authProvider.isLoading
                      ? null
                      : (value) => settingsProvider.toggleBiometric(
                    context,
                    authProvider,
                    value,
                  ),
                )
                    : null,
              );
            },
          ),
          _buildTile(
            context,
            Icons.lock_reset_rounded,
            'Change Password',
            'Update your account password',
            onTap: () => settingsProvider.showChangePasswordDialog(context, authProvider),
          ),
        ]);
      },
    );
  }

  Widget _buildAppInfoSection(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, settingsProvider, child) {
        return _buildSection(context, 'App Information', [
          _buildTile(context, Icons.info_outline_rounded, 'Version', '1.0.0'),
          _buildTile(
            context,
            Icons.description_rounded,
            'Privacy Policy',
            'View our privacy policy',
            onTap: () => settingsProvider.showInfoDialog(
              context,
              'Privacy Policy',
              'This is a demo investment tracking app.',
            ),
          ),
          _buildTile(
            context,
            Icons.gavel_rounded,
            'Terms of Service',
            'View terms and conditions',
            onTap: () => settingsProvider.showInfoDialog(
              context,
              'Terms of Service',
              'This is a demo application for educational purposes only.',
            ),
          ),
        ]);
      },
    );
  }

  Widget _buildSection(BuildContext context, String title, List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: EdgeInsets.only(bottom: 12.h),
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
          ),
        ),
        child: Column(children: children),
      ),
    ],
  );

  Widget _buildTile(
      BuildContext context,
      IconData icon,
      String title,
      String subtitle, {
        Widget? trailing,
        VoidCallback? onTap,
        Color? titleColor,
      }) =>
      ListTile(
        leading: Container(
          padding: EdgeInsets.all(8.r),
          decoration: BoxDecoration(
            color: (titleColor ?? Theme.of(context).colorScheme.primary).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Icon(
            icon,
            color: titleColor ?? Theme.of(context).colorScheme.primary,
            size: 20.sp,
          ),
        ),
        title: Text(
          title,
          style: TextStyle(color: titleColor, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle),
        trailing: trailing ??
            (onTap != null ? Icon(Icons.arrow_forward_ios_rounded, size: 16.sp) : null),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      );

  Widget _buildButton(BuildContext context, String text, VoidCallback onPressed) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      foregroundColor: Theme.of(context).colorScheme.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
    ),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
  );

  Widget _buildErrorContainer(BuildContext context, custom_auth.AuthProvider authProvider) =>
      Column(
        children: [
          Container(
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  color: Theme.of(context).colorScheme.error,
                  size: 24.sp,
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Text(
                    authProvider.error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
                IconButton(
                  onPressed: authProvider.clearError,
                  icon: Icon(Icons.close_rounded, size: 24.sp),
                ),
              ],
            ),
          ),
          SizedBox(height: 24.h),
        ],
      );

  Widget _buildLogoutButton(BuildContext context, custom_auth.AuthProvider authProvider) =>
      Consumer<SettingsProvider>(
        builder: (context, settingsProvider, child) {
          return SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: authProvider.isLoading
                  ? null
                  : () => settingsProvider.logout(context, authProvider),
              icon: authProvider.isLoading
                  ? SizedBox(
                width: 20.w,
                height: 20.h,
                child: CircularProgressIndicator(strokeWidth: 2.w),
              )
                  : Icon(Icons.logout_rounded, size: 20.sp),
              label: Text(authProvider.isLoading ? 'Signing out...' : 'Sign Out'),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
                padding: EdgeInsets.symmetric(vertical: 16.h),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
              ),
            ),
          );
        },
      );

  Future<void> _sendEmailVerification(
      BuildContext context, custom_auth.AuthProvider authProvider) async {
    try {
      await authProvider.user?.sendEmailVerification();
      if (context.mounted) {
        _showSnackBar(context, 'Verification email sent. Please check your inbox.', Colors.green);
      }
    } catch (e) {
      if (context.mounted) {
        _showSnackBar(context, 'Error sending verification email: ${e.toString()}', Colors.red);
      }
    }
  }

  void _showSnackBar(BuildContext context, String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }
}
