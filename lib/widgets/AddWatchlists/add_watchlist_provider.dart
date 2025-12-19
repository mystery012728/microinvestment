import 'package:flutter/material.dart';
import '../../services/real_time_api_service.dart';
import '../../src/WatchList/watchlist_provider.dart';

class AddWatchlistProvider extends ChangeNotifier {
  final WatchlistProvider watchlistProvider;

  AddWatchlistProvider(this.watchlistProvider);

  final TextEditingController searchController = TextEditingController();
  bool isSearching = false;
  bool isLoading = false;
  List<Map<String, dynamic>> searchResults = [];
  String selectedType = 'all';
  String? error;
  final Map<String, double> cachedPrices = {};

  final List<Map<String, String>> assetTypes = [
    {'value': 'all', 'label': 'All Assets'},
    {'value': 'stock', 'label': 'Stocks'},
    {'value': 'crypto', 'label': 'Crypto'},
  ];

  final List<Map<String, String>> popularSuggestions = [
    {'symbol': 'AAPL', 'name': 'Apple Inc.', 'type': 'stock'},
    {'symbol': 'BTC', 'name': 'Bitcoin', 'type': 'crypto'},
    {'symbol': 'GOOGL', 'name': 'Alphabet Inc.', 'type': 'stock'},
    {'symbol': 'ETH', 'name': 'Ethereum', 'type': 'crypto'},
  ];

  void updateSelectedType(String type) {
    selectedType = type;
    notifyListeners();
    if (searchController.text.isNotEmpty) {
      searchAssets(searchController.text);
    }
  }

  void setError(String? value) {
    error = value;
    notifyListeners();
  }

  void clearResults() {
    searchResults = [];
    isSearching = false;
    notifyListeners();
  }

  Future<void> searchAssets(String query) async {
    if (query.isEmpty) {
      clearResults();
      return;
    }

    isSearching = true;
    error = null;
    notifyListeners();

    try {
      final results = await RealTimeApiService.searchAssets(query);
      final allowed = results
          .where((asset) => asset['type'] == 'stock' || asset['type'] == 'crypto')
          .toList();
      searchResults = selectedType == 'all'
          ? allowed
          : allowed.where((asset) => asset['type'] == selectedType).toList();
      isSearching = false;
      notifyListeners();
      _fetchPricesForResults(searchResults);
    } catch (e) {
      error = 'Search failed: ${e.toString()}';
      searchResults = [];
      isSearching = false;
      notifyListeners();
    }
  }

  Future<void> _fetchPricesForResults(List<Map<String, dynamic>> results) async {
    final symbols = results.map((asset) => asset['symbol'] as String).toList();
    try {
      final prices = await RealTimeApiService.getMultipleAssetPrices(symbols);
      cachedPrices.addAll(prices);
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to fetch prices: $e');
    }
  }

  Future<bool> addToWatchlist(Map<String, dynamic> asset) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      double currentPrice = cachedPrices[asset['symbol']] ?? 0.0;
      if (currentPrice == 0.0) {
        final symbol = asset['symbol'] as String;
        currentPrice = asset['type'] == 'crypto'
            ? await RealTimeApiService.getCryptoPrice(symbol)
            : await RealTimeApiService.getUSStockPrice(symbol);
      }

      await watchlistProvider.addToWatchlist(
        asset['symbol'] as String,
        asset['name'] as String,
        asset['type'] as String,
        currentPrice,
        asset['market'] as String,
      );

      isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      error = e.toString();
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }
}
