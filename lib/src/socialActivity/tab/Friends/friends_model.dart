import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';

class FriendModel {
  final String friendId;
  final String friendUsername;
  final DateTime? createdAt;
  final Uint8List? profileImageBytes;
  String lastMessage;
  int unreadCount;

  FriendModel({
    required this.friendId,
    required this.friendUsername,
    this.createdAt,
    this.profileImageBytes,
    this.lastMessage = 'No messages yet',
    this.unreadCount = 0,
  });

  factory FriendModel.fromFirestore(Map<String, dynamic> data) {
    return FriendModel(
      friendId: data['friendId'] ?? '',
      friendUsername: data['friendUsername'] ?? 'Unknown Friend',
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'friendId': friendId,
      'friendUsername': friendUsername,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  FriendModel copyWith({
    String? friendId,
    String? friendUsername,
    DateTime? createdAt,
    Uint8List? profileImageBytes,
    String? lastMessage,
    int? unreadCount,
  }) {
    return FriendModel(
      friendId: friendId ?? this.friendId,
      friendUsername: friendUsername ?? this.friendUsername,
      createdAt: createdAt ?? this.createdAt,
      profileImageBytes: profileImageBytes ?? this.profileImageBytes,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }

  @override
  String toString() {
    return 'FriendModel(friendId: $friendId, friendUsername: $friendUsername, lastMessage: $lastMessage, unreadCount: $unreadCount)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FriendModel && other.friendId == friendId;
  }

  @override
  int get hashCode => friendId.hashCode;
}
