import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/notification_provider.dart';

class TestNotificationButton extends StatelessWidget {
  const TestNotificationButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationProvider>(
      builder: (context, notificationProvider, child) {
        return Column(
          children: [
            // Test notification button
            ElevatedButton.icon(
              onPressed: () async {
                await notificationProvider.showMarketAlertNotification(
                  title: 'Test Notification',
                  message: 'This is a test notification!',
                );
              },
              icon: const Icon(Icons.notifications),
              label: const Text('Test Notification'),
            ),
            const SizedBox(height: 8),

            // Portfolio notification test
            ElevatedButton.icon(
              onPressed: () async {
                await notificationProvider.showPortfolioNotification(
                  assetName: 'AAPL',
                  changePercent: 5.23,
                  isPositive: true,
                );
              },
              icon: const Icon(Icons.trending_up),
              label: const Text('Test Portfolio Alert'),
            ),
            const SizedBox(height: 8),

            // Watchlist notification test
            ElevatedButton.icon(
              onPressed: () async {
                await notificationProvider.showWatchlistNotification(
                  assetName: 'TSLA',
                  currentPrice: 250.50,
                  targetPrice: 240.00,
                  alertType: 'above_target',
                );
              },
              icon: const Icon(Icons.watch_later),
              label: const Text('Test Watchlist Alert'),
            ),
            const SizedBox(height: 8),

            // News notification test
            ElevatedButton.icon(
              onPressed: () async {
                await notificationProvider.showNewsNotification(
                  title: 'Market Update: Tech Stocks Rally',
                  summary:
                      'Technology stocks showed strong performance today...',
                );
              },
              icon: const Icon(Icons.newspaper),
              label: const Text('Test News Alert'),
            ),
            const SizedBox(height: 16),

            // FCM Token display
            if (notificationProvider.fcmToken != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'FCM Token:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notificationProvider.fcmToken!,
                      style: const TextStyle(fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
