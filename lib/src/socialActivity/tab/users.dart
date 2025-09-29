import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microinvestment/services/push_notification_service.dart';
import 'dart:typed_data';

class UsersTab extends StatefulWidget {
  const UsersTab({super.key});

  @override
  State<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<UsersTab> with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final Set<String> _pendingRequests = {};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadPendingRequests();
  }

  Future<void> _loadPendingRequests() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      final requestsSnapshot = await FirebaseFirestore.instance
          .collection('requests')
          .where('fromUserId', isEqualTo: currentUser.uid)
          .where('status', isEqualTo: 'pending')
          .get();

      setState(() {
        _pendingRequests.clear();
        for (var doc in requestsSnapshot.docs) {
          final data = doc.data();
          _pendingRequests.add(data['toUserId']);
        }
      });
    } catch (e) {
      print('Error loading pending requests: $e');
    }
  }

  Future<String?> _getUserFcmToken(String userId) async {
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
      final data = doc.data();
      return data != null ? (data['user_fcm_token'] as String? ?? '') : '';
    } catch (e) {
      print('Error fetching user FCM token: $e');
      return '';
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _sendFriendRequest(String toUserId, String toUserToken, String toUsername) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      final currentUserDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();

      final currentUserData = currentUserDoc.data();
      final fromUsername = currentUserData?['username'] ?? 'Unknown User';

      final existingRequest = await FirebaseFirestore.instance
          .collection('requests')
          .where('fromUserId', isEqualTo: currentUser.uid)
          .where('toUserId', isEqualTo: toUserId)
          .get();

      if (existingRequest.docs.isNotEmpty) {
        _showSnackBar('Friend request already sent!', true);
        return;
      }

      await FirebaseFirestore.instance.collection('requests').add({
        'fromUserId': currentUser.uid,
        'fromUsername': fromUsername,
        'toUserId': toUserId,
        'toUsername': toUsername,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      setState(() {
        _pendingRequests.add(toUserId);
      });

      String targetToken = toUserToken;
      if (targetToken.isEmpty) {
        targetToken = await _getUserFcmToken(toUserId) ?? '';
      }

      if (targetToken.isEmpty) {
        _showSnackBar('Could not send notification: recipient token unavailable', true);
      } else {
        await _sendFCMNotification(
          targetToken,
          'New Friend Request',
          '$fromUsername sent you a friend request',
          {
            'type': 'friend_request',
            'fromUserId': currentUser.uid,
            'fromUsername': fromUsername,
            'toUserId': toUserId,
            'toUsername': toUsername,
          },
        );
      }

      _showSnackBar('Friend request sent to $toUsername!', false);
    } catch (e) {
      print('Error sending friend request: $e');
      _showSnackBar('Failed to send friend request', true);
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

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          // Search Bar
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
              ),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase();
                });
              },
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search users...',
                hintStyle: const TextStyle(fontSize: 15),
                prefixIcon: Icon(
                  Icons.search,
                  color: Theme.of(context).colorScheme.primary,
                  size: 16,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.clear, size: 16),
                  onPressed: () {
                    setState(() {
                      _searchController.clear();
                      _searchQuery = '';
                    });
                  },
                )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Users List Header
          Row(
            children: [
              Icon(
                Icons.people,
                color: Theme.of(context).colorScheme.primary,
                size: 14,
              ),
              const SizedBox(width: 4),
              Text(
                'All Users',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 12,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          // Users List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .orderBy('username')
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

                final currentUserId = FirebaseAuth.instance.currentUser?.uid;
                final filteredDocs = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final username = data['username']?.toString().toLowerCase() ?? '';
                  final email = data['email']?.toString().toLowerCase() ?? '';
                  final uid = data['uid']?.toString() ?? '';

                  if (uid == currentUserId) return false;

                  if (_searchQuery.isNotEmpty) {
                    return username.contains(_searchQuery) ||
                        email.contains(_searchQuery);
                  }
                  return true;
                }).toList();

                if (filteredDocs.isEmpty) {
                  return _buildEmptyWidget(isFiltered: true);
                }

                return ListView.separated(
                  itemCount: filteredDocs.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final userData = filteredDocs[index].data() as Map<String, dynamic>;
                    return _buildUserCard(userData, context);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> userData, BuildContext context) {
    final username = userData['username'] ?? 'Unknown User';
    final email = userData['email'] ?? 'No email';
    final userId = userData['uid'] ?? '';
    final fcmToken = userData['user_fcm_token'] ?? '';
    final createdAt = userData['createdAt'] as Timestamp?;
    final isRequestPending = _pendingRequests.contains(userId);

    return Container(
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
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(userId)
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
                          username.isNotEmpty ? username[0].toUpperCase() : 'U',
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

            const SizedBox(width: 8),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    username,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Icons.email_outlined,
                        size: 10,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          email,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                            fontSize: 10,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (createdAt != null) ...[
                    const SizedBox(height: 1),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 10,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          'Joined ${_formatDate(createdAt.toDate())}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Capsules Column
            Column(
              children: [
                // Investor Badge Capsule
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                    ),
                  ),
                  child: Text(
                    'Investor',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 9,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),

                const SizedBox(height: 4),

                // Send Request Button Capsule
                InkWell(
                  onTap: isRequestPending
                      ? null
                      : () => _sendFriendRequest(userId, fcmToken, username),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: isRequestPending
                          ? Colors.grey.withOpacity(0.3)
                          : Theme.of(context).colorScheme.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isRequestPending ? Icons.hourglass_empty : Icons.person_add,
                          size: 10,
                          color: isRequestPending
                              ? Colors.grey.shade600
                              : Colors.white,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          isRequestPending ? 'SENT' : 'ADD',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w600,
                            color: isRequestPending
                                ? Colors.grey.shade600
                                : Colors.white,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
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
          'Loading users...',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyWidget({bool isFiltered = false}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          isFiltered ? Icons.search_off : Icons.people_outline,
          size: 40,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
        ),
        const SizedBox(height: 8),
        Text(
          isFiltered ? 'No users found' : 'No users available',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isFiltered
              ? 'Try adjusting your search criteria'
              : 'Be the first to join the community!',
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
    } else if (difference < 365) {
      final months = (difference / 30).floor();
      return months == 1 ? '1 month ago' : '$months months ago';
    } else {
      final years = (difference / 365).floor();
      return years == 1 ? '1 year ago' : '$years years ago';
    }
  }
}
