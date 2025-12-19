import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'dart:async';
import 'package:microinvestment/services/push_notification_service.dart';

class ChatsProvider extends ChangeNotifier {
  final String friendId;
  final String friendUsername;
  final TextEditingController messageController = TextEditingController();
  final ScrollController scrollController = ScrollController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  late String _chatId;
  late encrypt.Encrypter _encrypter;
  late encrypt.IV _iv;

  StreamSubscription? _unreadSub;
  Uint8List? _friendProfileImage;
  bool _isInitialized = false;
  String _currentUsername = '';

  String get chatId => _chatId;
  Uint8List? get friendProfileImage => _friendProfileImage;
  bool get isInitialized => _isInitialized;

  ChatsProvider({required this.friendId, required this.friendUsername}) {
    _initialize();
  }

  Future<void> _initialize() async {
    _initializeEncryption();
    _generateChatId();
    await _setUserOnlineStatus(true);
    await _markUserAsViewingChat();
    _listenAndMarkIncomingAsRead();
    await _loadFriendProfileImage();
    await _loadCurrentUsername();
    _isInitialized = true;
    notifyListeners();
  }

  void _initializeEncryption() {
    final currentUserId = _auth.currentUser!.uid;
    final combinedId = currentUserId.compareTo(friendId) < 0
        ? currentUserId + friendId
        : friendId + currentUserId;

    final keyBytes = sha256.convert(utf8.encode(combinedId)).bytes.take(32).toList();
    final key = encrypt.Key(Uint8List.fromList(keyBytes));
    final ivBytes = sha256.convert(utf8.encode('$combinedId-iv')).bytes.take(16).toList();
    _iv = encrypt.IV(Uint8List.fromList(ivBytes));
    _encrypter = encrypt.Encrypter(encrypt.AES(key));
  }

  void _generateChatId() {
    final currentUserId = _auth.currentUser!.uid;
    _chatId = currentUserId.compareTo(friendId) < 0
        ? '${currentUserId}_$friendId'
        : '${friendId}_$currentUserId';
  }

  Future<void> _loadCurrentUsername() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return;
      final doc = await _firestore.collection('users').doc(currentUser.uid).get();
      if (doc.exists) {
        final data = doc.data();
        final uname = (data?['username'] as String?)?.trim();
        if (uname != null && uname.isNotEmpty) {
          _currentUsername = uname;
          return;
        }
      }
      _currentUsername = currentUser.displayName?.trim().isNotEmpty == true
          ? currentUser.displayName!.trim()
          : (currentUser.email ?? 'User');
    } catch (e) {
      debugPrint('Error loading current username: $e');
      final currentUser = _auth.currentUser;
      _currentUsername = currentUser?.displayName ?? currentUser?.email ?? 'User';
    }
  }

  Future<void> _loadFriendProfileImage() async {
    try {
      final friendDoc = await _firestore.collection('users').doc(friendId).get();
      if (friendDoc.exists) {
        final data = friendDoc.data();
        final dynamic bytesField = data?['user_profile_image_bytes'];

        if (bytesField is Uint8List) {
          _friendProfileImage = bytesField;
        } else if (bytesField is Blob) {
          _friendProfileImage = bytesField.bytes;
        } else if (bytesField is List) {
          _friendProfileImage = Uint8List.fromList(List<int>.from(bytesField));
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading profile image: $e');
    }
  }

  void _listenAndMarkIncomingAsRead() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    _unreadSub = _firestore
        .collection('chat_details')
        .doc(_chatId)
        .collection('messages')
        .where('receiverId', isEqualTo: currentUser.uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snapshot) async {
      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      if (snapshot.docs.isNotEmpty) {
        await batch.commit();
      }
    });
  }

  Future<void> _setUserOnlineStatus(bool isOnline) async {
    final currentUser = _auth.currentUser;
    if (currentUser != null) {
      await _firestore.collection('users').doc(currentUser.uid).update({
        'isOnline': isOnline,
        'lastSeen': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> _markUserAsViewingChat() async {
    final currentUser = _auth.currentUser;
    if (currentUser != null) {
      await _firestore
          .collection('chat_details')
          .doc(_chatId)
          .collection('viewers')
          .doc(currentUser.uid)
          .set({
        'userId': currentUser.uid,
        'joinedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> _removeUserFromViewingChat() async {
    final currentUser = _auth.currentUser;
    if (currentUser != null) {
      await _firestore
          .collection('chat_details')
          .doc(_chatId)
          .collection('viewers')
          .doc(currentUser.uid)
          .delete();
    }
  }

  String encryptMessage(String message) {
    final encrypted = _encrypter.encrypt(message, iv: _iv);
    return encrypted.base64;
  }

  String decryptMessage(String encryptedMessage) {
    try {
      if (encryptedMessage.isEmpty) return 'Empty message';
      final encrypted = encrypt.Encrypted.fromBase64(encryptedMessage);
      return _encrypter.decrypt(encrypted, iv: _iv);
    } catch (e) {
      debugPrint('Decryption error: $e');
      return 'Message could not be decrypted';
    }
  }

  Future<void> sendMessage() async {
    if (messageController.text.trim().isEmpty) return;

    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    final messageText = messageController.text.trim();
    final encryptedMessage = encryptMessage(messageText);
    messageController.clear();

    try {
      final viewersSnapshot = await _firestore
          .collection('chat_details')
          .doc(_chatId)
          .collection('viewers')
          .doc(friendId)
          .get();

      final shouldSendNotification = !viewersSnapshot.exists;

      await _firestore
          .collection('chat_details')
          .doc(_chatId)
          .collection('messages')
          .add({
        'senderId': currentUser.uid,
        'senderUsername': _currentUsername.isNotEmpty ? _currentUsername : (currentUser.displayName ?? 'User'),
        'receiverId': friendId,
        'encryptedMessage': encryptedMessage,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      await _firestore.collection('chat_details').doc(_chatId).set({
        'participants': [currentUser.uid, friendId],
        'lastMessage': encryptedMessage,
        'lastMessageTime': FieldValue.serverTimestamp(),
        'lastSenderId': currentUser.uid,
        'chatId': _chatId,
      }, SetOptions(merge: true));

      if (shouldSendNotification) {
        await _sendPushNotification(
          friendId,
          _currentUsername.isNotEmpty ? _currentUsername : (currentUser.displayName ?? 'User'),
          messageText,
        );
      }

      scrollToBottom();
    } catch (e) {
      debugPrint('Failed to send message: $e');
      rethrow;
    }
  }

  Future<void> _sendPushNotification(String friendId, String senderName, String message) async {
    try {
      final friendDoc = await _firestore.collection('users').doc(friendId).get();
      final friendData = friendDoc.data();
      final String? fcmToken = friendData?['user_fcm_token'] as String?;

      if (fcmToken != null && fcmToken.isNotEmpty) {
        await _sendNotificationToToken(fcmToken, senderName, message);
      }
    } catch (e) {
      debugPrint('Error sending push notification: $e');
    }
  }

  Future<void> _sendNotificationToToken(String token, String senderName, String message) async {
    try {
      final response = await PushNotificationService.sendToToken(
        deviceToken: token,
        title: senderName,
        body: message,
        data: {
          'type': 'chat_message',
          'senderId': _auth.currentUser!.uid,
          'chatId': _chatId,
          'senderUsername': senderName,
        },
        androidChannelId: 'microinvestment_channel',
        clickAction: 'FLUTTER_NOTIFICATION_CLICK',
      );

      if (response.statusCode != 200) {
        debugPrint('Failed to send notification: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      debugPrint('Error sending FCM v1 notification: $e');
    }
  }

  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  Future<void> cleanup() async {
    await _setUserOnlineStatus(false);
    await _removeUserFromViewingChat();
    await _unreadSub?.cancel();
  }

  @override
  void dispose() {
    cleanup();
    messageController.dispose();
    scrollController.dispose();
    super.dispose();
  }
}
