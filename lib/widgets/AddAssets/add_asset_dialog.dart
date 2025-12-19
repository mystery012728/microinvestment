import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../authProvider/auth_provider.dart';
import '../../src/Portfolio/asset.dart';
import '../../src/Portfolio/portfolio_provider.dart';
import 'add_assets_provider.dart';
import '../../src/Settings/CurrencyConvertor/currency_convertor_provider.dart';

class AddAssetDialog extends StatefulWidget {
  const AddAssetDialog({super.key});

  @override
  State<AddAssetDialog> createState() => _AddAssetDialogState();
}

class _AddAssetDialogState extends State<AddAssetDialog> {
  final _formKey = GlobalKey<FormState>();

  void _showSnackBar(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _handleAddAsset(AddAssetsProvider provider) async {
    if (!_formKey.currentState!.validate()) return;

    try {
      final asset = await provider.addAsset();
      if (mounted) {
        await context.read<PortfolioProvider>().addAsset(asset);
        Navigator.of(context).pop(true);
        _showSnackBar('${asset.symbol} purchased successfully!', isError: false);
      }
    } catch (e) {
      _showSnackBar('Failed to purchase asset: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.read<AuthProvider>();

    return Consumer<AddAssetsProvider>(
      builder: (context, provider, child) {
        return Dialog(
          insetPadding: EdgeInsets.all(16.r),
          child: Container(
            constraints: BoxConstraints(maxHeight: 0.9.sh),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeader(),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(24.r),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildWalletBalance(provider),
                          SizedBox(height: 24.h),
                          _buildAssetTypeSelection(provider),
                          SizedBox(height: 24.h),
                          _buildSymbolSearch(provider),
                          if (provider.searchResults.isNotEmpty)
                            _buildSearchResults(provider),
                          if (provider.currentPrice != null)
                            _buildPriceDisplay(provider),
                          SizedBox(height: 24.h),
                          _buildQuantityInput(provider),
                          if (provider.currentPrice != null &&
                              provider.quantityController.text.isNotEmpty)
                            _buildTotalInvestment(provider),
                          SizedBox(height: 32.h),
                          _buildActionButtons(provider),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24.w, 20.h, 16.w, 16.h),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.add_shopping_cart,
              color: Theme.of(context).colorScheme.primary, size: 24.sp),
          SizedBox(width: 12.w),
          Text('Add Asset',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const Spacer(),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.close, size: 24.sp),
          ),
        ],
      ),
    );
  }

  Widget _buildWalletBalance(AddAssetsProvider provider) {
    final cc = context.watch<CurrencyConvertorProvider>();
    final convertedBalance = cc.convertAmount(
        provider.walletBalance, CurrencyType.usd, cc.selectedCurrency);
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Icon(Icons.account_balance_wallet,
              color: Theme.of(context).colorScheme.primary, size: 24.sp),
          SizedBox(width: 12.w),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Wallet Balance',
                  style: Theme.of(context).textTheme.bodyMedium),
              Text(cc.formatAmount(convertedBalance),
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAssetTypeSelection(AddAssetsProvider provider) {
    final availableTypes =
    AssetType.values.where((t) => t != AssetType.etf).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Asset Type',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w600)),
        SizedBox(height: 12.h),
        SegmentedButton<AssetType>(
          segments: availableTypes
              .map((type) => ButtonSegment(
            value: type,
            label: Text(type.displayName),
            icon: Text(type.icon),
          ))
              .toList(),
          selected: {provider.selectedType},
          onSelectionChanged: (Set<AssetType> selection) {
            provider.setAssetType(selection.first);
          },
        ),
      ],
    );
  }

  Widget _buildSymbolSearch(AddAssetsProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Search Asset',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w600)),
        SizedBox(height: 8.h),
        TextFormField(
          controller: provider.symbolController,
          decoration: InputDecoration(
            labelText: 'Symbol or Company Name',
            hintText: provider.getHintText(),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
            prefixIcon: Icon(Icons.search, size: 22.sp),
            suffixIcon: provider.isSearching
                ? Padding(
              padding: const EdgeInsets.all(12.0),
              child: SizedBox(
                width: 4.w,
                height: 4.h,
                child: CircularProgressIndicator(strokeWidth: 2.w),
              ),
            )
                : null,
          ),
          textCapitalization: TextCapitalization.characters,
          onChanged: (value) async {
            try {
              await provider.searchAssets(value);
            } catch (e) {
              _showSnackBar('Search failed: $e', isError: true);
            }
          },
          validator: provider.validateSymbol,
        ),
      ],
    );
  }

  Widget _buildSearchResults(AddAssetsProvider provider) {
    return Container(
      margin: EdgeInsets.only(top: 16.h),
      constraints: BoxConstraints(maxHeight: 200.h),
      decoration: BoxDecoration(
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
        ),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: provider.searchResults.length,
        itemBuilder: (context, index) {
          final result = provider.searchResults[index];
          return ListTile(
            leading: Container(
              width: 40.w,
              height: 40.h,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Center(child: Text(provider.getTypeIcon(result['type']))),
            ),
            title: Text(result['symbol']),
            subtitle: Text(result['name']),
            onTap: () async {
              try {
                await provider.selectAsset(result);
              } catch (e) {
                _showSnackBar('Failed to fetch price: $e', isError: true);
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildPriceDisplay(AddAssetsProvider provider) {
    final cc = context.watch<CurrencyConvertorProvider>();
    final convertedPrice = cc.convertAmount(
        provider.currentPrice!, CurrencyType.usd, cc.selectedCurrency);
    return Container(
      margin: EdgeInsets.only(top: 24.h),
      padding: EdgeInsets.all(20.r),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        children: [
          Icon(Icons.trending_up,
              color: Theme.of(context).colorScheme.primary, size: 24.sp),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Current Price',
                    style: Theme.of(context).textTheme.bodyMedium),
                Text(cc.formatAmount(convertedPrice),
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuantityInput(AddAssetsProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Quantity',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w600)),
        SizedBox(height: 8.h),
        TextFormField(
          controller: provider.quantityController,
          decoration: InputDecoration(
            labelText: 'Number of shares/units',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
            prefixIcon: Icon(Icons.numbers, size: 22.sp),
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))
          ],
          onChanged: (value) {
            provider.notifyListeners();
          },
          validator: provider.validateQuantity,
        ),
      ],
    );
  }

  Widget _buildTotalInvestment(AddAssetsProvider provider) {
    final cc = context.watch<CurrencyConvertorProvider>();
    final convertedTotal = cc.convertAmount(
        provider.totalInvestment, CurrencyType.usd, cc.selectedCurrency);
    return Container(
      margin: EdgeInsets.only(top: 20.h),
      padding: EdgeInsets.all(20.r),
      decoration: BoxDecoration(
        color: provider.hasInsufficientBalance
            ? Colors.red.withOpacity(0.1)
            : Theme.of(context).colorScheme.surfaceVariant,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: provider.hasInsufficientBalance
              ? Colors.red
              : Theme.of(context).colorScheme.outline.withOpacity(0.2),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total Investment:',
                  style: Theme.of(context).textTheme.bodyMedium),
              Text(cc.formatAmount(convertedTotal),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
          if (provider.hasInsufficientBalance) ...[
            SizedBox(height: 12.h),
            Row(
              children: [
                Icon(Icons.warning, color: Colors.red, size: 20.sp),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    'Insufficient balance to buy this asset',
                    style: const TextStyle(
                        color: Colors.red, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionButtons(AddAssetsProvider provider) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: provider.isLoading ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ),
        SizedBox(width: 16.w),
        Expanded(
          flex: 2,
          child: ElevatedButton.icon(
            onPressed: provider.isLoading ||
                provider.currentPrice == null ||
                provider.hasInsufficientBalance
                ? null
                : () => _handleAddAsset(provider),
            icon: provider.isLoading
                ? SizedBox(
              width: 16.w,
              height: 16.h,
              child: CircularProgressIndicator(strokeWidth: 2.w),
            )
                : const Icon(Icons.shopping_cart),
            label: Text(provider.isLoading ? 'Processing...' : 'Buy Asset'),
          ),
        ),
      ],
    );
  }
}
