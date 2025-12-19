import 'package:flutter/material.dart';
import 'package:microinvestment/src/BottomBar/main_screen.dart';
import 'package:microinvestment/src/SplashScreen/splash_screen.dart';
import 'package:microinvestment/src/Auth/Login/login_screen.dart';
import 'package:microinvestment/src/Biomatrics/biometric_screen.dart';


class Routes {
  static const String splash = "/"; // initial route
  static const String mainScreen = "/main";
  static const String login = "/login";
  static const String biometric = "/biometric";
  static const String register = "/register"; // alias mapping if needed


  static Route<dynamic>? generateRoutes(RouteSettings settings){

    final name = settings.name;

    switch(name) {

      case Routes.splash:
        return _buildPage(const SplashScreen());

      case Routes.mainScreen:
        return _buildPage(const MainScreen());

      case Routes.login:
      case Routes.register: // keep alias for older references
        return _buildPage(const LoginScreen());

      case Routes.biometric:
        return _buildPage(const BiometricScreen());
    }
  }

  static MaterialPageRoute _buildPage(Widget page) {
    return MaterialPageRoute(
        builder: (context){
          return page;
        }
    );
  }


}