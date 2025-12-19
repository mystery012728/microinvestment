import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../widgets/AddWatchlists/add_watchlist_dialog.dart';
import '../../widgets/WatchlistItems/watchlist_item_card.dart';
import 'watchlist_item.dart';
import 'watchlist_provider.dart';

class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        title: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 12.w),
            child: Text(
              'Watchlist',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 20.sp,
              ),
            ),
          ),
        ),
        actions: [
          Container(
            margin: EdgeInsets.only(right: 8.w),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: IconButton(
              icon: Icon(Icons.refresh_rounded, size: 24.sp),
              onPressed: () => context.read<WatchlistProvider>().refreshWatchlist(),
            ),
          ),
          Container(
            margin: EdgeInsets.only(right: 16.w),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: IconButton(
              icon: Icon(Icons.add_rounded, size: 24.sp),
              color: Theme.of(context).colorScheme.onPrimary,
              onPressed: () => _showAddWatchlistDialog(context),
            ),
          ),
        ],
      ),
      body: Consumer<WatchlistProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading && provider.items.isEmpty) {
            return Center(
              child: SizedBox(
                width: 48.r,
                height: 48.r,
                child: const CircularProgressIndicator(),
              ),
            );
          }

          if (provider.items.isEmpty) {
            return _buildEmptyState(context);
          }

          return ListView.builder(
            padding: EdgeInsets.all(20.r),
            itemCount: provider.items.length,
            itemBuilder: (context, index) {
              final item = provider.items[index];
              return TweenAnimationBuilder(
                duration: Duration(milliseconds: (300 + (index * 50)).toInt()),
                tween: Tween(begin: 0.0, end: 1.0),
                builder: (context, value, child) => Transform.translate(
                  offset: Offset(0, 30.h * (1 - value)),
                  child: Opacity(opacity: value, child: child),
                ),
                child: Container(
                  margin: EdgeInsets.only(bottom: 16.h),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16.r),
                    boxShadow: [
                      BoxShadow(
                        color: Theme.of(context).shadowColor.withOpacity(0.1),
                        blurRadius: 8.r,
                        offset: Offset(0, 2.h),
                      ),
                    ],
                  ),
                  child: WatchlistItemCard(
                    item: item,
                    onSetAlert: (alertPrice, enabled) =>
                        provider.setPriceAlert(item.id, alertPrice, enabled),
                    onRemove: () => _showRemoveDialog(context, item, provider),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) => Center(
    child: Container(
      padding: EdgeInsets.all(40.r),
      margin: EdgeInsets.all(20.r),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
            Theme.of(context).colorScheme.secondaryContainer.withOpacity(0.3),
          ],
        ),
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.all(20.r),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Icon(
              Icons.visibility_outlined,
              size: 48.sp,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            'No Assets in Watchlist',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 20.sp,
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            'Add assets to track their prices and set alerts',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              fontSize: 14.sp,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 32.h),
          FilledButton.icon(
            onPressed: () => _showAddWatchlistDialog(context),
            icon: Icon(Icons.add_rounded, size: 20.sp),
            label: Text('Add to Watchlist', style: TextStyle(fontSize: 14.sp)),
            style: FilledButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.r),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  void _showAddWatchlistDialog(BuildContext context) {
    showDialog(context: context, builder: (_) => const AddWatchlistDialog());
  }

  void _showRemoveDialog(BuildContext context, WatchlistItem item, WatchlistProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: Text('Remove from Watchlist', style: TextStyle(fontSize: 18.sp)),
        content: Text(
          'Remove ${item.name} from your watchlist?',
          style: TextStyle(fontSize: 14.sp),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(fontSize: 14.sp)),
          ),
          FilledButton(
            onPressed: () {
              provider.removeFromWatchlist(item.id);
              Navigator.pop(context);
            },
            child: Text('Remove', style: TextStyle(fontSize: 14.sp)),
          ),
        ],
      ),
    );
  }
}
