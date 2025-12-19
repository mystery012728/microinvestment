import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../../authProvider/auth_provider.dart';
import 'wallet_provider.dart';
import 'wallet_model.dart';
import '../../Settings/CurrencyConvertor/currency_convertor_provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> with TickerProviderStateMixin {
  final TextEditingController _amountController = TextEditingController();
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      final walletProvider = context.read<WalletProvider>();

      if (authProvider.userUid != null) {
        walletProvider.initialize(authProvider.userUid!).then((_) {
          _fadeController.forward();
        });

        // Initialize Razorpay
        walletProvider.initializeRazorpay(
          _handlePaymentSuccess,
          _handlePaymentError,
          _handleExternalWallet,
        );
      }
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) async {
    final walletProvider = context.read<WalletProvider>();
    final rupees = double.tryParse(_amountController.text) ?? 0.0;
    final walletAmount = walletProvider.calculateWalletAmount(rupees);

    try {
      await walletProvider.addMoneyToWallet(walletAmount, response.paymentId ?? '');
      if (mounted) {
        _showMessage('Payment successful! \$${walletAmount.toStringAsFixed(0)} added to wallet!');
        _amountController.clear();
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Payment successful but failed to update wallet: $e', isError: true);
      }
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    _showMessage('Payment failed: ${response.message}', isError: true);
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    _showMessage('External wallet selected: ${response.walletName}');
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: Duration(seconds: isError ? 4 : 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<AuthProvider, WalletProvider>(
      builder: (context, authProvider, walletProvider, child) {
        if (!authProvider.isAuthenticated || authProvider.userUid == null) {
          return _buildUnauthenticatedScreen();
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Wallet'),
            actions: [
              IconButton(
                icon: const Icon(Icons.history),
                onPressed: () => _showTransactionHistory(walletProvider),
              ),
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: walletProvider.refreshWallet,
              ),
            ],
          ),
          body: FadeTransition(
            opacity: _fadeAnimation,
            child: Column(
              children: [
                _buildBalanceCard(walletProvider),
                _buildBonusSection(walletProvider),
                _buildExpandableAddMoney(walletProvider),
                const SizedBox(height: 8),
                Expanded(child: _buildTransactionsList(walletProvider)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildUnauthenticatedScreen() {
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.account_balance_wallet, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('Please log in to access your wallet', style: TextStyle(fontSize: 18)),
          ],
        ),
      ),
    );
  }

  Widget _buildBalanceCard(WalletProvider walletProvider) {
    final cc = context.watch<CurrencyConvertorProvider>();
    final converted = cc.convertAmount(walletProvider.walletBalance, CurrencyType.usd, cc.selectedCurrency);
    return Container(
      width: double.infinity,
      margin: EdgeInsets.all(16.r),
      padding: EdgeInsets.all(24.r),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary,
            Theme.of(context).colorScheme.primary.withOpacity(0.8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
            blurRadius: 10.r,
            offset: Offset(0, 4.h),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(Icons.account_balance_wallet, size: 48.sp, color: Colors.white),
          SizedBox(height: 16.h),
          Text(
            'Available Balance',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(color: Colors.white.withOpacity(0.9)),
          ),
          SizedBox(height: 8.h),
          Text(
            cc.formatAmount(converted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBonusSection(WalletProvider walletProvider) {
    if (walletProvider.bonusClaimed) return const SizedBox();

    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.orange, Colors.amber],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.3),
            blurRadius: 8.r,
            offset: Offset(0, 4.h),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.card_giftcard, size: 40.sp, color: Colors.white),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome Bonus',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Claim your \$100,000 bonus!',
                  style: TextStyle(color: Colors.white, fontSize: 14.sp),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: walletProvider.isProcessing
                ? null
                : () async {
              try {
                await walletProvider.claimBonus();
                _showMessage('Bonus claimed successfully! \$100,000 added to your wallet!');
              } catch (e) {
                _showMessage('Failed to claim bonus: $e', isError: true);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.orange,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
            ),
            child: walletProvider.isProcessing
                ? SizedBox(
              width: 16.w,
              height: 16.h,
              child: const CircularProgressIndicator(strokeWidth: 2),
            )
                : Text('Claim', style: TextStyle(fontSize: 14.sp)),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableAddMoney(WalletProvider walletProvider) {
    return Column(
      children: [
        Container(
          margin: EdgeInsets.all(16.r),
          child: ElevatedButton.icon(
            onPressed: () {
              walletProvider.toggleAddDrawer();
              if (walletProvider.showAddDrawer) _amountController.clear();
            },
            icon: Icon(walletProvider.showAddDrawer
                ? Icons.keyboard_arrow_up
                : Icons.keyboard_arrow_down),
            label: Text('Add Money', style: TextStyle(fontSize: 14.sp)),
            style: ElevatedButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 24.w),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
            ),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          height: walletProvider.showAddDrawer ? null : 0,
          child: walletProvider.showAddDrawer
              ? _buildAddMoneyContent(walletProvider)
              : const SizedBox(),
        ),
      ],
    );
  }

  Widget _buildAddMoneyContent(WalletProvider walletProvider) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
        ),
      ),
      child: Column(
        children: [
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
            ],
            decoration: InputDecoration(
              labelText: 'Amount to Pay (₹)',
              prefixText: '₹',
              border: const OutlineInputBorder(),
              helperText: '₹100 = \$5000 in wallet',
            ),
            onChanged: (value) => setState(() {}),
          ),
          SizedBox(height: 12.h),
          if (_amountController.text.isNotEmpty) _buildAmountPreview(walletProvider),
          SizedBox(height: 16.h),
          _buildActionButtons(walletProvider),
        ],
      ),
    );
  }

  Widget _buildAmountPreview(WalletProvider walletProvider) {
    final rupees = double.tryParse(_amountController.text) ?? 0.0;
    final walletAmount = walletProvider.calculateWalletAmount(rupees);

    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('You will get:', style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 14.sp)),
          Text(
            '\$${walletAmount.toStringAsFixed(0)}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(WalletProvider walletProvider) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () {
              walletProvider.toggleAddDrawer();
              _amountController.clear();
            },
            child: Text('Cancel', style: TextStyle(fontSize: 14.sp)),
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: ElevatedButton(
            onPressed: _amountController.text.isNotEmpty
                ? () {
              final payAmount = double.tryParse(_amountController.text) ?? 0.0;
              if (payAmount > 0) {
                walletProvider.openRazorpay(payAmount);
              }
            }
                : null,
            child: Text('Pay Now', style: TextStyle(fontSize: 14.sp)),
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionsList(WalletProvider walletProvider) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(16.r),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Recent Transactions', style: Theme.of(context).textTheme.titleLarge),
                TextButton(
                  onPressed: () => _showTransactionHistory(walletProvider),
                  child: Text('View All', style: TextStyle(fontSize: 14.sp)),
                ),
              ],
            ),
          ),
          Expanded(
            child: walletProvider.transactions.isEmpty
                ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.receipt_long,
                        size: 64.sp,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        'No transactions yet',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                )
                : ListView.builder(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  itemCount: walletProvider.transactions.length > 5
                      ? 5
                      : walletProvider.transactions.length,
                  itemBuilder: (context, index) =>
                      _buildTransactionTile(walletProvider.transactions[index]),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionTile(WalletTransaction transaction) {
    final isDeposit = transaction.type == TransactionType.deposit;
    final cc = context.watch<CurrencyConvertorProvider>();
    final converted = cc.convertAmount(transaction.amount, CurrencyType.usd, cc.selectedCurrency);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: (isDeposit ? Colors.green : Colors.red).withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            isDeposit ? Icons.arrow_downward : Icons.arrow_upward,
            color: isDeposit ? Colors.green : Colors.red,
          ),
        ),
        title: Text(transaction.description),
        subtitle: Text(
          '${transaction.date.day}/${transaction.date.month}/${transaction.date.year} '
              '${transaction.date.hour}:${transaction.date.minute.toString().padLeft(2, '0')}',
        ),
        trailing: Text(
          '${isDeposit ? '+' : '-'}${cc.formatAmount(converted)}',
          style: TextStyle(
            color: isDeposit ? Colors.green : Colors.red,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  void _showTransactionHistory(WalletProvider walletProvider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        minChildSize: 0.6,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: Column(
            children: [
              Container(
                margin: EdgeInsets.symmetric(vertical: 8.h),
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(16.r),
                child: Text(
                  'Transaction History',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Expanded(
                child: walletProvider.transactions.isEmpty
                    ? Center(child: Text('No transactions yet', style: TextStyle(fontSize: 14.sp)))
                    : ListView.builder(
                  controller: scrollController,
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  itemCount: walletProvider.transactions.length,
                  itemBuilder: (context, index) =>
                      _buildTransactionTile(walletProvider.transactions[index]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
