import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../authProvider/auth_provider.dart';
import '../../src/Portfolio/asset.dart';
import '../../src/Portfolio/portfolio_provider.dart';
import 'sell_assets_provider.dart';
import '../../src/Settings/CurrencyConvertor/currency_convertor_provider.dart';

class SellAssetDialog extends StatefulWidget {
  final Asset asset;
  const SellAssetDialog({super.key, required this.asset});

  @override
  State<SellAssetDialog> createState() => _SellAssetDialogState();
}

class _SellAssetDialogState extends State<SellAssetDialog> {
  final _formKey = GlobalKey<FormState>();

  void _showSnackBar(String message, {required bool isError, VoidCallback? onAction}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        action: onAction != null
            ? SnackBarAction(
          label: 'View Wallet',
          onPressed: onAction,
        )
            : null,
      ),
    );
  }

  Future<void> _handleSellAsset(SellAssetsProvider provider) async {
    if (!_formKey.currentState!.validate()) return;

    final result = await provider.sellAsset();

    if (mounted) {
      if (result['success']) {
        await context.read<PortfolioProvider>().sellAsset(
          widget.asset.id,
          result['quantityToSell'],
          result['currentPrice'],
        );
        Navigator.of(context).pop(true);
        final cc = context.read<CurrencyConvertorProvider>();
        final saleConverted = cc.convertAmount(
            result['saleAmount'] as double, CurrencyType.usd, cc.selectedCurrency);
        _showSnackBar(
          'Sold ${result['quantityToSell']} shares of ${widget.asset.symbol} for ${cc.formatAmount(saleConverted)}',
          isError: false,
          onAction: () => Navigator.of(context).pushNamed('/wallet'),
        );
      } else {
        _showSnackBar('Failed to sell asset: ${result['message']}', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.read<AuthProvider>();

    return ChangeNotifierProvider(
      create: (_) => SellAssetsProvider(
        asset: widget.asset,
        userUid: authProvider.userUid,
      ),
      child: Consumer<SellAssetsProvider>(
        builder: (context, provider, child) {
          return Dialog(
            child: Container(
              constraints: BoxConstraints(maxWidth: 500.w, maxHeight: 700.h),
              child: Padding(
                padding: EdgeInsets.all(24.r),
                child: Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(),
                        SizedBox(height: 24.h),
                        _buildWalletBalance(provider),
                        SizedBox(height: 16.h),
                        _buildHoldingsInfo(provider),
                        SizedBox(height: 16.h),
                        _buildSellAllCheckbox(provider),
                        SizedBox(height: 8.h),
                        _buildQuantityInput(provider),
                        if (provider.currentPrice != null &&
                            provider.quantityController.text.isNotEmpty)
                          _buildSaleDetails(provider),
                        SizedBox(height: 24.h),
                        _buildActionButtons(provider),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(8.r),
          decoration: BoxDecoration(
            color: Colors.red.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Icon(Icons.trending_down, color: Colors.red, size: 24.sp),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sell ${widget.asset.symbol}',
                  style: Theme.of(context).textTheme.headlineSmall),
              Text(widget.asset.name,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.7),
                  )),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWalletBalance(SellAssetsProvider provider) {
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

  Widget _buildHoldingsInfo(SellAssetsProvider provider) {
    final cc = context.watch<CurrencyConvertorProvider>();
    final convertedPrice = cc.convertAmount(
        provider.currentPrice ?? 0, CurrencyType.usd, cc.selectedCurrency);
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceVariant,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Current Holdings:',
                  style: Theme.of(context).textTheme.titleMedium),
              Text('${widget.asset.quantity} shares',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
          SizedBox(height: 8.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Current Price:',
                  style: Theme.of(context).textTheme.bodyMedium),
              Text(
                cc.formatAmount(convertedPrice),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSellAllCheckbox(SellAssetsProvider provider) {
    return CheckboxListTile(
      title: const Text('Sell All Holdings'),
      value: provider.sellAll,
      onChanged: (value) => provider.toggleSellAll(),
      contentPadding: EdgeInsets.zero,
    );
  }

  Widget _buildQuantityInput(SellAssetsProvider provider) {
    return TextFormField(
      controller: provider.quantityController,
      decoration: InputDecoration(
        labelText: 'Quantity to Sell',
        hintText: 'Enter number of shares to sell',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
        prefixIcon: Icon(Icons.remove_circle_outline, size: 22.sp),
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
      ],
      enabled: !provider.sellAll,
      onChanged: provider.updateQuantity,
      validator: provider.validateQuantity,
    );
  }

  Widget _buildSaleDetails(SellAssetsProvider provider) {
    final cc = context.watch<CurrencyConvertorProvider>();
    final saleConverted = cc.convertAmount(
        provider.saleAmount, CurrencyType.usd, cc.selectedCurrency);
    final profitLossConverted = cc.convertAmount(
        provider.profitLoss, CurrencyType.usd, cc.selectedCurrency);
    final newBalanceConverted = cc.convertAmount(
        provider.newWalletBalance, CurrencyType.usd, cc.selectedCurrency);
    return Container(
      margin: EdgeInsets.only(top: 16.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Sale Amount:',
                  style: Theme.of(context).textTheme.titleMedium),
              Text(cc.formatAmount(saleConverted),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  )),
            ],
          ),
          SizedBox(height: 8.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Profit/Loss:',
                  style: Theme.of(context).textTheme.bodyMedium),
              Text(
                '${provider.profitLoss >= 0 ? '+' : ''}${cc.formatAmount(profitLossConverted)}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: provider.profitLoss >= 0 ? Colors.green : Colors.red,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('New Wallet Balance:',
                  style: Theme.of(context).textTheme.bodyMedium),
              Text(
                cc.formatAmount(newBalanceConverted),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: Colors.green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(SellAssetsProvider provider) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: provider.isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        SizedBox(width: 8.w),
        ElevatedButton.icon(
          onPressed: provider.isLoading || provider.currentPrice == null
              ? null
              : () => _handleSellAsset(provider),
          icon: provider.isLoading
              ? SizedBox(
            width: 16.w,
            height: 16.h,
            child: CircularProgressIndicator(strokeWidth: 2.w),
          )
              : const Icon(Icons.sell),
          label: const Text('Sell Asset'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
