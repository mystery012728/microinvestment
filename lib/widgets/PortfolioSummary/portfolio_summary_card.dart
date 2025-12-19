import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../utils/theme.dart';
import '../../src/Settings/CurrencyConvertor/currency_convertor_provider.dart';

class PortfolioSummaryCard extends StatelessWidget {
  final double totalValue;
  final double totalInvested;
  final double totalGainLoss;
  final double totalGainLossPercent;

  const PortfolioSummaryCard({
    super.key,
    required this.totalValue,
    required this.totalInvested,
    required this.totalGainLoss,
    required this.totalGainLossPercent,
  });

  @override
  Widget build(BuildContext context) {
    final isPositive = totalGainLoss >= 0;
    final gainLossColor = isPositive ? AppTheme.primaryGreen : AppTheme.primaryRed;
    final cc = context.watch<CurrencyConvertorProvider>();
    final vTotal = cc.convertAmount(totalValue, CurrencyType.usd, cc.selectedCurrency);
    final vInvested = cc.convertAmount(totalInvested, CurrencyType.usd, cc.selectedCurrency);
    final vGainLoss = cc.convertAmount(totalGainLoss, CurrencyType.usd, cc.selectedCurrency);

    return Card(
      child: Padding(
        padding: EdgeInsets.all(20.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total Portfolio Value',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              cc.formatAmount(vTotal),
              style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 16.h),

            Row(
              children: [
                Expanded(
                  child: _buildMetric(
                    context,
                    'Invested',
                    cc.formatAmount(vInvested),
                    Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: _buildMetric(
                    context,
                    'Gain/Loss',
                    '${isPositive ? '+' : ''}${cc.formatAmount(vGainLoss)} (${totalGainLossPercent.toStringAsFixed(2)}%)',
                    gainLossColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetric(BuildContext context, String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
