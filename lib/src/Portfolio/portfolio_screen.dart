import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../authProvider/auth_provider.dart';
import '../Settings/Wallet/wallet_screen.dart';
import '../../utils/theme.dart';
import '../../widgets/AddAssets/add_asset_dialog.dart';
import '../../widgets/AssetsList/asset_list_item.dart';
import '../../widgets/Chart/portfolio_chart.dart';
import '../../widgets/PortfolioSummary/portfolio_summary_card.dart';
import '../../widgets/SellAssets/sell_asset_dialog.dart';
import 'asset.dart';
import 'portfolio_provider.dart';
import '../Settings/CurrencyConvertor/currency_convertor_provider.dart';

class PortfolioScreen extends StatefulWidget {
  const PortfolioScreen({super.key});

  @override
  State<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<PortfolioScreen> {
  double _walletBalance = 0.0;
  bool _isLoadingWallet = true;
  StreamSubscription<DocumentSnapshot>? _walletSubscription;

  @override
  void initState() {
    super.initState();
    _loadWalletBalance();
    _setupWalletListener();
  }

  @override
  void dispose() {
    _walletSubscription?.cancel();
    super.dispose();
  }

  void _setupWalletListener() {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.userUid == null) return;

    _walletSubscription = FirebaseFirestore.instance
        .collection('wallets')
        .doc(authProvider.userUid)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists && mounted) {
        setState(() {
          _walletBalance = (snapshot.data()?['balance'] ?? 0.0).toDouble();
          _isLoadingWallet = false;
        });
      } else if (mounted) {
        setState(() {
          _walletBalance = 0.0;
          _isLoadingWallet = false;
        });
      }
    });
  }

  Future<void> _loadWalletBalance() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.userUid == null) return;

    try {
      final walletDoc = await FirebaseFirestore.instance
          .collection('wallets')
          .doc(authProvider.userUid)
          .get();

      if (walletDoc.exists && mounted) {
        setState(() {
          _walletBalance = (walletDoc.data()?['balance'] ?? 0.0).toDouble();
          _isLoadingWallet = false;
        });
      } else if (mounted) {
        setState(() {
          _walletBalance = 0.0;
          _isLoadingWallet = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _walletBalance = 0.0;
          _isLoadingWallet = false;
        });
      }
    }
  }

  

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        titleSpacing: 0,
        elevation: 0,
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 22.w), // Small left padding
            child: Text(
              'Portfolio',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 20.sp,
              ),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 16.w),
            child: _buildWalletBalance(),
          ),
        ],
      ),

      body: Padding(
        padding: EdgeInsets.all(20.r),
        child: Consumer<PortfolioProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading && provider.assets.isEmpty) {
              return Center(
                child: SizedBox(
                  width: 48.r,
                  height: 48.r,
                  child: const CircularProgressIndicator(),
                ),
              );
            }

            if (provider.assets.isEmpty) {
              return _buildEmptyState(context);
            }

            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top row: Buy Asset (left) and Refresh (right)
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: () => _showAddAssetDialog(context),
                        icon: Icon(Icons.add_rounded, size: 18.sp),
                        label: Text('Buy Asset', style: TextStyle(fontSize: 14.sp)),
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: IconButton(
                          icon: Icon(Icons.refresh_rounded, size: 22.sp),
                          onPressed: provider.refreshPortfolio,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 20.h),

                  // Summary card
                  PortfolioSummaryCard(
                    totalValue: provider.totalValue,
                    totalInvested: provider.totalInvested,
                    totalGainLoss: provider.totalGainLoss,
                    totalGainLossPercent: provider.totalGainLossPercent,
                  ),

                  if (provider.assets.isNotEmpty) ...[
                    SizedBox(height: 24.h),
                    Container(
                      padding: EdgeInsets.all(24.r),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Asset Allocation',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18.sp,
                                ),
                          ),
                          SizedBox(height: 20.h),
                          PortfolioChart(assetAllocation: provider.assetAllocation),
                        ],
                      ),
                    ),
                    SizedBox(height: 24.h),
                  ],

                  // Assets list (no section title)
                  ...provider.assets.map((asset) => Container(
                        margin: EdgeInsets.only(bottom: 16.h),
                        child: AssetListItem(
                          asset: asset,
                          onTap: () => _showAssetDetails(context, asset),
                          onDelete: () => _deleteAsset(context, asset),
                        ),
                      )),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildWalletBalance() => GestureDetector(
    onTap: () => Navigator.push(
        context, MaterialPageRoute(builder: (_) => const WalletScreen())),
    child: Container(
      margin: EdgeInsets.only(left: 16.w, top: 8.h, bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
      constraints: BoxConstraints(
        maxWidth: 125.w, // Set maximum width for the capsule
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primaryContainer,
            Theme.of(context).colorScheme.secondaryContainer,
          ],
        ),
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withOpacity(0.1),
            blurRadius: 8.r,
            offset: Offset(0, 2.h),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min, // Keep capsule compact
        children: [
          Icon(
            Icons.account_balance_wallet_rounded,
            size: 18.sp,
            color: Theme.of(context).colorScheme.primary,
          ),
          SizedBox(width: 6.w),
          Flexible(
            child: _isLoadingWallet
                ? SizedBox(
              width: 20.r,
              height: 20.r,
              child: CircularProgressIndicator(
                strokeWidth: 2.w,
                valueColor: AlwaysStoppedAnimation<Color>(
                    Theme.of(context).colorScheme.primary),
              ),
            )
                : Builder(builder: (context) {
              final cc = context.watch<CurrencyConvertorProvider>();
              final converted = cc.convertAmount(
                  _walletBalance, CurrencyType.usd, cc.selectedCurrency);
              return Text(
                cc.formatAmount(converted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.sp,
                ),
              );
            }),
          ),
        ],
      ),
    ),
  );




  Widget _buildEmptyState(BuildContext context) => Center(
    child: Container(
      padding: EdgeInsets.all(40.r),
      margin: EdgeInsets.all(20.r),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
            Theme.of(context)
                .colorScheme
                .secondaryContainer
                .withOpacity(0.3),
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
              Icons.pie_chart_outline_rounded,
              size: 48.sp,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            'No Assets Yet',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 20.sp,
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            'Add your first investment to start tracking your portfolio',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withOpacity(0.7),
              fontSize: 14.sp,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 32.h),
          FilledButton.icon(
            onPressed: () => _showAddAssetDialog(context),
            icon: Icon(Icons.add_rounded, size: 20.sp),
            label: Text('Add Asset', style: TextStyle(fontSize: 14.sp)),
            style: FilledButton.styleFrom(
              padding:
              EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.r),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  void _showAddAssetDialog(BuildContext context) {
    showDialog(context: context, builder: (_) => const AddAssetDialog());
  }

  void _showAssetDetails(BuildContext context, Asset asset) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AssetDetailsSheet(asset: asset),
    );
  }

  void _deleteAsset(BuildContext context, Asset asset) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: Text('Delete Asset', style: TextStyle(fontSize: 18.sp)),
        content: Text(
          'Remove ${asset.name} from your portfolio?',
          style: TextStyle(fontSize: 14.sp),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(fontSize: 14.sp)),
          ),
          FilledButton(
            onPressed: () {
              context.read<PortfolioProvider>().removeAsset(asset.id);
              Navigator.pop(context);
            },
            child: Text('Delete', style: TextStyle(fontSize: 14.sp)),
          ),
        ],
      ),
    );
  }
}

class _AssetDetailsSheet extends StatelessWidget {
  final Asset asset;

  const _AssetDetailsSheet({required this.asset});

  String _formatCurrency(BuildContext context, double amount) {
    final cc = context.watch<CurrencyConvertorProvider>();
    final converted = cc.convertAmount(amount, CurrencyType.usd, cc.selectedCurrency);

    // For compact format (M, k)
    if (converted >= 1000000) {
      double value = converted / 1000000;
      return '${cc.formatAmount(value).replaceAll(RegExp(r'\.0+$'), '')}M';
    } else if (converted >= 1000) {
      double value = converted / 1000;
      return '${cc.formatAmount(value).replaceAll(RegExp(r'\.0+$'), '')}k';
    } else {
      return cc.formatAmount(converted);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      minChildSize: 0.6,
      builder: (context, scrollController) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        child: Column(
          children: [
            Container(
              margin: EdgeInsets.symmetric(vertical: 12.h),
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color:
                Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            _buildHeader(context),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: EdgeInsets.all(20.r),
                children: [
                  _buildDetailCard(
                      context,
                      'Current Value',
                      _formatCurrency(context, asset.totalValue),
                      asset.totalGainLoss >= 0
                          ? AppTheme.primaryGreen
                          : AppTheme.primaryRed),
                  SizedBox(height: 16.h),
                  _buildDetailCard(
                      context,
                      'Total Invested',
                      _formatCurrency(context, asset.totalInvested),
                      Theme.of(context).colorScheme.onSurface),
                  SizedBox(height: 16.h),
                  _buildDetailCard(
                      context,
                      'Gain/Loss',
                      '${asset.totalGainLoss >= 0 ? '+' : ''}${_formatCurrency(context, asset.totalGainLoss)} (${asset.totalGainLossPercent.toStringAsFixed(2)}%)',
                      asset.totalGainLoss >= 0
                          ? AppTheme.primaryGreen
                          : AppTheme.primaryRed),
                  SizedBox(height: 24.h),
                  _buildHoldingsCard(context),
                  SizedBox(height: 24.h),
                  _buildActionButtons(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) => Padding(
    padding: EdgeInsets.all(20.r),
    child: Row(
      children: [
        Container(
          padding: EdgeInsets.all(16.r),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Theme.of(context).colorScheme.primaryContainer,
                Theme.of(context).colorScheme.secondaryContainer,
              ],
            ),
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: Text(
            asset.type.icon,
            style: TextStyle(fontSize: 28.sp),
          ),
        ),
        SizedBox(width: 16.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                asset.symbol,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 20.sp,
                ),
              ),
              Text(
                asset.name,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withOpacity(0.7),
                  fontSize: 14.sp,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buildHoldingsCard(BuildContext context) => Container(
    padding: EdgeInsets.all(20.r),
    decoration: BoxDecoration(
      color:
      Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
      borderRadius: BorderRadius.circular(16.r),
      border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.1)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Holdings',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 16.sp,
          ),
        ),
        SizedBox(height: 16.h),
        ...([
          ('Quantity', '${asset.quantity}'),
          ('Buy Price', _formatCurrency(context, asset.buyPrice)),
          ('Current Price', _formatCurrency(context, asset.currentPrice)),
          ('Purchase Date', _formatDate(asset.purchaseDate)),
        ].map((item) => _buildInfoRow(context, item.$1, item.$2))),
      ],
    ),
  );

  Widget _buildActionButtons(BuildContext context) => Row(
    children: [
      Expanded(
        child: FilledButton.icon(
          onPressed: () {
            Navigator.pop(context);
            showDialog(
                context: context,
                builder: (_) => SellAssetDialog(asset: asset));
          },
          icon: Icon(Icons.trending_down_rounded, size: 18.sp),
          label: Text('Sell', style: TextStyle(fontSize: 14.sp)),
          style: FilledButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
            padding: EdgeInsets.symmetric(vertical: 16.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
            ),
          ),
        ),
      ),
      SizedBox(width: 16.w),
      Expanded(
        child: OutlinedButton.icon(
          onPressed: () {
            Navigator.pop(context);
            showDialog(
                context: context, builder: (_) => const AddAssetDialog());
          },
          icon: Icon(Icons.add_rounded, size: 18.sp),
          label: Text('Buy More', style: TextStyle(fontSize: 14.sp)),
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.symmetric(vertical: 16.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _buildDetailCard(
      BuildContext context, String title, String value, Color color) =>
      Container(
        padding: EdgeInsets.all(20.r),
        decoration: BoxDecoration(
          color:
          Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
              color: Theme.of(context).colorScheme.outline.withOpacity(0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withOpacity(0.7),
                fontSize: 13.sp,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 18.sp,
              ),
            ),
          ],
        ),
      );

  Widget _buildInfoRow(BuildContext context, String label, String value) =>
      Padding(
        padding: EdgeInsets.symmetric(vertical: 6.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withOpacity(0.7),
                fontSize: 13.sp,
              ),
            ),
            Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 13.sp,
              ),
            ),
          ],
        ),
      );

  String _formatDate(DateTime date) => '${date.day}/${date.month}/${date.year}';
}
