import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'chats_provider.dart';
import 'VideoCall/video_call.dart';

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
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  void _handleSendMessage(ChatsProvider provider) async {
    try {
      await provider.sendMessage();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send message: $e')),
        );
      }
    }
  }

  Widget _buildMessage(ChatsProvider provider, Map<String, dynamic> messageData, bool isMe) {
    final encryptedMessage = messageData['encryptedMessage'] ?? '';
    if (encryptedMessage.isEmpty) return Container();

    final decryptedMessage = provider.decryptMessage(encryptedMessage);
    final timestamp = messageData['timestamp'] as Timestamp?;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.symmetric(vertical: 4.h, horizontal: 16.w),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: isMe
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18.r).copyWith(
            bottomRight: isMe ? Radius.circular(4.r) : Radius.circular(18.r),
            bottomLeft: isMe ? Radius.circular(18.r) : Radius.circular(4.r),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4.r,
              offset: Offset(0, 2.h),
            ),
          ],
        ),
        constraints: BoxConstraints(maxWidth: 0.7.sw),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              decryptedMessage,
              style: TextStyle(
                color: isMe ? Colors.white : Theme.of(context).colorScheme.onSurface,
                fontSize: 16.sp,
              ),
            ),
            SizedBox(height: 4.h),
            if (timestamp != null)
              Text(
                provider.formatTime(timestamp.toDate()),
                style: TextStyle(
                  color: isMe
                      ? Colors.white.withOpacity(0.7)
                      : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  fontSize: 12.sp,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to access chat')),
      );
    }

    return ChangeNotifierProvider(
      create: (_) => ChatsProvider(
        friendId: widget.friendId,
        friendUsername: widget.friendUsername,
      ),
      child: Consumer<ChatsProvider>(
        builder: (context, provider, child) {
          if (!provider.isInitialized) {
            return Scaffold(
              body: Center(
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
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
                  size: 24.sp,
                ),
                onPressed: () => Navigator.pop(context),
              ),
              title: Row(
                children: [
                  CircleAvatar(
                    radius: 20.r,
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundImage: provider.friendProfileImage != null
                        ? MemoryImage(provider.friendProfileImage!)
                        : null,
                    child: provider.friendProfileImage == null
                        ? Text(
                      widget.friendUsername.isNotEmpty
                          ? widget.friendUsername[0].toUpperCase()
                          : 'F',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18.sp,
                      ),
                    )
                        : null,
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.friendUsername,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 16.sp,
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
                                  fontSize: 12.sp,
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
                IconButton(
                  icon: Icon(
                    Icons.video_call,
                    color: Theme.of(context).colorScheme.primary,
                    size: 24.sp,
                  ),
                  onPressed: () async {
                    await [Permission.camera, Permission.microphone].request();
                    if (mounted) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => VideoCallScreen(
                            callerId: _auth.currentUser!.uid,
                            callerName: _auth.currentUser!.displayName ?? 'You',
                            receiverId: widget.friendId,
                            receiverName: widget.friendUsername,
                            channelName: provider.chatId,
                          ),
                        ),
                      );
                    }
                  },
                ),
                IconButton(
                  icon: Icon(
                    Icons.call,
                    color: Theme.of(context).colorScheme.primary,
                    size: 24.sp,
                  ),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Voice call feature coming soon!')),
                    );
                  },
                ),
              ],
            ),
            body: Column(
              children: [
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: _firestore
                        .collection('chat_details')
                        .doc(provider.chatId)
                        .collection('messages')
                        .orderBy('timestamp', descending: false)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(child: Text('Error: ${snapshot.error}'));
                      }

                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return Center(
                          child: SizedBox(
                            width: 40.w,
                            height: 40.h,
                            child: CircularProgressIndicator(
                              color: Theme.of(context).colorScheme.primary,
                              strokeWidth: 3.w,
                            ),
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
                                size: 64.sp,
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                              ),
                              SizedBox(height: 16.h),
                              Text(
                                'Start your conversation',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                                  fontSize: 16.sp,
                                ),
                              ),
                              SizedBox(height: 8.h),
                              Text(
                                'Send a message to ${widget.friendUsername}',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                  fontSize: 14.sp,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        provider.scrollToBottom();
                      });

                      return ListView.builder(
                        controller: provider.scrollController,
                        itemCount: snapshot.data!.docs.length,
                        itemBuilder: (context, index) {
                          final messageDoc = snapshot.data!.docs[index];
                          final messageData = messageDoc.data() as Map<String, dynamic>;
                          final isMe = messageData['senderId'] == currentUser.uid;
                          return _buildMessage(provider, messageData, isMe);
                        },
                      );
                    },
                  ),
                ),
                Container(
                  padding: EdgeInsets.all(16.r),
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
                            borderRadius: BorderRadius.circular(24.r),
                            border: Border.all(
                              color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
                            ),
                          ),
                          child: TextField(
                            controller: provider.messageController,
                            style: TextStyle(fontSize: 14.sp),
                            decoration: InputDecoration(
                              hintText: 'Type a message...',
                              hintStyle: TextStyle(fontSize: 14.sp),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 20.w,
                                vertical: 10.h,
                              ),
                              prefixIcon: IconButton(
                                icon: Icon(
                                  Icons.attach_file,
                                  color: Theme.of(context).colorScheme.primary,
                                  size: 22.sp,
                                ),
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('File attachment coming soon!')),
                                  );
                                },
                              ),
                            ),
                            maxLines: 4,
                            minLines: 1,
                            onSubmitted: (_) => _handleSendMessage(provider),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: Icon(Icons.send, color: Colors.white, size: 20.sp),
                          onPressed: () => _handleSendMessage(provider),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
