import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

class InAppBrowserProvider extends ChangeNotifier {
  InAppWebViewController? _webViewController;
  PullToRefreshController? _pullToRefreshController;
  String _currentUrl = "";
  double _progress = 0;
  bool _isLoading = true;
  bool _canGoBack = false;
  bool _canGoForward = false;

  // Getters
  InAppWebViewController? get webViewController => _webViewController;
  PullToRefreshController? get pullToRefreshController => _pullToRefreshController;
  String get currentUrl => _currentUrl;
  double get progress => _progress;
  bool get isLoading => _isLoading;
  bool get canGoBack => _canGoBack;
  bool get canGoForward => _canGoForward;

  // Initialize pull to refresh controller
  void initializePullToRefresh(BuildContext context) {
    _pullToRefreshController = PullToRefreshController(
      settings: PullToRefreshSettings(
        color: Theme.of(context).colorScheme.primary,
      ),
      onRefresh: () async {
        if (_webViewController != null) {
          await _webViewController!.reload();
        }
      },
    );
    notifyListeners();
  }

  // Set web view controller
  void setWebViewController(InAppWebViewController controller) {
    _webViewController = controller;
    notifyListeners();
  }

  // Update loading state
  void setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  // Update progress
  void setProgress(double progress) {
    _progress = progress;
    if (progress == 100) {
      _pullToRefreshController?.endRefreshing();
      _isLoading = false;
    }
    notifyListeners();
  }

  // Update current URL
  void setCurrentUrl(String url) {
    _currentUrl = url;
    _updateNavigationButtons();
    notifyListeners();
  }

  // Update navigation buttons state
  void _updateNavigationButtons() async {
    if (_webViewController != null) {
      _canGoBack = await _webViewController!.canGoBack();
      _canGoForward = await _webViewController!.canGoForward();
      notifyListeners();
    }
  }

  // Navigation methods
  Future<void> goBack() async {
    if (_webViewController != null && _canGoBack) {
      await _webViewController!.goBack();
    }
  }

  Future<void> goForward() async {
    if (_webViewController != null && _canGoForward) {
      await _webViewController!.goForward();
    }
  }

  Future<void> refresh() async {
    if (_webViewController != null) {
      await _webViewController!.reload();
    }
  }

  Future<void> openInExternalBrowser() async {
    if (_currentUrl.isNotEmpty) {
      await InAppBrowser.openWithSystemBrowser(
        url: WebUri(_currentUrl),
      );
    }
  }

  // Handle load start
  void onLoadStart(String url) {
    setCurrentUrl(url);
    setLoading(true);
  }

  // Handle load stop
  void onLoadStop(String url) {
    _pullToRefreshController?.endRefreshing();
    setCurrentUrl(url);
    setLoading(false);
  }

  // Handle error
  void onError() {
    _pullToRefreshController?.endRefreshing();
    setLoading(false);
  }

  @override
  void dispose() {
    _webViewController = null;
    _pullToRefreshController = null;
    super.dispose();
  }
}
