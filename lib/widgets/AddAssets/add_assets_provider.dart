import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/real_time_api_service.dart';
import '../../src/Portfolio/asset.dart';

class AddAssetsProvider extends ChangeNotifier {
  final String? userUid;
  final TextEditingController symbolController = TextEditingController();
  final TextEditingController quantityController = TextEditingController();

  AssetType _selectedType = AssetType.stock;
  bool _isLoading = false;
  bool _isSearching = false;
  List<Map<String, dynamic>> _searchResults = [];
  String? _selectedAssetName;
  double? _currentPrice;
  String? _selectedMarket;
  double _walletBalance = 0.0;

  AssetType get selectedType => _selectedType;
  bool get isLoading => _isLoading;
  bool get isSearching => _isSearching;
  List<Map<String, dynamic>> get searchResults => _searchResults;
  String? get selectedAssetName => _selectedAssetName;
  double? get currentPrice => _currentPrice;
  String? get selectedMarket => _selectedMarket;
  double get walletBalance => _walletBalance;

  double get totalInvestment {
    final quantity = double.tryParse(quantityController.text) ?? 0;
    return quantity * (_currentPrice ?? 0);
  }

  bool get hasInsufficientBalance => totalInvestment > _walletBalance;

  AddAssetsProvider({required this.userUid}) {
    _initialize();
  }

  Future<void> _initialize() async {
    await loadWalletBalance();
  }

  Future<void> loadWalletBalance() async {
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

  Future<void> updateWalletBalance(double amount) async {
    if (userUid == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('wallets')
          .doc(userUid)
          .update({
        'balance': FieldValue.increment(-amount),
        'lastUpdated': FieldValue.serverTimestamp(),
      });
      _walletBalance -= amount;
      notifyListeners();
    } catch (e) {
      await FirebaseFirestore.instance
          .collection('wallets')
          .doc(userUid)
          .set({
        'balance': -amount,
        'createdAt': FieldValue.serverTimestamp(),
        'lastUpdated': FieldValue.serverTimestamp(),
      });
      _walletBalance = -amount;
      notifyListeners();
      debugPrint('Error updating wallet balance: $e');
    }
  }

  void setAssetType(AssetType type) {
    _selectedType = type;
    resetSearch();
    notifyListeners();
  }

  void resetSearch() {
    _searchResults.clear();
    _selectedAssetName = null;
    _currentPrice = null;
    _selectedMarket = null;
    symbolController.clear();
    notifyListeners();
  }

  Future<void> searchAssets(String query) async {
    if (query.length < 2) {
      _searchResults.clear();
      _currentPrice = null;
      _selectedAssetName = null;
      _selectedMarket = null;
      notifyListeners();
      return;
    }

    _isSearching = true;
    notifyListeners();

    try {
      final results = await RealTimeApiService.searchAssets(query);
      _searchResults = results
          .where((result) => _isValidAssetType(result['type']))
          .take(10)
          .toList();
    } catch (e) {
      _searchResults.clear();
      debugPrint('Search error: $e');
      rethrow;
    } finally {
      _isSearching = false;
      notifyListeners();
    }
  }

  bool _isValidAssetType(String type) {
    if (_selectedType == AssetType.crypto) return type == 'crypto';
    return type == 'stock';
  }

  Future<void> selectAsset(Map<String, dynamic> asset) async {
    symbolController.text = asset['symbol'];
    _selectedAssetName = asset['name'];
    _selectedMarket = asset['market'];
    _searchResults.clear();
    _isLoading = true;
    notifyListeners();

    try {
      final price = await _fetchAssetPrice(asset);
      _currentPrice = price;
    } catch (e) {
      _currentPrice = null;
      debugPrint('Error fetching price: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<double> _fetchAssetPrice(Map<String, dynamic> asset) async {
    final symbol = asset['symbol'];
    final type = asset['type'];

    if (type == 'crypto') {
      return await RealTimeApiService.getCryptoPrice(symbol);
    } else {
      return await RealTimeApiService.getUSStockPrice(symbol);
    }
  }

  String? validateSymbol(String? value) {
    if (value == null || value.isEmpty) return 'Please enter a symbol';
    if (_currentPrice == null) return 'Please select a valid asset';
    return null;
  }

  String? validateQuantity(String? value) {
    if (value == null || value.isEmpty) return 'Please enter quantity';
    final quantity = double.tryParse(value);
    if (quantity == null || quantity <= 0) return 'Please enter a valid quantity';
    return null;
  }

  String getHintText() {
    switch (_selectedType) {
      case AssetType.stock:
        return 'e.g., AAPL, MSFT';
      case AssetType.crypto:
        return 'e.g., BTC, ETH';
      case AssetType.etf:
        return '';
    }
  }

  String getTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'crypto':
        return '₿';
      case 'stock':
        return '📈';
      case 'etf':
        return '📊';
      default:
        return '💰';
    }
  }

  Future<Asset> addAsset() async {
    if (userUid == null) {
      throw Exception('Please log in to add assets');
    }

    _isLoading = true;
    notifyListeners();

    try {
      final asset = Asset(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        symbol: symbolController.text.toUpperCase(),
        name: _selectedAssetName ?? symbolController.text.toUpperCase(),
        type: _selectedType,
        quantity: double.parse(quantityController.text),
        buyPrice: _currentPrice!,
        currentPrice: _currentPrice!,
        purchaseDate: DateTime.now(),
      );

      await FirebaseFirestore.instance.collection('buy_details').add({
        'userId': userUid,
        'asset_id': asset.id,
        'symbol': asset.symbol,
        'name': asset.name,
        'type': asset.type.name,
        'quantity': asset.quantity,
        'buy_price': asset.buyPrice,
        'total_investment': totalInvestment,
        'market': _selectedMarket,
        'purchase_date': asset.purchaseDate,
        'timestamp': FieldValue.serverTimestamp(),
      });

      await updateWalletBalance(totalInvestment);

      _isLoading = false;
      notifyListeners();

      return asset;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      debugPrint('Error adding asset: $e');
      rethrow;
    }
  }

  @override
  void dispose() {
    symbolController.dispose();
    quantityController.dispose();
    super.dispose();
  }
}
