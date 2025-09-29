import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microinvestment/services/push_notification_service.dart';
import 'dart:typed_data';

class RequestsTab extends StatefulWidget {
  const RequestsTab({super.key});

  @override
  State<RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends State<RequestsTab> with AutomaticKeepAliveClientMixin {

  @override
  bool get wantKeepAlive => true;

  Future<void> _handleRequest(
      String requestId,
      String action,
      String fromUserId,
      String fromUsername,
      ) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      final currentUserDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();

      final currentUserData = currentUserDoc.data();
      final currentUsername = currentUserData?['username'] ?? 'Unknown User';

      await FirebaseFirestore.instance
          .collection('requests')
          .doc(requestId)
          .update({
        'status': action,
        'respondedAt': FieldValue.serverTimestamp(),
      });

      if (action == 'accepted') {
        final batch = FirebaseFirestore.instance.batch();

        final currentUserFriendRef = FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .collection('my_friends')
            .doc(fromUserId);

        batch.set(currentUserFriendRef, {
          'friendId': fromUserId,
          'friendUsername': fromUsername,
          'createdAt': FieldValue.serverTimestamp(),
        });

        final senderFriendRef = FirebaseFirestore.instance
            .collection('users')
            .doc(fromUserId)
            .collection('my_friends')
            .doc(currentUser.uid);

        batch.set(senderFriendRef, {
          'friendId': currentUser.uid,
          'friendUsername': currentUsername,
          'createdAt': FieldValue.serverTimestamp(),
        });

        await batch.commit();
      }

      await _sendResponseNotification(
        toUserId: fromUserId,
        action: action,
        responderUsername: currentUsername,
        responderId: currentUser.uid,
        requestId: requestId,
      );

      _showSnackBar(
          'Friend request ${action == 'accepted' ? 'accepted' : 'declined'}!',
          false
      );
    } catch (e) {
      print('Error handling request: $e');
      _showSnackBar('Failed to ${action == 'accepted' ? 'accept' : 'decline'} request', true);
    }
  }

  Future<void> _sendResponseNotification({
    required String toUserId,
    required String action,
    required String responderUsername,
    required String responderId,
    required String requestId,
  }) async {
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(toUserId)
          .get();

      final userData = userDoc.data();
      final String? fcmToken = userData?['user_fcm_token'] as String?;

      if (fcmToken == null || fcmToken.isEmpty) {
        _showSnackBar('Could not send notification: recipient token unavailable', true);
        return;
      }

      final title = action == 'accepted'
          ? 'Friend Request Accepted!'
          : 'Friend Request Declined';
      final body = action == 'accepted'
          ? '$responderUsername accepted your friend request'
          : '$responderUsername declined your friend request';

      await _sendFCMNotification(
        fcmToken,
        title,
        body,
        {
          'type': 'friend_request_response',
          'action': action,
          'responderUsername': responderUsername,
          'responderId': responderId,
          'requestId': requestId,
          'toUserId': toUserId,
        },
      );
    } catch (e) {
      print('Error sending response notification: $e');
    }
  }

  Future<void> _sendFCMNotification(
      String fcmToken,
      String title,
      String body,
      Map<String, dynamic> data,
      ) async {
    try {
      final response = await PushNotificationService.sendToToken(
        deviceToken: fcmToken,
        title: title,
        body: body,
        data: data,
        androidChannelId: 'microinvestment_channel',
        clickAction: 'FLUTTER_NOTIFICATION_CLICK',
      );
      if (response.statusCode == 200) {
        print('FCM v1 notification sent successfully');
      } else {
        print('Failed to send FCM v1 notification: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      print('Error sending FCM v1 notification: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return Center(
        child: Text(
          'Please log in to view requests',
          style: TextStyle(fontSize: 12),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('requests')
                  .where('toUserId', isEqualTo: currentUser.uid)
                  .where('status', isEqualTo: 'pending')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _buildErrorWidget('Something went wrong');
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return _buildLoadingWidget();
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _buildEmptyWidget();
                }

                return ListView.separated(
                  itemCount: snapshot.data!.docs.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final requestDoc = snapshot.data!.docs[index];
                    final requestData = requestDoc.data() as Map<String, dynamic>;
                    return _buildSwipeableRequestCard(requestDoc.id, requestData);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwipeableRequestCard(String requestId, Map<String, dynamic> requestData) {
    final fromUsername = requestData['fromUsername'] ?? 'Unknown User';
    final fromUserId = requestData['fromUserId'] ?? '';
    final createdAt = requestData['createdAt'] as Timestamp?;

    return Dismissible(
      key: Key(requestId),
      direction: DismissDirection.horizontal,
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          // Swipe left to decline
          await _handleRequest(requestId, 'declined', fromUserId, fromUsername);
          return true;
        } else if (direction == DismissDirection.startToEnd) {
          // Swipe right to accept
          await _handleRequest(requestId, 'accepted', fromUserId, fromUsername);
          return true;
        }
        return false;
      },
      background: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.green.shade400, Colors.green.shade600],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Icon(
              Icons.check_circle,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              'ACCEPT',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.red.shade600, Colors.red.shade400],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'DECLINE',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.cancel,
              color: Colors.white,
              size: 20,
            ),
          ],
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Left green strip
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 3,
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(6),
                    bottomLeft: Radius.circular(6),
                  ),
                ),
              ),
            ),
            // Right red strip
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 3,
                decoration: BoxDecoration(
                  color: Colors.green,
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(6),
                    bottomRight: Radius.circular(6),
                  ),
                ),
              ),
            ),
            // Main content
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(fromUserId)
                        .snapshots(),
                    builder: (context, snap) {
                      Uint8List? imageBytes;
                      if (snap.hasData && snap.data!.exists) {
                        final data = snap.data!.data() as Map<String, dynamic>;
                        final dynamic bytesField = data['user_profile_image_bytes'];
                        if (bytesField is Uint8List) {
                          imageBytes = bytesField;
                        } else if (bytesField is Blob) {
                          imageBytes = bytesField.bytes;
                        } else if (bytesField is List<int>) {
                          imageBytes = Uint8List.fromList(bytesField);
                        } else if (bytesField is List<dynamic>) {
                          final casted = bytesField.whereType<int>().toList();
                          if (casted.isNotEmpty) imageBytes = Uint8List.fromList(casted);
                        }
                      }
                      return CircleAvatar(
                        radius: 16,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundImage: imageBytes != null ? MemoryImage(imageBytes) : null,
                        child: imageBytes == null
                            ? Text(
                                fromUsername.isNotEmpty ? fromUsername[0].toUpperCase() : 'U',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              )
                            : null,
                      );
                    },
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fromUsername,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'wants to be your friend',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                            fontSize: 10,
                          ),
                        ),
                        if (createdAt != null) ...[
                          const SizedBox(height: 1),
                          Text(
                            _formatDate(createdAt.toDate()),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Swipe hint
                  Column(
                    children: [
                      Icon(
                        Icons.swipe,
                        size: 16,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Swipe',
                        style: TextStyle(
                          fontSize: 8,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingWidget() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircularProgressIndicator(
          color: Theme.of(context).colorScheme.primary,
          strokeWidth: 2,
        ),
        const SizedBox(height: 8),
        Text(
          'Loading requests...',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyWidget() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.person_add_disabled,
          size: 40,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
        ),
        const SizedBox(height: 8),
        Text(
          'No Friend Requests',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'You have no pending friend requests',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
            fontSize: 10,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildErrorWidget(String message) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.error_outline,
          size: 40,
          color: Colors.red.withOpacity(0.7),
        ),
        const SizedBox(height: 8),
        Text(
          'Error',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Colors.red.withOpacity(0.8),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          message,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontSize: 10,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  void _showSnackBar(String message, bool isError) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(isError ? Icons.error_outline : Icons.check_circle_outline, size: 16),
            const SizedBox(width: 4),
            Expanded(child: Text(message, style: const TextStyle(fontSize: 11))),
          ],
        ),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date).inDays;

    if (difference == 0) {
      return 'Today';
    } else if (difference == 1) {
      return 'Yesterday';
    } else if (difference < 7) {
      return '$difference days ago';
    } else if (difference < 30) {
      final weeks = (difference / 7).floor();
      return weeks == 1 ? '1 week ago' : '$weeks weeks ago';
    } else {
      final years = (difference / 365).floor();
      return years == 1 ? '1 year ago' : '$years years ago';
    }
  }
}
