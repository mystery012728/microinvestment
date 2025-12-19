import 'package:flutter/material.dart';

class MainProvider extends ChangeNotifier {
  int _currentIndex = 0;
  int _previousIndex = 0;
  bool _isInitialized = false;

  // Getters
  int get currentIndex => _currentIndex;
  int get previousIndex => _previousIndex;
  bool get isInitialized => _isInitialized;

  // To determine flip direction
  bool get shouldFlip => (_previousIndex == 3 && _currentIndex == 4) ||
      (_previousIndex == 4 && _currentIndex == 3);

  // Screen titles for reference
  final List<String> _screenTitles = [
    'Portfolio',
    'Watchlist',
    'News',
    'Activity',
    'Settings',
  ];

  String get currentScreenTitle => _screenTitles[_currentIndex];

  /// Initialize the provider
  void initialize() {
    if (!_isInitialized) {
      _isInitialized = true;
      notifyListeners();
    }
  }

  /// Set the current bottom navigation index
  void setCurrentIndex(int index) {
    if (index >= 0 && index < _screenTitles.length && index != _currentIndex) {
      _previousIndex = _currentIndex;
      _currentIndex = index;
      notifyListeners();
    }
  }

  /// Navigate to a specific screen by index
  void navigateToScreen(int screenIndex) {
    setCurrentIndex(screenIndex);
  }

  /// Navigate to Portfolio screen
  void navigateToPortfolio() {
    setCurrentIndex(0);
  }

  /// Navigate to Watchlist screen
  void navigateToWatchlist() {
    setCurrentIndex(1);
  }

  /// Navigate to News screen
  void navigateToNews() {
    setCurrentIndex(2);
  }

  /// Navigate to Activity screen
  void navigateToActivity() {
    setCurrentIndex(3);
  }

  /// Navigate to Settings screen
  void navigateToSettings() {
    setCurrentIndex(4);
  }

  /// Reset to initial state
  void reset() {
    _currentIndex = 0;
    _previousIndex = 0;
    _isInitialized = false;
    notifyListeners();
  }

  @override
  void dispose() {
    super.dispose();
  }
}
