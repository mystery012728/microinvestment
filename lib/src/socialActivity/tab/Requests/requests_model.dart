import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';

class RequestModel {
  final String id;
  final String fromUserId;
  final String fromUsername;
  final String toUserId;
  final String toUsername;
  final String status;
  final DateTime? createdAt;
  final DateTime? respondedAt;
  final Uint8List? profileImageBytes;

  RequestModel({
    required this.id,
    required this.fromUserId,
    required this.fromUsername,
    required this.toUserId,
    required this.toUsername,
    this.status = 'pending',
    this.createdAt,
    this.respondedAt,
    this.profileImageBytes,
  });

  factory RequestModel.fromFirestore(String docId, Map<String, dynamic> data) {
    return RequestModel(
      id: docId,
      fromUserId: data['fromUserId'] ?? '',
      fromUsername: data['fromUsername'] ?? 'Unknown User',
      toUserId: data['toUserId'] ?? '',
      toUsername: data['toUsername'] ?? 'Unknown User',
      status: data['status'] ?? 'pending',
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
      respondedAt: data['respondedAt'] != null
          ? (data['respondedAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'fromUserId': fromUserId,
      'fromUsername': fromUsername,
      'toUserId': toUserId,
      'toUsername': toUsername,
      'status': status,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'respondedAt': respondedAt != null ? Timestamp.fromDate(respondedAt!) : null,
    };
  }

  RequestModel copyWith({
    String? id,
    String? fromUserId,
    String? fromUsername,
    String? toUserId,
    String? toUsername,
    String? status,
    DateTime? createdAt,
    DateTime? respondedAt,
    Uint8List? profileImageBytes,
  }) {
    return RequestModel(
      id: id ?? this.id,
      fromUserId: fromUserId ?? this.fromUserId,
      fromUsername: fromUsername ?? this.fromUsername,
      toUserId: toUserId ?? this.toUserId,
      toUsername: toUsername ?? this.toUsername,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      respondedAt: respondedAt ?? this.respondedAt,
      profileImageBytes: profileImageBytes ?? this.profileImageBytes,
    );
  }

  @override
  String toString() {
    return 'RequestModel(id: $id, fromUsername: $fromUsername, toUsername: $toUsername, status: $status)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RequestModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
