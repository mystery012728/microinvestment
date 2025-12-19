import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;

import '../src/NewsArticles/news_article.dart';


class RealTimeApiService {
  static const List<String> _finnhubApiKeys = [
    'd1lag6pr01qt4thevlugd1lag6pr01qt4thevlv0',
    'd1j0r5pr01qhbuvspkpgd1j0r5pr01qhbuvspkq0',
    'd1lah59r01qt4thevrh0d1lah59r01qt4thevrhg',
  ];

  static int _currentFinnhubKeyIndex = 0;
  static const String _finnhubBaseUrl = 'https://finnhub.io/api/v1';

  static final Map<String, StreamController<double>> _priceStreams = {};
  static Timer? _priceUpdateTimer;
  static final Map<String, double> _lastPrices = {};
  static final Map<String, DateTime> _lastApiCall = {};
  static final Map<String, int> _failureCount = {};
  static const Duration _apiCooldown = Duration(seconds: 30);
  static const int _maxFailures = 3;

  // Get current Finnhub API key and rotate if needed
  static String _getCurrentFinnhubApiKey() {
    return _finnhubApiKeys[_currentFinnhubKeyIndex];
  }

  // Rotate to next Finnhub API key
  static void _rotateFinnhubApiKey() {
    _currentFinnhubKeyIndex = (_currentFinnhubKeyIndex + 1) % _finnhubApiKeys.length;
    print('Rotated to Finnhub API key index: $_currentFinnhubKeyIndex');
  }

  // Make Finnhub API request with key rotation on rate limit
  static Future<http.Response> _makeFinnhubApiRequest(String endpoint) async {
    int attempts = 0;
    const maxAttempts = 3;

    while (attempts < maxAttempts) {
      try {
        final apiKey = _getCurrentFinnhubApiKey();
        final response = await http.get(
          Uri.parse('$_finnhubBaseUrl$endpoint&token=$apiKey'),
          headers: {'Content-Type': 'application/json'},
        ).timeout(const Duration(seconds: 10));

        // If rate limited (429) or unauthorized (401), try next key
        if (response.statusCode == 429 || response.statusCode == 401) {
          print('Finnhub API key rate limited or unauthorized, rotating...');
          _rotateFinnhubApiKey();
          attempts++;
          continue;
        }

        return response;
      } catch (e) {
        print('Finnhub API request error: $e');
        attempts++;
        if (attempts < maxAttempts) {
          _rotateFinnhubApiKey();
        }
      }
    }

    throw Exception('All Finnhub API keys exhausted or network error');
  }

  // Initialize real-time connection with shorter intervals for real-time updates
  static void initializeRealTimeConnection() {
    _priceUpdateTimer?.cancel();
    _priceUpdateTimer = Timer.periodic(const Duration(seconds: 45), (timer) {
      if (_priceStreams.isNotEmpty) {
        _updateAllPrices();
      }
    });
  }

  // Subscribe to symbol price updates
  static void subscribeToSymbol(String symbol, Function(double) onPriceUpdate) {
    if (!_priceStreams.containsKey(symbol)) {
      _priceStreams[symbol] = StreamController<double>.broadcast();
      _failureCount[symbol] = 0;
    }

    _priceStreams[symbol]!.stream.listen(onPriceUpdate);

    // Get initial price immediately
    _getInitialPrice(symbol);
  }

  // Get initial price for a symbol
  static Future<void> _getInitialPrice(String symbol) async {
    try {
      final double price = await getUSStockPrice(symbol);
      _lastPrices[symbol] = price;
      _priceStreams[symbol]?.add(price);
    } catch (e) {
      print('Error getting initial price for $symbol: $e');
      final mockPrice = _getMockPrice(symbol);
      _lastPrices[symbol] = mockPrice;
      _priceStreams[symbol]?.add(mockPrice);
    }
  }

  // Unsubscribe from symbol
  static void unsubscribeFromSymbol(String symbol) {
    _priceStreams[symbol]?.close();
    _priceStreams.remove(symbol);
    _lastPrices.remove(symbol);
    _lastApiCall.remove(symbol);
    _failureCount.remove(symbol);
  }

  // Update all subscribed prices with real-time data
  static Future<void> _updateAllPrices() async {
    final symbols = _priceStreams.keys.toList();
    for (final symbol in symbols) {
      // Skip if too many recent failures
      if (_failureCount[symbol]! >= _maxFailures) {
        _updateWithMockPrice(symbol);
        continue;
      }

      // Check API cooldown
      final lastCall = _lastApiCall[symbol];
      if (lastCall != null && DateTime.now().difference(lastCall) < _apiCooldown) {
        continue;
      }

      try {
        final double? price = await _getUSStockPriceWithFallback(symbol);

        if (price != null) {
          _lastApiCall[symbol] = DateTime.now();
          _failureCount[symbol] = 0;

          // Only emit if price changed significantly (0.1% threshold for real-time)
          final lastPrice = _lastPrices[symbol];
          if (lastPrice == null || (price - lastPrice).abs() > lastPrice * 0.001) {
            _lastPrices[symbol] = price;
            _priceStreams[symbol]?.add(price);
          }
        } else {
          _handlePriceFailure(symbol);
        }
      } catch (e) {
        print('Price update failed for $symbol: $e');
        _handlePriceFailure(symbol);
      }

      // Shorter delay between API calls for real-time updates
      await Future.delayed(const Duration(milliseconds: 200));
    }
  }

  static void _handlePriceFailure(String symbol) {
    _failureCount[symbol] = (_failureCount[symbol] ?? 0) + 1;
    _updateWithMockPrice(symbol);
  }

  static void _updateWithMockPrice(String symbol) {
    try {
      final mockPrice = _getMockPrice(symbol);
      _lastPrices[symbol] = mockPrice;
      _priceStreams[symbol]?.add(mockPrice);
    } catch (e) {
      print('Mock price generation failed for $symbol: $e');
    }
  }

  // US stock price with Finnhub API key rotation
  static Future<double?> _getUSStockPriceWithFallback(String symbol) async {
    // Try Finnhub with key rotation
    try {
      final response = await _makeFinnhubApiRequest('/quote?symbol=$symbol');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['c'] != null && data['c'] != 0) {
          final price = data['c'].toDouble();
          if (price > 0) {
            return price;
          }
        }
      }
    } catch (e) {
      print('Finnhub failed for $symbol: $e');
    }

    return null;
  }

  // Public methods with real-time data
  static Future<double> getUSStockPrice(String symbol) async {
    final price = await _getUSStockPriceWithFallback(symbol);
    return price ?? _getMockPrice(symbol);
  }

  // Compatibility wrappers to keep existing UI code working
  static Future<double> getIndianStockPrice(String symbol) async {
    return getUSStockPrice(symbol);
  }

  static Future<double> getCryptoPrice(String symbol) async {
    return getUSStockPrice(symbol);
  }

  // Get multiple asset prices with better batching and real-time data
  static Future<Map<String, double>> getMultipleAssetPrices(List<String> symbols) async {
    final prices = <String, double>{};

    // Process in smaller batches to avoid overwhelming APIs
    const batchSize = 3;
    for (int i = 0; i < symbols.length; i += batchSize) {
      final batch = symbols.skip(i).take(batchSize).toList();

      // Process batch in parallel for better performance
      final futures = batch.map((symbol) async {
        try {
          return MapEntry(symbol, await getUSStockPrice(symbol));
        } catch (e) {
          print('Failed to get price for $symbol: $e');
          return MapEntry(symbol, _getMockPrice(symbol));
        }
      });

      final results = await Future.wait(futures);
      for (final result in results) {
        prices[result.key] = result.value;
      }

      // Shorter delay between batches for real-time updates
      if (i + batchSize < symbols.length) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
    }

    return prices;
  }

  // Search for assets with improved error handling and real API integration
  static Future<List<Map<String, dynamic>>> searchAssets(String query) async {
    try {
      final results = <Map<String, dynamic>>[];

      // Search US stocks with Finnhub
      try {
        final response = await _makeFinnhubApiRequest('/search?q=$query');
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final searchResults = data['result'] as List?;
          if (searchResults != null) {
            final usStocks = searchResults.take(10).map((result) => {
              'symbol': result['symbol'] as String,
              'name': result['description'] as String,
              'type': result['type'] == 'Common Stock' ? 'stock' : 'other',
              'market': 'US',
            }).toList();
            results.addAll(usStocks);
          }
        }
      } catch (e) {
        print('Finnhub search failed: $e');
      }

      // If no real results, add mock results
      if (results.isEmpty) {
        results.addAll(_getMockSearchResults(query));
      }

      return results.take(20).toList();
    } catch (e) {
      print('Search failed, returning mock data: $e');
      return _getMockSearchResults(query);
    }
  }

  // Get financial news with real-time updates
  static Future<List<NewsArticle>> getFinancialNews() async {
    try {
      // Try Finnhub market news
      final response = await _makeFinnhubApiRequest('/news?category=general');
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as List;
        return data.take(10).map((article) => NewsArticle(
          id: article['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
          title: article['headline'] ?? 'No title',
          description: article['summary'] ?? 'No description',
          url: article['url'] ?? '',
          imageUrl: article['image'] ?? '/placeholder.svg?height=200&width=300',
          source: article['source'] ?? 'Finnhub',
          publishedAt: DateTime.fromMillisecondsSinceEpoch((article['datetime'] ?? 0) * 1000),
        )).toList();
      }
    } catch (e) {
      print('Error fetching Finnhub news: $e');
    }

    // Fallback to mock news data
    return _getMockNews();
  }

  // Helper methods
  // Enhanced mock data with more realistic price movements
  static double _getMockPrice(String symbol) {
    final now = DateTime.now();
    final seed = symbol.hashCode + now.hour + now.minute ~/ 5;
    final seededRandom = Random(seed);
    final double basePrice = _getBasePriceForSymbol(symbol);
    final variation = (seededRandom.nextDouble() - 0.5) * 0.03;
    return double.parse((basePrice * (1 + variation)).toStringAsFixed(2));
  }

  static List<Map<String, dynamic>> _getMockSearchResults(String query) {
    final allAssets = [
      {'symbol': 'AAPL', 'name': 'Apple Inc.', 'type': 'stock', 'market': 'NASDAQ'},
      {'symbol': 'GOOGL', 'name': 'Alphabet Inc.', 'type': 'stock', 'market': 'NASDAQ'},
      {'symbol': 'MSFT', 'name': 'Microsoft Corporation', 'type': 'stock', 'market': 'NASDAQ'},
      {'symbol': 'AMZN', 'name': 'Amazon.com Inc.', 'type': 'stock', 'market': 'NASDAQ'},
      {'symbol': 'TSLA', 'name': 'Tesla Inc.', 'type': 'stock', 'market': 'NASDAQ'},
      {'symbol': 'NVDA', 'name': 'NVIDIA Corporation', 'type': 'stock', 'market': 'NASDAQ'},
      {'symbol': 'META', 'name': 'Meta Platforms Inc.', 'type': 'stock', 'market': 'NASDAQ'},
      {'symbol': 'RELIANCE', 'name': 'Reliance Industries Ltd.', 'type': 'stock', 'market': 'NSE'},
      {'symbol': 'TCS', 'name': 'Tata Consultancy Services Ltd.', 'type': 'stock', 'market': 'NSE'},
      {'symbol': 'HDFCBANK', 'name': 'HDFC Bank Ltd.', 'type': 'stock', 'market': 'NSE'},
      {'symbol': 'INFY', 'name': 'Infosys Ltd.', 'type': 'stock', 'market': 'NSE'},
    ];
    final queryLower = query.toLowerCase();
    return allAssets.where((asset) =>
    asset['symbol']!.toLowerCase().contains(queryLower) ||
        asset['name']!.toLowerCase().contains(queryLower)
    ).toList();
  }

  static double _getBasePriceForSymbol(String symbol) {
    final prices = {
      'AAPL': 185.0, 'GOOGL': 145.0, 'MSFT': 385.0, 'AMZN': 155.0, 'TSLA': 255.0,
      'NVDA': 850.0, 'META': 325.0, 'NFLX': 455.0, 'JPM': 155.0, 'V': 255.0,
      'SPY': 455.0, 'QQQ': 385.0, 'VTI': 225.0, 'IWM': 205.0,
    };
    return prices[symbol] ?? 100.0;
  }

  static List<NewsArticle> _getMockNews() {
    final now = DateTime.now();
    return [
      NewsArticle(
        id: '1',
        title: 'Global Markets Show Resilience Amid Economic Uncertainty',
        description: 'Major indices maintain stability as investors adapt to changing economic conditions.',
        url: 'https://example.com/news/1',
        imageUrl: '/placeholder.svg?height=200&width=300',
        source: 'Financial Times',
        publishedAt: now.subtract(const Duration(hours: 1)),
      ),
      NewsArticle(
        id: '2',
        title: 'Cryptocurrency Market Sees Renewed Interest from Institutions',
        description: 'Digital assets gain traction as more institutional investors enter the space.',
        url: 'https://example.com/news/2',
        imageUrl: '/placeholder.svg?height=200&width=300',
        source: 'CoinDesk',
        publishedAt: now.subtract(const Duration(hours: 3)),
      ),
      NewsArticle(
        id: '3',
        title: 'Tech Sector Innovation Drives Market Optimism',
        description: 'Technology companies continue to lead market growth with breakthrough innovations.',
        url: 'https://example.com/news/3',
        imageUrl: '/placeholder.svg?height=200&width=300',
        source: 'TechCrunch',
        publishedAt: now.subtract(const Duration(hours: 5)),
      ),
    ];
  }

  // Dispose resources
  static void dispose() {
    _priceUpdateTimer?.cancel();
    for (final controller in _priceStreams.values) {
      controller.close();
    }
    _priceStreams.clear();
    _lastPrices.clear();
    _lastApiCall.clear();
    _failureCount.clear();
  }

  // Get market status
  static Map<String, dynamic> getMarketStatus() {
    final now = DateTime.now();
    final hour = now.hour;
    return {
      'isOpen': hour >= 9 && hour < 16,
      'nextOpen': hour >= 16 ? 'Tomorrow 9:00 AM' : 'Market is open',
      'timezone': 'EST',
    };
  }

  // Get trending assets with real-time data
  static Future<List<Map<String, dynamic>>> getTrendingAssets() async {
    try {
      // Try to get real trending data from Finnhub
      final response = await _makeFinnhubApiRequest('/stock/market-movers?type=active');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is List && data.isNotEmpty) {
          return data.take(5).map((item) => {
            'symbol': item['symbol'] ?? '',
            'name': item['description'] ?? item['symbol'] ?? '',
            'change': '${item['change'] ?? 0 > 0 ? '+' : ''}${(item['change'] ?? 0).toStringAsFixed(2)}%',
          }).toList();
        }
      }
    } catch (e) {
      print('Error fetching trending assets: $e');
    }

    // Fallback to mock trending data
    return [
      {'symbol': 'NVDA', 'name': 'NVIDIA Corporation', 'change': '+5.2%'},
      {'symbol': 'TSLA', 'name': 'Tesla Inc.', 'change': '+2.1%'},
      {'symbol': 'AAPL', 'name': 'Apple Inc.', 'change': '+1.4%'},
      {'symbol': 'MSFT', 'name': 'Microsoft Corporation', 'change': '+1.2%'},
      {'symbol': 'AMZN', 'name': 'Amazon.com Inc.', 'change': '+0.9%'},
    ];
  }
}
