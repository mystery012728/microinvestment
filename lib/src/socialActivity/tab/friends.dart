import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../chat/chats_screen.dart'; // Import the chat screen

class FriendsTab extends StatefulWidget {
  const FriendsTab({super.key});

  @override
  State<FriendsTab> createState() => _FriendsTabState();
}

class _FriendsTabState extends State<FriendsTab> with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _removeFriend(String friendId, String friendUsername) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final confirmed = await _showConfirmationDialog(
        'Remove Friend',
        'Are you sure you want to remove $friendUsername from your friends list?'
    );

    if (!confirmed) return;

    try {
      final batch = FirebaseFirestore.instance.batch();

      // Remove from current user's friends collection
      final currentUserFriendRef = FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .collection('my_friends')
          .doc(friendId);
      batch.delete(currentUserFriendRef);

      // Remove from friend's friends collection
      final friendUserRef = FirebaseFirestore.instance
          .collection('users')
          .doc(friendId)
          .collection('my_friends')
          .doc(currentUser.uid);
      batch.delete(friendUserRef);

      await batch.commit();
      _showSnackBar('$friendUsername removed from friends', false);
    } catch (e) {
      print('Error removing friend: $e');
      _showSnackBar('Failed to remove friend', true);
    }
  }

  Future<bool> _showConfirmationDialog(String title, String content) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(fontSize: 14),
        ),
        content: Text(
          content,
          style: const TextStyle(fontSize: 12),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancel',
              style: TextStyle(fontSize: 11),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text(
              'Remove',
              style: TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    ) ?? false;
  }

  // Navigate to chat screen
  void _navigateToChat(String friendId, String friendUsername) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          friendId: friendId,
          friendUsername: friendUsername,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      return const Center(
        child: Text(
          'Please log in to view friends',
          style: TextStyle(fontSize: 10),
        ),
      );
    }

    return Column(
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
            style: const TextStyle(fontSize: 11),
            decoration: InputDecoration(
              hintText: 'Search friends...',
              hintStyle: const TextStyle(fontSize: 10),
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
                horizontal: 12,
                vertical: 8,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Friends List
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(currentUser.uid)
                .collection('my_friends')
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

              // Filter friends based on search query
              final filteredDocs = snapshot.data!.docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final username = data['friendUsername']?.toString().toLowerCase() ?? '';
                if (_searchQuery.isNotEmpty) {
                  return username.contains(_searchQuery);
                }
                return true;
              }).toList();

              if (filteredDocs.isEmpty) {
                return _buildEmptyWidget(isFiltered: true);
              }

              return ListView.separated(
                itemCount: filteredDocs.length,
                separatorBuilder: (context, index) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final friendData = filteredDocs[index].data() as Map<String, dynamic>;
                  return _buildFriendCard(friendData);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFriendCard(Map<String, dynamic> friendData) {
    final friendUsername = friendData['friendUsername'] ?? 'Unknown Friend';
    final friendId = friendData['friendId'] ?? '';
    final createdAt = friendData['createdAt'] as Timestamp?; // kept for potential future use

    final currentUser = FirebaseAuth.instance.currentUser;
    final chatId = _generateChatId(currentUser?.uid ?? '', friendId);

    return InkWell(
      onTap: () => _navigateToChat(friendId, friendUsername),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(8),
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
                    .doc(friendId)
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
                            friendUsername.isNotEmpty ? friendUsername[0].toUpperCase() : 'F',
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
                      friendUsername,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('chat_details')
                          .doc(chatId)
                          .collection('messages')
                          .orderBy('timestamp', descending: true)
                          .limit(1)
                          .snapshots(),
                      builder: (context, snapshot) {
                        String subtitle = 'No messages yet';
                        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                          final data = snapshot.data!.docs.first.data() as Map<String, dynamic>;
                          final enc = data['encryptedMessage']?.toString() ?? '';
                          if (enc.isNotEmpty) {
                            subtitle = _decryptForFriend(friendId, enc);
                          }
                        }
                        return Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withOpacity(0.7),
                                fontSize: 10,
                              ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('chat_details')
                    .doc(chatId)
                    .collection('messages')
                    .where('receiverId', isEqualTo: currentUser?.uid)
                    .where('isRead', isEqualTo: false)
                    .snapshots(),
                builder: (context, snapshot) {
                  final unread = snapshot.hasData ? snapshot.data!.docs.length : 0;
                  if (unread <= 0) return const SizedBox.shrink();
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      unread.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _generateChatId(String currentUserId, String friendId) {
    if (currentUserId.isEmpty || friendId.isEmpty) return '';
    return currentUserId.compareTo(friendId) < 0
        ? '${currentUserId}_$friendId'
        : '${friendId}_$currentUserId';
  }

  encrypt.Encrypter _buildEncrypter(String currentUserId, String friendId) {
    final combinedId = currentUserId.compareTo(friendId) < 0
        ? currentUserId + friendId
        : friendId + currentUserId;
    final keyBytes = sha256.convert(utf8.encode(combinedId)).bytes.take(32).toList();
    final key = encrypt.Key(Uint8List.fromList(keyBytes));
    return encrypt.Encrypter(encrypt.AES(key));
  }

  encrypt.IV _buildIv(String currentUserId, String friendId) {
    final combinedId = currentUserId.compareTo(friendId) < 0
        ? currentUserId + friendId
        : friendId + currentUserId;
    final ivBytes = sha256.convert(utf8.encode('$combinedId-iv')).bytes.take(16).toList();
    return encrypt.IV(Uint8List.fromList(ivBytes));
  }

  String _decryptForFriend(String friendId, String encryptedMessage) {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null || encryptedMessage.isEmpty) return '';
      final encrypter = _buildEncrypter(currentUser.uid, friendId);
      final iv = _buildIv(currentUser.uid, friendId);
      final encrypted = encrypt.Encrypted.fromBase64(encryptedMessage);
      return encrypter.decrypt(encrypted, iv: iv);
    } catch (e) {
      return 'Message';
    }
  }

  void _showFriendProfile(String friendUsername) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: Text(
                friendUsername[0].toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                friendUsername,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Full profile functionality coming soon!', style: TextStyle(fontSize: 11)),
            SizedBox(height: 6),
            Text('You\'ll be able to view:', style: TextStyle(fontSize: 10)),
            SizedBox(height: 3),
            Text('• Investment portfolio', style: TextStyle(fontSize: 9)),
            Text('• Activity feed', style: TextStyle(fontSize: 9)),
            Text('• Shared insights', style: TextStyle(fontSize: 9)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close', style: TextStyle(fontSize: 10)),
          ),
        ],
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
        const SizedBox(height: 12),
        Text(
          'Loading friends...',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontSize: 10,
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
          isFiltered ? Icons.search_off : Icons.group_outlined,
          size: 32,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
        ),
        const SizedBox(height: 12),
        Text(
          isFiltered ? 'No friends found' : 'No Friends Yet',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isFiltered
              ? 'Try adjusting your search criteria'
              : 'Start adding friends to build your network!',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
            fontSize: 9,
          ),
          textAlign: TextAlign.center,
        ),
        if (!isFiltered) ...[
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              // Switch to users tab
              DefaultTabController.of(context)?.animateTo(0);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            icon: const Icon(Icons.person_add, size: 12),
            label: const Text('Find Friends', style: TextStyle(fontSize: 10)),
          ),
        ],
      ],
    );
  }

  Widget _buildErrorWidget(String message) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.error_outline,
          size: 32,
          color: Colors.red.withOpacity(0.7),
        ),
        const SizedBox(height: 12),
        Text(
          'Error',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Colors.red.withOpacity(0.8),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontSize: 9,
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
            Icon(isError ? Icons.error_outline : Icons.check_circle_outline, size: 12),
            const SizedBox(width: 4),
            Expanded(child: Text(message, style: const TextStyle(fontSize: 9))),
          ],
        ),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date).inDays;

    if (difference == 0) {
      return 'today';
    } else if (difference == 1) {
      return 'yesterday';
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
