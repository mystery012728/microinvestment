import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'add_watchlist_provider.dart';
import '../../src/Settings/CurrencyConvertor/currency_convertor_provider.dart';

class AddWatchlistDialog extends StatelessWidget {
  const AddWatchlistDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return const _DialogContent();
  }
}

class _DialogContent extends StatelessWidget {
  const _DialogContent();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: EdgeInsets.all(12.r),
      child: Container(
        width: double.infinity,
        height: 0.85.sh,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16.r),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Theme.of(context).colorScheme.surface,
              Theme.of(context).colorScheme.surface.withOpacity(0.8),
            ],
          ),
        ),
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(child: _buildContent(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final provider = context.watch<AddWatchlistProvider>();
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16.r),
          topRight: Radius.circular(16.r),
        ),
        color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(6.r),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(Icons.visibility, color: Theme.of(context).colorScheme.onPrimary, size: 20.sp),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Add to Watchlist', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold, fontSize: 16.sp)),
                    Text('Track your favorite assets', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11.sp, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7))),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, size: 20.sp),
                style: IconButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface, padding: EdgeInsets.all(6.r)),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          _buildSearchBar(context, provider),
          SizedBox(height: 10.h),
          _buildAssetTypeFilter(context, provider),
        ],
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context, AddWatchlistProvider provider) {
    return TextFormField(
      controller: provider.searchController,
      style: TextStyle(fontSize: 12.sp),
      decoration: InputDecoration(
        hintText: 'Search assets (e.g., AAPL, Bitcoin)',
        hintStyle: TextStyle(fontSize: 12.sp),
        prefixIcon: Icon(Icons.search, size: 20.sp),
        suffixIcon: provider.isSearching ? SizedBox(width: 18.w, height: 18.h, child: Padding(padding: EdgeInsets.all(10.r), child: CircularProgressIndicator(strokeWidth: 2.w))) : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10.r)),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      ),
      onChanged: (value) {
        if (value.length >= 2) {
          provider.searchAssets(value);
        } else {
          provider.clearResults();
        }
      },
    );
  }

  Widget _buildAssetTypeFilter(BuildContext context, AddWatchlistProvider provider) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: provider.assetTypes.map((type) {
          final isSelected = provider.selectedType == type['value'];
          return Padding(
            padding: EdgeInsets.only(right: 6.w),
            child: FilterChip(
              label: Text(type['label']!, style: TextStyle(fontSize: 11.sp)),
              selected: isSelected,
              onSelected: (_) => provider.updateSelectedType(type['value']!),
              backgroundColor: Theme.of(context).colorScheme.surface,
              selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
              labelStyle: TextStyle(color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 11.sp),
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final provider = context.watch<AddWatchlistProvider>();
    return Padding(
      padding: EdgeInsets.all(14.r),
      child: Column(
        children: [
          if (provider.error != null) _buildErrorMessage(context, provider.error!),
          Expanded(
            child: provider.searchResults.isNotEmpty
                ? ListView.builder(
              itemCount: provider.searchResults.length,
              itemBuilder: (context, index) => _buildAssetTile(context, provider.searchResults[index], provider),
            )
                : provider.searchController.text.isEmpty
                ? SingleChildScrollView(child: _buildSearchSuggestions(context, provider))
                : _buildNoResultsMessage(context),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorMessage(BuildContext context, String errorMsg) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(10.r),
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.error.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: Theme.of(context).colorScheme.error.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error, size: 16.sp),
          SizedBox(width: 6.w),
          Expanded(child: Text(errorMsg, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 11.sp))),
        ],
      ),
    );
  }

  Widget _buildSearchSuggestions(BuildContext context, AddWatchlistProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Popular Assets', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, fontSize: 12.sp, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7))),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 6.w,
          runSpacing: 6.h,
          children: provider.popularSuggestions.map((suggestion) {
            return ActionChip(
              label: Text(suggestion['symbol']!, style: TextStyle(fontSize: 11.sp)),
              onPressed: () {
                provider.searchController.text = suggestion['symbol']!;
                provider.searchAssets(suggestion['symbol']!);
              },
              backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              labelStyle: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 11.sp),
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildAssetTile(BuildContext context, Map<String, dynamic> asset, AddWatchlistProvider provider) {
    final symbol = asset['symbol'] as String;
    final price = provider.cachedPrices[symbol];
    final cc = context.watch<CurrencyConvertorProvider>();
    final convertedPrice = price == null ? null : cc.convertAmount(price, CurrencyType.usd, cc.selectedCurrency);

    return Card(
      margin: EdgeInsets.only(bottom: 6.h),
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
        leading: CircleAvatar(
          radius: 18.r,
          backgroundColor: _getAssetColor(asset['type']).withOpacity(0.2),
          child: Text(symbol.substring(0, 2), style: TextStyle(color: _getAssetColor(asset['type']), fontWeight: FontWeight.bold, fontSize: 10.sp)),
        ),
        title: Row(
          children: [
            Expanded(child: Text(symbol, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.sp))),
            if (price != null) Text(cc.formatAmount(convertedPrice!), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.sp, color: Theme.of(context).colorScheme.primary)),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(asset['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.sp)),
            SizedBox(height: 3.h),
            Row(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 2.h),
                  decoration: BoxDecoration(color: _getAssetColor(asset['type']).withOpacity(0.2), borderRadius: BorderRadius.circular(3.r)),
                  child: Text((asset['type'] as String).toUpperCase(), style: TextStyle(fontSize: 9.sp, color: _getAssetColor(asset['type']), fontWeight: FontWeight.bold)),
                ),
                SizedBox(width: 6.w),
                Text(asset['market'] as String, style: TextStyle(fontSize: 10.sp, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
              ],
            ),
          ],
        ),
        trailing: provider.isLoading
            ? SizedBox(width: 18.w, height: 18.h, child: CircularProgressIndicator(strokeWidth: 2.w))
            : IconButton(
          icon: Icon(Icons.add_circle_outline, size: 20.sp),
          onPressed: () async {
            final success = await provider.addToWatchlist(asset);
            if (success && context.mounted) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${asset['symbol']} added to watchlist', style: TextStyle(fontSize: 12.sp)),
                  backgroundColor: Colors.green,
                  action: SnackBarAction(label: 'View', textColor: Colors.white, onPressed: () {}),
                ),
              );
            }
          },
          color: Theme.of(context).colorScheme.primary,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ),
    );
  }

  Widget _buildNoResultsMessage(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 48.sp, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3)),
          SizedBox(height: 12.h),
          Text('No assets found', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13.sp, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
          SizedBox(height: 6.h),
          Text('Try searching with different keywords', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11.sp, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
        ],
      ),
    );
  }

  Color _getAssetColor(String? type) {
    switch (type) {
      case 'crypto':
        return Colors.orange;
      case 'etf':
        return Colors.purple;
      case 'stock':
      default:
        return Colors.blue;
    }
  }
}
