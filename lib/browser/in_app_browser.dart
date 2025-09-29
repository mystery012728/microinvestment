import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:provider/provider.dart';
import 'in_app_browser_provider.dart';

class InAppBrowserScreen extends StatefulWidget {
  final String url;
  final String title;

  const InAppBrowserScreen({
    Key? key,
    required this.url,
    required this.title,
  }) : super(key: key);

  @override
  State<InAppBrowserScreen> createState() => _InAppBrowserScreenState();
}

class _InAppBrowserScreenState extends State<InAppBrowserScreen> {
  final GlobalKey webViewKey = GlobalKey();
  late InAppWebViewSettings settings;

  @override
  void initState() {
    super.initState();
    settings = InAppWebViewSettings(
      isInspectable: true,
      mediaPlaybackRequiresUserGesture: false,
      allowsInlineMediaPlayback: true,
      iframeAllow: "camera; microphone",
      iframeAllowFullscreen: true,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Initialize pull to refresh controller with theme context
    final provider = Provider.of<InAppBrowserProvider>(context, listen: false);
    if (provider.pullToRefreshController == null) {
      provider.initializePullToRefresh(context);
      provider.setCurrentUrl(widget.url);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<InAppBrowserProvider>(
      builder: (context, provider, child) {
        return Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                backgroundColor: Theme.of(context).colorScheme.surface,
                surfaceTintColor: Theme.of(context).colorScheme.surface,
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (provider.currentUrl.isNotEmpty)
                      Text(
                        Uri.parse(provider.currentUrl).host,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
                actions: [
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.refresh_rounded),
                      onPressed: provider.refresh,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: provider.canGoBack
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: provider.canGoBack ? provider.goBack : null,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: provider.canGoForward
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_forward_rounded),
                      onPressed: provider.canGoForward ? provider.goForward : null,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(right: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: PopupMenuButton<String>(
                      icon: Icon(
                        Icons.more_vert_rounded,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      onSelected: (String value) async {
                        switch (value) {
                          case 'share':
                          // Add share functionality here
                            _showShareDialog(context, provider.currentUrl);
                            break;
                          case 'open_external':
                            await provider.openInExternalBrowser();
                            break;
                        }
                      },
                      itemBuilder: (BuildContext context) => [
                        PopupMenuItem<String>(
                          value: 'share',
                          child: Row(
                            children: [
                              Icon(Icons.share_rounded,
                                  color: Theme.of(context).colorScheme.onSurface),
                              const SizedBox(width: 12),
                              const Text('Share'),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'open_external',
                          child: Row(
                            children: [
                              Icon(Icons.open_in_browser_rounded,
                                  color: Theme.of(context).colorScheme.onSurface),
                              const SizedBox(width: 12),
                              const Text('Open in Browser'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SliverFillRemaining(
                child: Container(
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Theme.of(context).shadowColor.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Column(
                      children: [
                        if (provider.isLoading)
                          TweenAnimationBuilder<double>(
                            duration: const Duration(milliseconds: 300),
                            tween: Tween(begin: 0.0, end: provider.progress / 100),
                            builder: (context, value, child) => LinearProgressIndicator(
                              value: value,
                              backgroundColor: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
                              valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
                              minHeight: 3,
                            ),
                          ),
                        Expanded(
                          child: InAppWebView(
                            key: webViewKey,
                            initialUrlRequest: URLRequest(url: WebUri(widget.url)),
                            initialSettings: settings,
                            pullToRefreshController: provider.pullToRefreshController,
                            onWebViewCreated: (controller) {
                              provider.setWebViewController(controller);
                            },
                            onLoadStart: (controller, url) {
                              provider.onLoadStart(url.toString());
                            },
                            onProgressChanged: (controller, progress) {
                              provider.setProgress(progress.toDouble());
                            },
                            onLoadStop: (controller, url) async {
                              provider.onLoadStop(url.toString());
                            },
                            onReceivedError: (controller, request, error) {
                              provider.onError();
                            },
                            onUpdateVisitedHistory: (controller, url, isReload) {
                              provider.setCurrentUrl(url.toString());
                            },
                            onConsoleMessage: (controller, consoleMessage) {
                              if (consoleMessage.messageLevel != ConsoleMessageLevel.LOG) {
                                print("Console message: ${consoleMessage.message}");
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showShareDialog(BuildContext context, String url) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Share Link'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Share this page with others:',
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  url,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                // Implement actual share functionality here
                // You can use share_plus package: Share.share(url);
                Navigator.of(context).pop();
              },
              child: const Text('Share'),
            ),
          ],
        );
      },
    );
  }
}
