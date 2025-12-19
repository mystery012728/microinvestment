import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';
import '../../src/Settings/CurrencyConvertor/currency_convertor_provider.dart';

class PortfolioChart extends StatefulWidget {
  final Map<String, double> assetAllocation;

  const PortfolioChart({
    super.key,
    required this.assetAllocation,
  });

  @override
  State<PortfolioChart> createState() => _PortfolioChartState();
}

class _PortfolioChartState extends State<PortfolioChart> {
  int touchedIndex = -1;
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    if (widget.assetAllocation.isEmpty) {
      return Center(
        child: Text(
          'No data available',
          style: TextStyle(fontSize: 14.sp),
        ),
      );
    }

    // Separate assets by type
    double cryptoTotal = 0;
    double stocksTotal = 0;

    widget.assetAllocation.forEach((key, value) {
      // Determine if it's crypto or stock based on asset name or type
      // You might want to pass asset types explicitly in your data
      if (key.contains('BTC') || key.contains('ETH') || key.contains('Crypto')) {
        cryptoTotal += value;
      } else {
        stocksTotal += value;
      }
    });

    final total = widget.assetAllocation.values.fold(0.0, (sum, value) => sum + value);

    return Column(
      children: [
        // Crypto & Stocks Cards
        Row(
          children: [
            Expanded(
              child: _buildAssetTypeCard(
                'Crypto',
                cryptoTotal,
                total,
                const Color(0xFFFF6384),
                Icons.currency_bitcoin,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _buildAssetTypeCard(
                'Stocks',
                stocksTotal,
                total,
                const Color(0xFF6C63FF),
                Icons.show_chart,
              ),
            ),
          ],
        ),
        SizedBox(height: 16.h),

        // Expandable Chart Section
        GestureDetector(
          onTap: () {
            setState(() {
              _isExpanded = !_isExpanded;
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(
                color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
                width: 1.w,
              ),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).shadowColor.withOpacity(0.1),
                  blurRadius: 8.r,
                  offset: Offset(0, 2.h),
                ),
              ],
            ),
            child: Column(
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Asset Allocation',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 16.sp,
                      ),
                    ),
                    AnimatedRotation(
                      duration: const Duration(milliseconds: 300),
                      turns: _isExpanded ? 0.5 : 0,
                      child: Icon(
                        Icons.expand_more,
                        size: 24.sp,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),

                // Animated Chart Content
                AnimatedCrossFade(
                  firstChild: SizedBox.shrink(),
                  secondChild: Column(
                    children: [
                      SizedBox(height: 16.h),
                      SizedBox(
                        height: 280.h,
                        child: _buildStackedBarChart(context, total),
                      ),
                      SizedBox(height: 16.h),
                      // _buildLegend(context, total),
                    ],
                  ),
                  crossFadeState: _isExpanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 300),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAssetTypeCard(
      String title,
      double value,
      double total,
      Color color,
      IconData icon,
      ) {
    final percentage = total > 0 ? (value / total) * 100 : 0.0;
    final cc = context.watch<CurrencyConvertorProvider>();
    final convertedValue = cc.convertAmount(value, CurrencyType.usd, cc.selectedCurrency);

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: color.withOpacity(0.3),
          width: 1.w,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.r),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Icon(icon, color: color, size: 20.sp),
              ),
              Spacer(),
              Text(
                '${percentage.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Text(
            title,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            cc.formatAmount(convertedValue),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStackedBarChart(BuildContext context, double total) {
    final colors = [
      const Color(0xFF6C45),
      const Color(0xFF00D4FF),
      const Color(0xFFFF6384),
      const Color(0xFFFFCE56),
      const Color(0xFF4BC0C0),
      const Color(0xFF9966FF),
      const Color(0xFFFF9F40),
      const Color(0xFFFF6B9D),
      const Color(0xFF36A2EB),
      const Color(0xFFC9CBCF),
    ];

    final sortedEntries = widget.assetAllocation.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.center,
        maxY: 100,
        barGroups: [
          BarChartGroupData(
            x: 0,
            barRods: [
              BarChartRodData(
                toY: 100,
                rodStackItems: sortedEntries.asMap().entries.map((entry) {
                  final index = entry.key;
                  final assetEntry = entry.value;
                  final percentage = (assetEntry.value / total) * 100;
                  final start = sortedEntries.take(index).fold(0.0,
                          (sum, item) => sum + (item.value / total) * 100);
                  final end = start + percentage;

                  return BarChartRodStackItem(
                    start,
                    end,
                    colors[index % colors.length],
                  );
                }).toList(),
                width: 80.w,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(12.r),
                  topRight: Radius.circular(12.r),
                ),
              ),
            ],
          ),
        ],
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 25,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
              strokeWidth: 1.w,
              dashArray: [5, 5],
            );
          },
        ),
        titlesData: FlTitlesData(
          show: true,
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                return Padding(
                  padding: EdgeInsets.only(top: 8.h),
                  child: Text(
                    'Portfolio',
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                );
              },
              reservedSize: 32.h,
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40.w,
              interval: 25,
              getTitlesWidget: (value, meta) {
                return Text(
                  '${value.toInt()}%',
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(
          show: true,
          border: Border(
            left: BorderSide(
              color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
              width: 1.w,
            ),
            bottom: BorderSide(
              color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
              width: 1.w,
            ),
          ),
        ),
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (group) => Theme.of(context).colorScheme.surface,
            tooltipBorderRadius: BorderRadius.circular(8.r),
            tooltipPadding: EdgeInsets.all(8.r),
            tooltipMargin: 8.h,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final rodData = sortedEntries.asMap().entries.toList();
              for (int i = 0; i < rodData.length; i++) {
                final entry = rodData[i];
                final percentage = (entry.value.value / total) * 100;
                final startPercentage = sortedEntries.take(i).fold(
                    0.0, (sum, item) => sum + (item.value / total) * 100);

                // Check if touch is within this segment
                final touchPercentage = rod.toY;
                if (touchPercentage >= startPercentage &&
                    touchPercentage <= startPercentage + percentage) {
                  return BarTooltipItem(
                    '${entry.value.key}\n${percentage.toStringAsFixed(1)}%\n\$${entry.value.value.toStringAsFixed(0)}',
                    TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.sp,
                    ),
                  );
                }
              }
              return null;
            },
          ),
        ),
      ),
      swapAnimationDuration: const Duration(milliseconds: 600),
      swapAnimationCurve: Curves.easeInOutCubic,
    );
  }

  Widget _buildLegend(BuildContext context, double total) {
    final colors = [
      const Color(0xFF6C45),
      const Color(0xFF00D4FF),
      const Color(0xFFFF6384),
      const Color(0xFFFFCE56),
      const Color(0xFF4BC0C8),
      const Color(0xFF9966FF),
      const Color(0xFFFF9F40),
      const Color(0xFFFF6B9D),
      const Color(0xFF36A2EB),
      const Color(0xFFC9CBCF),
    ];

    final sortedEntries = widget.assetAllocation.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: sortedEntries.asMap().entries.map((entry) {
        final index = entry.key;
        final assetEntry = entry.value;
        final percentage = (assetEntry.value / total) * 100;

        return Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
            borderRadius: BorderRadius.circular(6.r),
            border: Border.all(
              color: colors[index % colors.length].withOpacity(0.3),
              width: 1.w,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10.w,
                height: 10.h,
                decoration: BoxDecoration(
                  color: colors[index % colors.length],
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: 6.w),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    assetEntry.key,
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    '${percentage.toStringAsFixed(1)}% • \$${_formatValue(assetEntry.value)}',
                    style: TextStyle(
                      fontSize: 9.sp,
                      color: colors[index % colors.length],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  String _formatValue(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    } else if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    } else {
      return value.toStringAsFixed(0);
    }
  }
}
