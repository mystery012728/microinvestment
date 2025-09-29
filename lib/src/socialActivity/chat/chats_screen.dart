import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:microinvestment/services/push_notification_service.dart';
import 'dart:async';

import 'package:permission_handler/permission_handler.dart';

import 'video_call.dart';

class ChatScreen extends StatefulWidget {
  final String friendId;
  final String friendUsername;

  const ChatScreen({
    Key? key,
    required this.friendId,
    required this.friendUsername,
  }) : super(key: key);

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  late String _chatId;
  late encrypt.Encrypter _encrypter;
  late encrypt.IV _iv;
  bool _isOnline = true;
  StreamSubscription<QuerySnapshot>? _unreadSub;

  @override
  void initState() {
    super.initState();
    _initializeEncryption();
    _generateChatId();
    _setUserOnlineStatus(true);
    _markUserAsViewingChat();
    _listenAndMarkIncomingAsRead();
  }

  @override
  void dispose() {
    _setUserOnlineStatus(false);
    _removeUserFromViewingChat();
    _unreadSub?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _initializeEncryption() {
    // Create a unique key for this chat using both user IDs
    final currentUserId = _auth.currentUser!.uid;
    final combinedId = currentUserId.compareTo(widget.friendId) < 0
        ? currentUserId + widget.friendId
        : widget.friendId + currentUserId;

    final keyBytes = sha256.convert(utf8.encode(combinedId)).bytes.take(32).toList();
    final key = encrypt.Key(Uint8List.fromList(keyBytes));

    // Generate consistent IV using the same combinedId - THIS IS THE FIX
    final ivBytes = sha256.convert(utf8.encode('$combinedId-iv')).bytes.take(16).toList();
    _iv = encrypt.IV(Uint8List.fromList(ivBytes));

    _encrypter = encrypt.Encrypter(encrypt.AES(key));
  }

  void _generateChatId() {
    final currentUserId = _auth.currentUser!.uid;
    // Create consistent chat ID regardless of who initiates the chat
    _chatId = currentUserId.compareTo(widget.friendId) < 0
        ? '${currentUserId}_${widget.friendId}'
        : '${widget.friendId}_$currentUserId';
  }

  void _listenAndMarkIncomingAsRead() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;
    // Listen to unread messages where I am the receiver, and mark them read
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

  String _encryptMessage(String message) {
    final encrypted = _encrypter.encrypt(message, iv: _iv);
    return encrypted.base64;
  }

  String _decryptMessage(String encryptedMessage) {
    try {
      if (encryptedMessage.isEmpty) return 'Empty message';
      final encrypted = encrypt.Encrypted.fromBase64(encryptedMessage);
      return _encrypter.decrypt(encrypted, iv: _iv);
    } catch (e) {
      print('Decryption error: $e'); // For debugging
      return 'Message could not be decrypted';
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    final messageText = _messageController.text.trim();
    final encryptedMessage = _encryptMessage(messageText);
    _messageController.clear();

    try {
      // Check if friend is currently viewing chat
      final viewersSnapshot = await _firestore
          .collection('chat_details')
          .doc(_chatId)
          .collection('viewers')
          .doc(widget.friendId)
          .get();

      final shouldSendNotification = !viewersSnapshot.exists;

      // Store the message
      await _firestore
          .collection('chat_details')
          .doc(_chatId)
          .collection('messages')
          .add({
        'senderId': currentUser.uid,
        'senderUsername': currentUser.displayName ?? 'Unknown',
        'receiverId': widget.friendId,
        'encryptedMessage': encryptedMessage,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      // Update chat metadata
      await _firestore.collection('chat_details').doc(_chatId).set({
        'participants': [currentUser.uid, widget.friendId],
        'lastMessage': encryptedMessage,
        'lastMessageTime': FieldValue.serverTimestamp(),
        'lastSenderId': currentUser.uid,
        'chatId': _chatId,
      }, SetOptions(merge: true));

      // Send push notification if friend is not viewing chat
      if (shouldSendNotification) {
        await _sendPushNotification(
          widget.friendId,
          currentUser.displayName ?? 'Unknown',
          messageText,
        );
      }

      // Scroll to bottom
      _scrollToBottom();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send message: $e')),
      );
    }
  }

  Future<void> _sendPushNotification(String friendId, String senderName, String message) async {
    try {
      // Get friend's FCM token
      final friendDoc = await _firestore.collection('users').doc(friendId).get();
      final friendData = friendDoc.data();
      final String? fcmToken = friendData != null ? friendData['user_fcm_token'] as String? : null;

      if (fcmToken != null && fcmToken.isNotEmpty) {
        // You would typically call your cloud function here
        // For now, we'll use Firebase HTTP API directly
        await _sendNotificationToToken(
          fcmToken,
          senderName,
          message,
        );
      }
    } catch (e) {
      print('Error sending push notification: $e');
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
        },
        androidChannelId: 'microinvestment_channel',
        clickAction: 'FLUTTER_NOTIFICATION_CLICK',
      );

      if (response.statusCode != 200) {
        print('Failed to send notification: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      print('Error sending FCM v1 notification: $e');
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget _buildMessage(Map<String, dynamic> messageData, bool isMe) {
    final encryptedMessage = messageData['encryptedMessage'] ?? '';
    if (encryptedMessage.isEmpty) {
      return Container(); // Skip empty messages
    }

    final decryptedMessage = _decryptMessage(encryptedMessage);
    final timestamp = messageData['timestamp'] as Timestamp?;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isMe
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18).copyWith(
            bottomRight: isMe ? const Radius.circular(4) : const Radius.circular(18),
            bottomLeft: isMe ? const Radius.circular(18) : const Radius.circular(4),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.7,
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              decryptedMessage,
              style: TextStyle(
                color: isMe ? Colors.white : Theme.of(context).colorScheme.onSurface,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            if (timestamp != null)
              Text(
                _formatTime(timestamp.toDate()),
                style: TextStyle(
                  color: isMe
                      ? Colors.white.withOpacity(0.7)
                      : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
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

  @override
  Widget build(BuildContext context) {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to access chat')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 1,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).colorScheme.primary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: Text(
                widget.friendUsername.isNotEmpty
                    ? widget.friendUsername[0].toUpperCase()
                    : 'F',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.friendUsername,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  StreamBuilder<DocumentSnapshot>(
                    stream: _firestore.collection('users').doc(widget.friendId).snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasData && snapshot.data!.exists) {
                        final userData = snapshot.data!.data() as Map<String, dynamic>;
                        final isOnline = userData['isOnline'] ?? false;
                        return Text(
                          isOnline ? 'Online' : 'Offline',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: isOnline ? Colors.green : Colors.grey,
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // In your existing ChatScreen, update the video call icon onPressed:
          IconButton(
            icon: Icon(
              Icons.video_call,
              color: Theme.of(context).colorScheme.primary,
            ),
            onPressed: () async {
              // Request permissions first
              await [Permission.camera, Permission.microphone].request();

              // Navigate to video call screen
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => VideoCallScreen(
                    callerId: _auth.currentUser!.uid,
                    callerName: _auth.currentUser!.displayName ?? 'You',
                    receiverId: widget.friendId,
                    receiverName: widget.friendUsername,
                    channelName: _chatId, // Use existing chat ID as channel
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(
              Icons.call,
              color: Theme.of(context).colorScheme.primary,
            ),
            onPressed: () {
              // Implement voice call functionality
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Voice call feature coming soon!')),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Messages list
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('chat_details')
                  .doc(_chatId)
                  .collection('messages')
                  .orderBy('timestamp', descending: false)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 64,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Start your conversation',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Send a message to ${widget.friendUsername}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _scrollToBottom();
                });

                return ListView.builder(
                  controller: _scrollController,
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    final messageDoc = snapshot.data!.docs[index];
                    final messageData = messageDoc.data() as Map<String, dynamic>;
                    final isMe = messageData['senderId'] == currentUser.uid;
                    return _buildMessage(messageData, isMe);
                  },
                );
              },
            ),
          ),
          // Message input
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.background,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
                      ),
                    ),
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: 'Type a message...',
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        prefixIcon: IconButton(
                          icon: Icon(
                            Icons.attach_file,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          onPressed: () {
                            // Implement file attachment
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('File attachment coming soon!')),
                            );
                          },
                        ),
                      ),
                      maxLines: 4,
                      minLines: 1,
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.send, color: Colors.white),
                    onPressed: _sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
