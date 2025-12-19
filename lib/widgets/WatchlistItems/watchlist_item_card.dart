import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../src/WatchList/watchlist_item.dart';
import '../../utils/theme.dart';
import '../../src/Settings/CurrencyConvertor/currency_convertor_provider.dart';

class WatchlistItemCard extends StatefulWidget {
  final WatchlistItem item;
  final Function(double, bool) onSetAlert;
  final VoidCallback onRemove;

  const WatchlistItemCard({
    super.key,
    required this.item,
    required this.onSetAlert,
    required this.onRemove,
  });

  @override
  State<WatchlistItemCard> createState() => _WatchlistItemCardState();
}

class _WatchlistItemCardState extends State<WatchlistItemCard>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;
  late TextEditingController _alertController;
  late bool _alertEnabled;
  late AnimationController _animationController;
  late Animation<double> _expandAnimation;

  @override
  void initState() {
    super.initState();
    _alertController = TextEditingController(
      text: widget.item.alertPrice?.toStringAsFixed(2) ?? '',
    );
    _alertEnabled = widget.item.alertEnabled;
    _animationController = AnimationController(
      duration: Duration(milliseconds: 300),
      vsync: this,
    );
    _expandAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _alertController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _toggleExpansion() {
    setState(() => _isExpanded = !_isExpanded);
    if (_isExpanded) {
      _animationController.forward();
    } else {
      _animationController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPositive = widget.item.priceChange >= 0;
    final changeColor =
    isPositive ? AppTheme.primaryGreen : AppTheme.primaryRed;
    final cc = context.watch<CurrencyConvertorProvider>();
    final currentPriceConv = cc.convertAmount(widget.item.currentPrice, CurrencyType.usd, cc.selectedCurrency);
    final priceChangeConv = cc.convertAmount(widget.item.priceChange, CurrencyType.usd, cc.selectedCurrency);

    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Container(
              padding: EdgeInsets.all(8.r),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Text(
                _getTypeIcon(widget.item.type),
                style: TextStyle(fontSize: 20.sp),
              ),
            ),
            title: Text(
              widget.item.symbol,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16.sp,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.item.name,
                  style: TextStyle(fontSize: 14.sp),
                ),
                if (widget.item.alertEnabled &&
                    widget.item.alertPrice != null) ...[
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      Icon(
                        Icons.notifications_active,
                        size: 14.sp,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        'Alert: ${cc.formatAmount(cc.convertAmount(widget.item.alertPrice!, CurrencyType.usd, cc.selectedCurrency))}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 12.sp,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            trailing: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  cc.formatAmount(currentPriceConv),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.sp,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  '${isPositive ? '+' : ''}${cc.formatAmount(priceChangeConv)}',
                  style: TextStyle(
                    color: changeColor,
                    fontWeight: FontWeight.w500,
                    fontSize: 8.sp,
                  ),
                ),
                Text(
                  '${isPositive ? '+' : ''}${widget.item.priceChangePercent.toStringAsFixed(2)}%',
                  style: TextStyle(
                    color: changeColor,
                    fontWeight: FontWeight.w500,
                    fontSize: 8.sp,
                  ),
                ),
              ],
            ),
            onTap: _toggleExpansion,
          ),
          SizeTransition(
            sizeFactor: _expandAnimation,
            child: FadeTransition(
              opacity: _expandAnimation,
              child: Padding(
                padding: EdgeInsets.all(16.r),
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Price Alert',
                        style: TextStyle(fontSize: 14.sp),
                      ),
                      value: _alertEnabled,
                      onChanged: (value) =>
                          setState(() => _alertEnabled = value),
                    ),
                    if (_alertEnabled) ...[
                      SizedBox(height: 8.h),
                      TextField(
                        controller: _alertController,
                        decoration: InputDecoration(
                          labelText: 'Alert Price (\$)',
                          labelStyle: TextStyle(fontSize: 14.sp),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 12.h,
                          ),
                        ),
                        style: TextStyle(fontSize: 14.sp),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      SizedBox(height: 12.h),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: widget.onRemove,
                            icon: Icon(Icons.delete, size: 18.sp),
                            label: Text(
                              'Remove',
                              style: TextStyle(fontSize: 14.sp),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor:
                              Theme.of(context).colorScheme.error,
                              padding: EdgeInsets.symmetric(
                                horizontal: 16.w,
                                vertical: 12.h,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              final alertPrice = _alertEnabled
                                  ? double.tryParse(_alertController.text) ??
                                  0.0
                                  : 0.0;
                              widget.onSetAlert(alertPrice, _alertEnabled);
                              _toggleExpansion();
                            },
                            icon: Icon(Icons.save, size: 18.sp),
                            label: Text(
                              'Save',
                              style: TextStyle(fontSize: 14.sp),
                            ),
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16.w,
                                vertical: 12.h,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'crypto':
        return '₿';
      case 'stock':
        return '📈';
      case 'etf':
        return '📊';
      default:
        return '💰';
    }
  }
}
