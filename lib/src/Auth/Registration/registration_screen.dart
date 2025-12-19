import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'registration_provider.dart';
import '../Login/login_screen.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: const Duration(milliseconds: 800), vsync: this);
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showSnackBar(String message, bool isError) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(isError ? Icons.error_outline : Icons.check_circle_outline, color: Colors.white),
            SizedBox(width: 8.w),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
      ),
    );
  }

  Future<void> _handleRegistration(RegistrationProvider provider) async {
    if (!_formKey.currentState!.validate()) return;

    final result = await provider.register();

    if (mounted) {
      _showSnackBar(result['message'], !result['success']);
      if (result['success']) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, _) => const LoginScreen(),
            transitionsBuilder: (context, animation, _, child) => FadeTransition(opacity: animation, child: child),
          ),
        );
      }
    }
  }

  Widget _buildTextField({
    required RegistrationProvider provider,
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String? Function(String?) validator,
    required String? realTimeError,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    final hasError = realTimeError != null;
    return TextFormField(
      controller: controller,
      validator: validator,
      obscureText: obscureText,
      keyboardType: keyboardType,
      enabled: !provider.isLoading,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: hasError ? Colors.red : Theme.of(context).colorScheme.primary),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: hasError ? Colors.red : Theme.of(context).colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: hasError ? Colors.red : Theme.of(context).colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: hasError ? Colors.red : Theme.of(context).colorScheme.primary, width: 2),
        ),
        errorText: realTimeError,
        errorStyle: const TextStyle(color: Colors.red),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Consumer<RegistrationProvider>(
      builder: (context, provider, child) {
        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Theme.of(context).colorScheme.primary,
                  Theme.of(context).colorScheme.primary.withOpacity(0.8),
                ],
              ),
            ),
            child: SafeArea(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  children: [
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.35,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 120.w,
                            height: 120.w,
                            decoration: BoxDecoration(
                              color: isDarkMode ? Colors.grey[900] : Colors.white,
                              borderRadius: BorderRadius.circular(24.r),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 10.r,
                                  offset: Offset(0, 4.h),
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'icon/investment.png',
                              width: 80.w,
                              height: 80.w,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) => Icon(
                                Icons.trending_up,
                                size: 60.sp,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                          SizedBox(height: 20.h),
                          Text(
                            'CREATE ACCOUNT',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.5,
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            'Start your investment journey',
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: Colors.white.withOpacity(0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(32.r),
                            topRight: Radius.circular(32.r),
                          ),
                        ),
                        child: SingleChildScrollView(
                          padding: EdgeInsets.all(24.r),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              children: [
                                SizedBox(height: 16.h),
                                _buildTextField(
                                  provider: provider,
                                  controller: provider.usernameController,
                                  label: 'Username',
                                  icon: Icons.person_outline,
                                  validator: provider.validateUsername,
                                  realTimeError: provider.usernameError,
                                ),
                                SizedBox(height: 20.h),
                                _buildTextField(
                                  provider: provider,
                                  controller: provider.emailController,
                                  label: 'Email Address',
                                  icon: Icons.email_outlined,
                                  validator: provider.validateEmail,
                                  realTimeError: provider.emailError,
                                  keyboardType: TextInputType.emailAddress,
                                ),
                                SizedBox(height: 20.h),
                                _buildTextField(
                                  provider: provider,
                                  controller: provider.passwordController,
                                  label: 'Password',
                                  icon: Icons.lock_outline,
                                  validator: provider.validatePassword,
                                  realTimeError: provider.passwordError,
                                  obscureText: provider.obscurePassword,
                                  suffixIcon: IconButton(
                                    icon: Icon(provider.obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                    onPressed: provider.togglePasswordVisibility,
                                  ),
                                ),
                                SizedBox(height: 20.h),
                                _buildTextField(
                                  provider: provider,
                                  controller: provider.confirmPasswordController,
                                  label: 'Confirm Password',
                                  icon: Icons.lock_clock_outlined,
                                  validator: provider.validateConfirmPassword,
                                  realTimeError: provider.confirmPasswordError,
                                  obscureText: provider.obscureConfirmPassword,
                                  suffixIcon: IconButton(
                                    icon: Icon(provider.obscureConfirmPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                    onPressed: provider.toggleConfirmPasswordVisibility,
                                  ),
                                ),
                                SizedBox(height: 32.h),
                                SizedBox(
                                  width: double.infinity,
                                  height: 52.h,
                                  child: ElevatedButton(
                                    onPressed: provider.isLoading ? null : () => _handleRegistration(provider),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Theme.of(context).colorScheme.primary,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                                    ),
                                    child: provider.isLoading
                                        ? SizedBox(
                                      width: 20.w,
                                      height: 20.h,
                                      child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                    )
                                        : Text(
                                      'CREATE ACCOUNT',
                                      style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600, letterSpacing: 1),
                                    ),
                                  ),
                                ),
                                SizedBox(height: 24.h),
                                TextButton(
                                  onPressed: provider.isLoading
                                      ? null
                                      : () {
                                    Navigator.pushReplacement(
                                      context,
                                      PageRouteBuilder(
                                        pageBuilder: (context, animation, _) => const LoginScreen(),
                                        transitionsBuilder: (context, animation, _, child) => FadeTransition(opacity: animation, child: child),
                                      ),
                                    );
                                  },
                                  child: RichText(
                                    text: TextSpan(
                                      style: Theme.of(context).textTheme.bodyMedium,
                                      children: [
                                        const TextSpan(text: "Already have an account? "),
                                        TextSpan(
                                          text: "SIGN IN",
                                          style: TextStyle(
                                            color: Theme.of(context).colorScheme.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
