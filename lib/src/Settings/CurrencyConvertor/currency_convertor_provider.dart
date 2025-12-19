import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum CurrencyType {
  usd,
  inr,
  eur,
  aed,
}

extension CurrencyTypeExtension on CurrencyType {
  String get code {
    switch (this) {
      case CurrencyType.usd:
        return 'USD';
      case CurrencyType.inr:
        return 'INR';
      case CurrencyType.eur:
        return 'EUR';
      case CurrencyType.aed:
        return 'AED';
    }
  }

  String get symbol {
    switch (this) {
      case CurrencyType.usd:
        return '\$';
      case CurrencyType.inr:
        return '₹';
      case CurrencyType.eur:
        return '€';
      case CurrencyType.aed:
        return 'د.إ';
    }
  }

  String get name {
    switch (this) {
      case CurrencyType.usd:
        return 'US Dollar';
      case CurrencyType.inr:
        return 'Indian Rupee';
      case CurrencyType.eur:
        return 'Euro';
      case CurrencyType.aed:
        return 'UAE Dirham';
    }
  }

  String get flag {
    switch (this) {
      case CurrencyType.usd:
        return '🇺🇸';
      case CurrencyType.inr:
        return '🇮🇳';
      case CurrencyType.eur:
        return '🇪🇺';
      case CurrencyType.aed:
        return '🇦🇪';
    }
  }
}

class CurrencyConvertorProvider extends ChangeNotifier {
  final String? userUid;

  CurrencyType _selectedCurrency = CurrencyType.usd;
  CurrencyType _previousCurrency = CurrencyType.usd;
  Map<String, double> _exchangeRates = {};
  bool _isLoading = false;
  bool _isInitialized = false;
  String? _error;
  DateTime? _lastUpdated;
  bool _disposed = false;

  CurrencyType get selectedCurrency => _selectedCurrency;
  CurrencyType get previousCurrency => _previousCurrency;
  Map<String, double> get exchangeRates => _exchangeRates;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String? get error => _error;
  DateTime? get lastUpdated => _lastUpdated;

  CurrencyConvertorProvider({required this.userUid}) {
    _initialize();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _initialize() async {
    await _loadSavedCurrency();
    await fetchExchangeRates();
    if (_disposed) return;
    _isInitialized = true;
    _safeNotify();
  }

  Future<void> _loadSavedCurrency() async {
    try {
      if (userUid != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(userUid)
            .get();

        if (userDoc.exists) {
          final currencyCode = userDoc.data()?['preferredCurrency'] as String?;
          if (currencyCode != null) {
            _selectedCurrency = _getCurrencyTypeFromCode(currencyCode);
            _previousCurrency = _selectedCurrency;
          }
        }
      } else {
        final prefs = await SharedPreferences.getInstance();
        final currencyCode = prefs.getString('preferredCurrency');
        if (currencyCode != null) {
          _selectedCurrency = _getCurrencyTypeFromCode(currencyCode);
          _previousCurrency = _selectedCurrency;
        }
      }
    } catch (e) {
      debugPrint('Error loading saved currency: $e');
    }
  }

  CurrencyType _getCurrencyTypeFromCode(String code) {
    switch (code.toUpperCase()) {
      case 'INR':
        return CurrencyType.inr;
      case 'EUR':
        return CurrencyType.eur;
      case 'AED':
        return CurrencyType.aed;
      default:
        return CurrencyType.usd;
    }
  }

  Future<void> fetchExchangeRates() async {
    _isLoading = true;
    _error = null;
    _safeNotify();

    try {
      // Using exchangerate-api.com (free tier: 1,500 requests/month)
      final response = await http.get(
        Uri.parse('https://api.exchangerate-api.com/v4/latest/USD'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final rates = data['rates'] as Map<String, dynamic>;

        _exchangeRates = {
          'USD': 1.0,
          'INR': (rates['INR'] as num).toDouble(),
          'EUR': (rates['EUR'] as num).toDouble(),
          'AED': (rates['AED'] as num).toDouble(),
        };

        _lastUpdated = DateTime.now();
      } else {
        throw Exception('Failed to fetch exchange rates');
      }
    } catch (e) {
      _error = 'Failed to fetch live rates: $e';
      // Fallback to approximate rates if API fails
      _exchangeRates = {
        'USD': 1.0,
        'INR': 83.12,
        'EUR': 0.92,
        'AED': 3.67,
      };
      _lastUpdated = DateTime.now();
      debugPrint('Error fetching exchange rates: $e');
    } finally {
      if (_disposed) return;
      _isLoading = false;
      _safeNotify();
    }
  }

  void selectCurrency(CurrencyType currency) {
    _selectedCurrency = currency;
    _safeNotify();
  }

  double getConversionRate(CurrencyType from, CurrencyType to) {
    if (_exchangeRates.isEmpty) return 0.0;

    final fromRate = _exchangeRates[from.code] ?? 1.0;
    final toRate = _exchangeRates[to.code] ?? 1.0;

    return toRate / fromRate;
  }

  String getConversionText() {
    final rate = getConversionRate(_previousCurrency, _selectedCurrency);
    return '1 ${_previousCurrency.symbol} = ${rate.toStringAsFixed(4)} ${_selectedCurrency.symbol}';
  }

  Future<bool> saveCurrencyPreference() async {
    _isLoading = true;
    _safeNotify();

    try {
      if (userUid != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userUid)
            .update({
          'preferredCurrency': _selectedCurrency.code,
          'currencyUpdatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('preferredCurrency', _selectedCurrency.code);
      }

      _previousCurrency = _selectedCurrency;
      _isLoading = false;
      _safeNotify();
      return true;
    } catch (e) {
      _error = 'Failed to save currency preference: $e';
      _isLoading = false;
      _safeNotify();
      debugPrint('Error saving currency preference: $e');
      return false;
    }
  }

  void resetSelection() {
    _selectedCurrency = _previousCurrency;
    _safeNotify();
  }

  String formatAmount(double amount) {
    return '${_selectedCurrency.symbol}${amount.toStringAsFixed(2)}';
  }

  double convertAmount(double amount, CurrencyType from, CurrencyType to) {
    if (_exchangeRates.isEmpty) return amount;

    final rate = getConversionRate(from, to);
    return amount * rate;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
