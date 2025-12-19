import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'dart:math' as math;
import 'splash_provider.dart';
import '../../authProvider/auth_provider.dart';
import '../Auth/Login/login_screen.dart';
import '../Biomatrics/biometric_screen.dart';
import '../BottomBar/main_screen.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _ThemeResponsiveTradingSplashState();
}

class _ThemeResponsiveTradingSplashState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _masterController;
  late AnimationController _candlestickController;
  late AnimationController _tickerController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _logoScaleAnimation;
  late Animation<double> _logoRotateAnimation;
  late Animation<double> _textSlideAnimation;
  late Animation<double> _candlestickAnimation;
  late Animation<double> _tickerAnimation;

  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final splashProvider = Provider.of<SplashProvider>(context, listen: false);
      splashProvider.initialize();
    });
  }

  void _initializeAnimations() {
    if (_isDisposed) return;

    _masterController = AnimationController(
      duration: const Duration(milliseconds: 2400),
      vsync: this,
    );
    _candlestickController = AnimationController(
      duration: const Duration(milliseconds: 3200),
      vsync: this,
    );
    _tickerController = AnimationController(
      duration: const Duration(milliseconds: 6400),
      vsync: this,
    );

    _setupAnimations();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startAnimationSequence();
    });
  }

  void _setupAnimations() {
    if (_isDisposed) return;

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _masterController,
        curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
      ),
    );

    _logoScaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _masterController,
        curve: const Interval(0.3, 0.8, curve: Curves.elasticOut),
      ),
    );

    _logoRotateAnimation = Tween<double>(begin: -0.5, end: 0.0).animate(
      CurvedAnimation(
        parent: _masterController,
        curve: const Interval(0.3, 0.8, curve: Curves.easeOutBack),
      ),
    );

    _textSlideAnimation = Tween<double>(begin: 50.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _masterController,
        curve: const Interval(0.3, 0.8, curve: Curves.easeOutCubic),
      ),
    );

    _candlestickAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _candlestickController,
        curve: Curves.easeInOutCubic,
      ),
    );

    _tickerAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _tickerController,
        curve: Curves.linear,
      ),
    );
  }

  void _startAnimationSequence() async {
    if (_isDisposed) return;

    try {
      await Future.delayed(const Duration(milliseconds: 50));
      if (!_isDisposed && mounted) {
        await _masterController.forward();
        if (!_isDisposed && mounted) {
          await Future.delayed(const Duration(milliseconds: 350));
          _candlestickController.forward();
          if (!_isDisposed && mounted) {
            await Future.delayed(const Duration(milliseconds: 600));
            _tickerController.repeat();
            if (!_isDisposed && mounted) {
              await Future.delayed(const Duration(milliseconds: 3500));
              _navigateToNextScreen();
            }
          }
        }
      }
    } catch (e) {
      if (mounted && !_isDisposed) {
        _navigateToNextScreen();
      }
    }
  }

  void _navigateToNextScreen() {
    if (!mounted || _isDisposed) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    Widget targetScreen;

    if (authProvider.user == null) {
      targetScreen = const LoginScreen();
    } else if (authProvider.biometricEnabled && !authProvider.isAuthenticated) {
      targetScreen = const BiometricScreen();
    } else if (authProvider.isAuthenticated) {
      targetScreen = const MainScreen();
    } else {
      targetScreen = const LoginScreen();
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => targetScreen,
        transitionDuration: const Duration(milliseconds: 800),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.0, 1.0),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutQuart,
            )),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _masterController.dispose();
    _candlestickController.dispose();
    _tickerController.dispose();
    super.dispose();
  }

  Color get _primaryAccent => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFFFD700)
      : const Color(0xFF1E40AF);

  Color get _secondaryAccent => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFFFA500)
      : const Color(0xFF3B82F6);

  Color get _tertiaryAccent => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFFF8C00)
      : const Color(0xFF60A5FA);

  Color get _textPrimary => Theme.of(context).brightness == Brightness.dark
      ? Colors.white
      : const Color(0xFF1F2937);

  Color get _textSecondary => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF8B9DC3)
      : const Color(0xFF6B7280);

  Color get _backgroundPrimary => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF0A0E1A)
      : const Color(0xFFF8FAFC);

  Widget _buildTickerTape() {
    final tickerItems = [
      'AAPL +2.45%',
      'GOOGL -1.23%',
      'TSLA +5.67%',
      'MSFT +0.89%',
      'AMZN -0.45%',
      'NVDA +3.21%',
      'META +1.78%',
      'BTC +4.32%',
    ];

    return ListView.builder(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tickerItems.length * 10,
      itemBuilder: (context, index) {
        final item = tickerItems[index % tickerItems.length];
        final isPositive = item.contains('+');

        return Transform.translate(
          offset: Offset(-MediaQuery.of(context).size.width * _tickerAnimation.value, 0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Text(
              item,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isPositive ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                fontFamily: 'monospace',
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer<SplashProvider>(
      builder: (context, provider, child) {
        return Scaffold(
          backgroundColor: _backgroundPrimary,
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? [
                  const Color(0xFF0A0E1A),
                  const Color(0xFF1A1F2E),
                  const Color(0xFF2A2F3E),
                ]
                    : [
                  const Color(0xFFF8FAFC),
                  const Color(0xFFE2E8F0),
                  const Color(0xFFCBD5E1),
                ],
              ),
            ),
            child: Stack(
              children: [
                // Background candlestick chart
                Positioned.fill(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _candlestickAnimation,
                      builder: (context, child) {
                        return CustomPaint(
                          painter: ThemeResponsiveCandlestickPainter(
                            _candlestickAnimation.value,
                            isDark,
                          ),
                        );
                      },
                    ),
                  ),
                ),

                // Ticker tape at top
                Positioned(
                  top: 60.h,
                  left: 0,
                  right: 0,
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _tickerAnimation,
                      builder: (context, child) {
                        return Container(
                          height: 40.h,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1A1F2E).withOpacity(0.8)
                                : Colors.white.withOpacity(0.9),
                            border: Border(
                              bottom: BorderSide(
                                color: _primaryAccent.withOpacity(0.2),
                                width: 1,
                              ),
                            ),
                          ),
                          child: _buildTickerTape(),
                        );
                      },
                    ),
                  ),
                ),

                // Main content
                Center(
                  child: AnimatedBuilder(
                    animation: _masterController,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _fadeAnimation.value,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Investment image
                            RepaintBoundary(
                              child: Column(
                                children: [
                                  Text(
                                    'INVESTMENT',
                                    style: TextStyle(
                                      fontSize: 32.sp,
                                      fontWeight: FontWeight.w300,
                                      color: _primaryAccent,
                                      letterSpacing: 4,
                                    ),
                                  ),
                                  SizedBox(height: 8.h),
                                  Container(
                                    width: 200.w,
                                    height: 1.h,
                                    color: _primaryAccent.withOpacity(0.5),
                                  ),
                                  SizedBox(height: 16.h),
                                  Text(
                                    'TRACKING',
                                    style: TextStyle(
                                      fontSize: 42.sp,
                                      fontWeight: FontWeight.w700,
                                      color: _textPrimary,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                  SizedBox(height: 12.h),
                                  Text(
                                    'PROFESSIONAL PORTFOLIO MANAGEMENT',
                                    style: TextStyle(
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w400,
                                      color: _textSecondary,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 60.h),

                            // Loading indicator with FCM status
                            Transform.translate(
                              offset: Offset(0, _textSlideAnimation.value),
                              child: Column(
                                children: [
                                  SizedBox(height: 20.h),
                                  Text(
                                    provider.fcmToken != null
                                        ? 'LOADING PORTFOLIO DATA'
                                        : 'INITIALIZING NOTIFICATIONS',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w500,
                                      color: _textSecondary,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                // Bottom border
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: AnimatedBuilder(
                    animation: _fadeAnimation,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _fadeAnimation.value,
                        child: Container(
                          height: 4.h,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                _primaryAccent,
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Theme-responsive candlestick painter
class ThemeResponsiveCandlestickPainter extends CustomPainter {
  final double progress;
  final bool isDark;
  static List<CandlestickData>? _cachedCandlesticks;

  ThemeResponsiveCandlestickPainter(this.progress, this.isDark);

  @override
  void paint(Canvas canvas, Size size) {
    _cachedCandlesticks ??= _generateCandlestickData(20);
    final candlesticks = _cachedCandlesticks!;
    final candlestickWidth = size.width / candlesticks.length;
    final progressIndex = (candlesticks.length * progress).floor();

    for (int i = 0; i < progressIndex; i++) {
      _drawCandlestick(
        canvas,
        candlesticks[i],
        Offset(i * candlestickWidth + candlestickWidth / 2, 0),
        candlestickWidth * 0.6,
        size.height,
      );
    }
  }

  List<CandlestickData> _generateCandlestickData(int count) {
    final random = math.Random(42);
    final data = <CandlestickData>[];
    double basePrice = 100.0;

    for (int i = 0; i < count; i++) {
      final open = basePrice + (random.nextDouble() - 0.5) * 10;
      final close = open + (random.nextDouble() - 0.5) * 15;
      final high = math.max(open, close) + random.nextDouble() * 8;
      final low = math.min(open, close) - random.nextDouble() * 8;

      data.add(CandlestickData(
        open: open,
        high: high,
        low: low,
        close: close,
      ));
      basePrice = close;
    }
    return data;
  }

  void _drawCandlestick(Canvas canvas, CandlestickData data, Offset center, double width, double height) {
    final isGreen = data.close > data.open;
    final color = isGreen ? const Color(0xFF10B981) : const Color(0xFFEF4444);

    final paint = Paint()
      ..color = color.withOpacity(isDark ? 0.3 : 0.2)
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = color.withOpacity(isDark ? 0.6 : 0.4)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    const maxPrice = 150.0;
    const minPrice = 50.0;
    const priceRange = maxPrice - minPrice;

    final openY = height - ((data.open - minPrice) / priceRange) * height * 0.8;
    final closeY = height - ((data.close - minPrice) / priceRange) * height * 0.8;
    final highY = height - ((data.high - minPrice) / priceRange) * height * 0.8;
    final lowY = height - ((data.low - minPrice) / priceRange) * height * 0.8;

    // Draw wick
    canvas.drawLine(Offset(center.dx, highY), Offset(center.dx, lowY), strokePaint);

    // Draw body
    final bodyRect = Rect.fromLTWH(
      center.dx - width / 2,
      math.min(openY, closeY),
      width,
      (openY - closeY).abs(),
    );
    canvas.drawRect(bodyRect, paint);
    canvas.drawRect(bodyRect, strokePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is ThemeResponsiveCandlestickPainter &&
        (oldDelegate.progress != progress || oldDelegate.isDark != isDark);
  }
}

class CandlestickData {
  final double open;
  final double high;
  final double low;
  final double close;

  CandlestickData({
    required this.open,
    required this.high,
    required this.low,
    required this.close,
  });
}
