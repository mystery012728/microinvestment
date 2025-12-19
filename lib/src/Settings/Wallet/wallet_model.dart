import 'package:cloud_firestore/cloud_firestore.dart';

enum TransactionType { deposit, withdrawal }

class WalletTransaction {
  final String id;
  final TransactionType type;
  final double amount;
  final String description;
  final DateTime date;

  WalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.description,
    required this.date,
  });

  factory WalletTransaction.fromFirestore(
      String id,
      Map<String, dynamic> data,
      TransactionType type,
      ) {
    return WalletTransaction(
      id: id,
      type: type,
      amount: data['amount']?.toDouble() ?? 0.0,
      description: data['description'] ?? '',
      date: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

class WalletData {
  final double balance;
  final String userId;
  final DateTime? lastUpdated;

  WalletData({
    required this.balance,
    required this.userId,
    this.lastUpdated,
  });

  factory WalletData.fromFirestore(Map<String, dynamic> data) {
    return WalletData(
      balance: data['balance']?.toDouble() ?? 0.0,
      userId: data['userId'] ?? '',
      lastUpdated: (data['lastUpdated'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'balance': balance,
      'lastUpdated': FieldValue.serverTimestamp(),
    };
  }
}
