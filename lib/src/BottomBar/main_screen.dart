import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../NewsArticles/news_screen.dart';
import '../Portfolio/portfolio_provider.dart';
import '../Portfolio/portfolio_screen.dart';
import '../WatchList/watchlist_screen.dart';
import '../socialActivity/social_activity.dart';
import '../Settings/settings_screen.dart';
import 'main_provider.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      const PortfolioScreen(),
      const WatchlistScreen(),
      const NewsScreen(),
      const SocialActivityScreen(),
      const SettingsScreen(),
    ];

    // Initialize providers after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PortfolioProvider>().refreshPortfolio();
      context.read<MainProvider>().initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MainProvider>(
      builder: (context, mainProvider, child) {
        return Scaffold(
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            child: Container(
              key: ValueKey<int>(mainProvider.currentIndex),
              child: _screens[mainProvider.currentIndex],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            height: 64.h,
            selectedIndex: mainProvider.currentIndex,
            onDestinationSelected: (index) {
              mainProvider.setCurrentIndex(index);
            },
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            elevation: 0,
            destinations: [
              NavigationDestination(
                icon: Icon(Icons.pie_chart_outline, size: 22.sp),
                selectedIcon: Icon(Icons.pie_chart, size: 24.sp),
                label: 'Portfolio',
              ),
              NavigationDestination(
                icon: Icon(Icons.visibility_outlined, size: 22.sp),
                selectedIcon: Icon(Icons.visibility, size: 24.sp),
                label: 'Watchlist',
              ),
              NavigationDestination(
                icon: Icon(Icons.article_outlined, size: 22.sp),
                selectedIcon: Icon(Icons.article, size: 24.sp),
                label: 'News',
              ),
              NavigationDestination(
                icon: Icon(Icons.social_distance_outlined, size: 22.sp),
                selectedIcon: Icon(Icons.social_distance, size: 24.sp),
                label: 'Activity',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined, size: 22.sp),
                selectedIcon: Icon(Icons.settings, size: 24.sp),
                label: 'Settings',
              ),
            ],
          ),
        );
      },
    );
  }
}
