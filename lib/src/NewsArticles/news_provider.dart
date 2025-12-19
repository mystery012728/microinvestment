import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'news_article.dart';

class NewsProvider with ChangeNotifier {
  static const String _newsApiKey = '86cf54b70f4341219a3ee9a7779ae2dd';

  List<NewsArticle> _articles = [];
  bool _isLoading = false;
  String? _error;
  Timer? _refreshTimer;

  List<NewsArticle> get articles => _articles;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasArticles => _articles.isNotEmpty;

  NewsProvider() {
    loadNews();
    _startAutoRefresh();
  }

  void _startAutoRefresh() {
    _refreshTimer = Timer.periodic(
      const Duration(minutes: 5),
          (_) => loadNews(showLoader: false),
    );
  }

  Future<void> loadNews({bool showLoader = true}) async {
    if (showLoader) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }

    try {
      final response = await http.get(
        Uri.parse(
          'https://newsapi.org/v2/top-headlines?country=us&category=business&pageSize=20&apiKey=$_newsApiKey',
        ),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final articles = (data['articles'] as List)
            .map((article) => NewsArticle.fromJson(article))
            .where((article) =>
        article.title.isNotEmpty &&
            article.url.isNotEmpty
        )
            .toList();

        _articles = articles;
        _isLoading = false;
        _error = null;
        notifyListeners();
      } else {
        throw Exception('Failed to load news: ${response.statusCode}');
      }
    } catch (e) {
      _isLoading = false;
      _error = e.toString();
      notifyListeners();
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }
}
