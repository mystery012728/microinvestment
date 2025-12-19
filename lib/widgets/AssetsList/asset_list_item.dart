import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../src/Portfolio/asset.dart';
import '../../utils/theme.dart';
import '../../src/Settings/CurrencyConvertor/currency_convertor_provider.dart';

class AssetListItem extends StatelessWidget {
  final Asset asset;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const AssetListItem({
    super.key,
    required this.asset,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isPositive = asset.totalGainLoss >= 0;
    final gainLossColor = isPositive ? AppTheme.primaryGreen : AppTheme.primaryRed;
    final cc = context.watch<CurrencyConvertorProvider>();
    final buyPrice = cc.convertAmount(asset.buyPrice, CurrencyType.usd, cc.selectedCurrency);
    final totalValue = cc.convertAmount(asset.totalValue, CurrencyType.usd, cc.selectedCurrency);
    final totalGainLoss = cc.convertAmount(asset.totalGainLoss, CurrencyType.usd, cc.selectedCurrency);

    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        leading: Container(
          padding: EdgeInsets.all(8.r),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Text(
            asset.type.icon,
            style: TextStyle(fontSize: 20.sp),
          ),
        ),
        title: Text(
          asset.symbol,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15.sp,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              asset.name,
              style: TextStyle(fontSize: 13.sp),
            ),
            SizedBox(height: 4.h),
            Text(
              '${asset.quantity} shares @ ${cc.formatAmount(buyPrice)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                fontSize: 11.sp,
              ),
            ),
          ],
        ),
        trailing: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              cc.formatAmount(totalValue),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.sp,
              ),
            ),
            SizedBox(height: 2.h),
            Text(
              '${isPositive ? '+' : ''}${cc.formatAmount(totalGainLoss)}',
              style: TextStyle(
                color: gainLossColor,
                fontWeight: FontWeight.w500,
                fontSize: 9.sp,
              ),
            ),
            Text(
              '${isPositive ? '+' : ''}${asset.totalGainLossPercent.toStringAsFixed(2)}%',
              style: TextStyle(
                color: gainLossColor,
                fontWeight: FontWeight.w500,
                fontSize: 9.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
