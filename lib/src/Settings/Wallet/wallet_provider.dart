import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'wallet_model.dart';

class WalletProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  Razorpay? _razorpay;

  // State variables
  String _userId = '';
  double _walletBalance = 0.0;
  List<WalletTransaction> _transactions = [];
  bool _isProcessing = false;
  bool _bonusClaimed = false;
  bool _isInitialized = false;
  bool _showAddDrawer = false;

  // Getters
  String get userId => _userId;
  double get walletBalance => _walletBalance;
  List<WalletTransaction> get transactions => _transactions;
  bool get isProcessing => _isProcessing;
  bool get bonusClaimed => _bonusClaimed;
  bool get isInitialized => _isInitialized;
  bool get showAddDrawer => _showAddDrawer;

  /// Initialize wallet provider
  Future<void> initialize(String uid) async {
    if (_isInitialized && _userId == uid) return;

    _userId = uid;
    _isInitialized = true;

    await Future.wait([
      _loadBalance(),
      _loadTransactions(),
      _loadBonusStatus(),
    ]);

    notifyListeners();
  }

  /// Initialize Razorpay
  void initializeRazorpay(
      Function(PaymentSuccessResponse) onSuccess,
      Function(PaymentFailureResponse) onError,
      Function(ExternalWalletResponse) onExternalWallet,
      ) {
    _razorpay = Razorpay();
    _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, onSuccess);
    _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, onError);
    _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, onExternalWallet);
  }

  /// Load wallet balance from Firestore
  Future<void> _loadBalance() async {
    if (_userId.isEmpty) return;

    try {
      final walletDoc = await _firestore.collection('wallets').doc(_userId).get();

      if (walletDoc.exists) {
        final data = walletDoc.data() as Map<String, dynamic>;
        _walletBalance = data['balance']?.toDouble() ?? 0.0;
      } else {
        await _saveBalance(0.0);
        _walletBalance = 0.0;
      }
      notifyListeners();
    } catch (e) {
      _walletBalance = 0.0;
      notifyListeners();
      rethrow;
    }
  }

  /// Save wallet balance to Firestore
  Future<void> _saveBalance([double? specificBalance]) async {
    if (_userId.isEmpty) return;

    final balanceToSave = specificBalance ?? _walletBalance;

    try {
      await _firestore.collection('wallets').doc(_userId).set({
        'userId': _userId,
        'balance': balanceToSave,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      rethrow;
    }
  }

  /// Load bonus claim status
  Future<void> _loadBonusStatus() async {
    if (_userId.isEmpty) return;

    try {
      final bonusDoc = await _firestore.collection('bonus_claims').doc(_userId).get();
      _bonusClaimed = bonusDoc.exists;
      notifyListeners();
    } catch (e) {
      _bonusClaimed = false;
      notifyListeners();
    }
  }

  /// Claim welcome bonus
  Future<void> claimBonus() async {
    if (_userId.isEmpty || _bonusClaimed) return;

    _isProcessing = true;
    notifyListeners();

    try {
      const bonusAmount = 100000.0;

      // Create bonus claim record
      await _firestore.collection('bonus_claims').doc(_userId).set({
        'userId': _userId,
        'claimedAt': FieldValue.serverTimestamp(),
        'amount': bonusAmount,
      });

      // Add transaction record
      await _firestore.collection('add_money').add({
        'userId': _userId,
        'amount': bonusAmount,
        'description': 'Welcome bonus claimed',
        'timestamp': FieldValue.serverTimestamp(),
      });

      _walletBalance += bonusAmount;
      _bonusClaimed = true;

      await _saveBalance();
      await _loadTransactions();

      notifyListeners();
    } catch (e) {
      rethrow;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  /// Load transactions from Firestore
  Future<void> _loadTransactions() async {
    if (_userId.isEmpty) return;

    try {
      final futures = await Future.wait([
        _firestore
            .collection('add_money')
            .where('userId', isEqualTo: _userId)
            .orderBy('timestamp', descending: true)
            .limit(10)
            .get(),
        _firestore
            .collection('buy_details')
            .where('userId', isEqualTo: _userId)
            .orderBy('timestamp', descending: true)
            .limit(10)
            .get(),
        _firestore
            .collection('sell_details')
            .where('userId', isEqualTo: _userId)
            .orderBy('sellDate', descending: true)
            .limit(10)
            .get(),
      ]);

      final transactions = <WalletTransaction>[];

      // Add money transactions
      for (var doc in futures[0].docs) {
        final data = doc.data();
        transactions.add(WalletTransaction(
          id: doc.id,
          type: TransactionType.deposit,
          amount: data['amount']?.toDouble() ?? 0.0,
          description: data['description'] ?? 'Money added to wallet',
          date: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
        ));
      }

      // Buy transactions
      for (var doc in futures[1].docs) {
        final data = doc.data();
        transactions.add(WalletTransaction(
          id: doc.id,
          type: TransactionType.withdrawal,
          amount: data['total_investment']?.toDouble() ?? 0.0,
          description: 'Bought ${data['symbol'] ?? 'Stock'}',
          date: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
        ));
      }

      // Sell transactions
      for (var doc in futures[2].docs) {
        final data = doc.data();
        transactions.add(WalletTransaction(
          id: doc.id,
          type: TransactionType.deposit,
          amount: data['saleAmount']?.toDouble() ?? 0.0,
          description: 'Sold ${data['symbol'] ?? 'Stock'}',
          date: (data['sellDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
        ));
      }

      transactions.sort((a, b) => b.date.compareTo(a.date));
      _transactions = transactions.take(20).toList();

      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  /// Refresh all wallet data
  Future<void> refreshWallet() async {
    await Future.wait([
      _loadBalance(),
      _loadTransactions(),
      _loadBonusStatus(),
    ]);
  }

  /// Add money to wallet after successful payment
  Future<void> addMoneyToWallet(double amount, String paymentId) async {
    if (_userId.isEmpty) return;

    _isProcessing = true;
    notifyListeners();

    try {
      // Add transaction record
      await _firestore.collection('add_money').add({
        'userId': _userId,
        'amount': amount,
        'description': 'Money added via Razorpay',
        'paymentId': paymentId,
        'timestamp': FieldValue.serverTimestamp(),
      });

      _walletBalance += amount;
      await _saveBalance();
      await _loadTransactions();

      notifyListeners();
    } catch (e) {
      rethrow;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  /// Open Razorpay payment
  void openRazorpay(double amount) {
    if (_razorpay == null) return;

    var options = {
      'key': 'rzp_test_cFaOVaXjJp8oB2',
      'amount': (amount * 100).toInt(),
      'name': 'Wallet Top-up',
      'description': 'Add money to wallet',
      'prefill': {
        'contact': '9999999999',
        'email': 'user@example.com',
      },
    };

    try {
      _razorpay!.open(options);
    } catch (e) {
      rethrow;
    }
  }

  /// Toggle add money drawer
  void toggleAddDrawer() {
    _showAddDrawer = !_showAddDrawer;
    notifyListeners();
  }

  /// Calculate wallet amount from rupees
  double calculateWalletAmount(double rupees) {
    return rupees * 50;
  }

  /// Reset provider
  void reset() {
    _userId = '';
    _walletBalance = 0.0;
    _transactions = [];
    _isProcessing = false;
    _bonusClaimed = false;
    _isInitialized = false;
    _showAddDrawer = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _razorpay?.clear();
    super.dispose();
  }
}
