import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/real_time_api_service.dart';
import '../../src/Portfolio/asset.dart';

class SellAssetsProvider extends ChangeNotifier {
  final Asset asset;
  final String? userUid;
  final TextEditingController quantityController = TextEditingController();

  bool _isLoading = false;
  double? _currentPrice;
  bool _sellAll = false;
  double _walletBalance = 0.0;

  bool get isLoading => _isLoading;
  double? get currentPrice => _currentPrice;
  bool get sellAll => _sellAll;
  double get walletBalance => _walletBalance;

  double get saleAmount {
    final quantity = double.tryParse(quantityController.text) ?? 0;
    return quantity * (_currentPrice ?? 0);
  }

  double get profitLoss {
    final quantity = double.tryParse(quantityController.text) ?? 0;
    return saleAmount - (quantity * asset.buyPrice);
  }

  double get newWalletBalance => _walletBalance + saleAmount;

  SellAssetsProvider({required this.asset, required this.userUid}) {
    _initialize();
  }

  Future<void> _initialize() async {
    await _getCurrentPrice();
    await _loadWalletBalance();
  }

  Future<void> _getCurrentPrice() async {
    _isLoading = true;
    notifyListeners();

    try {
      final price = asset.type == AssetType.crypto
          ? await RealTimeApiService.getCryptoPrice(asset.symbol)
          : await RealTimeApiService.getUSStockPrice(asset.symbol);
      _currentPrice = price;
    } catch (e) {
      _currentPrice = asset.currentPrice;
      debugPrint('Error fetching current price: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadWalletBalance() async {
    if (userUid == null) return;

    try {
      final walletDoc = await FirebaseFirestore.instance
          .collection('wallets')
          .doc(userUid)
          .get();

      if (walletDoc.exists) {
        _walletBalance = (walletDoc.data()?['balance'] ?? 0.0).toDouble();
      } else {
        await FirebaseFirestore.instance
            .collection('wallets')
            .doc(userUid)
            .set({'balance': 0.0, 'createdAt': FieldValue.serverTimestamp()});
        _walletBalance = 0.0;
      }
      notifyListeners();
    } catch (e) {
      _walletBalance = 0.0;
      notifyListeners();
      debugPrint('Error loading wallet balance: $e');
    }
  }

  void toggleSellAll() {
    _sellAll = !_sellAll;
    quantityController.text = _sellAll ? asset.quantity.toString() : '';
    notifyListeners();
  }

  void updateQuantity(String value) {
    notifyListeners();
  }

  String? validateQuantity(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter quantity to sell';
    }

    final quantity = double.tryParse(value);
    if (quantity == null || quantity <= 0) {
      return 'Please enter a valid quantity';
    }

    if (quantity > asset.quantity) {
      return 'Cannot sell more than you own (${asset.quantity})';
    }

    return null;
  }

  Future<void> _storeSellDetails(double quantity, double saleAmount, double profitLoss) async {
    if (userUid == null) return;

    await FirebaseFirestore.instance.collection('sell_details').add({
      'userId': userUid,
      'assetId': asset.id,
      'symbol': asset.symbol,
      'name': asset.name,
      'type': asset.type.toString(),
      'quantitySold': quantity,
      'sellPrice': _currentPrice,
      'buyPrice': asset.buyPrice,
      'saleAmount': saleAmount,
      'profitLoss': profitLoss,
      'sellDate': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _updateWalletBalance(double amount) async {
    if (userUid == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('wallets')
          .doc(userUid)
          .update({
        'balance': FieldValue.increment(amount),
        'lastUpdated': FieldValue.serverTimestamp(),
      });
      _walletBalance += amount;
      notifyListeners();
    } catch (e) {
      await FirebaseFirestore.instance
          .collection('wallets')
          .doc(userUid)
          .set({
        'balance': amount,
        'createdAt': FieldValue.serverTimestamp(),
        'lastUpdated': FieldValue.serverTimestamp(),
      });
      _walletBalance = amount;
      notifyListeners();
      debugPrint('Error updating wallet balance: $e');
    }
  }

  Future<Map<String, dynamic>> sellAsset() async {
    if (userUid == null) {
      return {'success': false, 'message': 'Please log in to sell assets'};
    }

    _isLoading = true;
    notifyListeners();

    try {
      final quantityToSell = double.parse(quantityController.text);
      final saleAmountValue = saleAmount;
      final profitLossValue = profitLoss;

      await _storeSellDetails(quantityToSell, saleAmountValue, profitLossValue);
      await _updateWalletBalance(saleAmountValue);

      _isLoading = false;
      notifyListeners();

      return {
        'success': true,
        'quantityToSell': quantityToSell,
        'saleAmount': saleAmountValue,
        'currentPrice': _currentPrice,
      };
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      debugPrint('Error selling asset: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  @override
  void dispose() {
    quantityController.dispose();
    super.dispose();
  }
}
