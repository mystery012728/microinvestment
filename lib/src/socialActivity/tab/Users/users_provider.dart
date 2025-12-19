import 'dart:async';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:microinvestment/services/push_notification_service.dart';
import 'users_model.dart';

class UsersProvider with ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  User? _currentUser;
  List<UserModel> _users = [];
  String _searchQuery = '';
  bool _isLoading = false;
  final Set<String> _pendingRequests = {};
  StreamSubscription? _usersSubscription;
  StreamSubscription? _requestsSubscription;
  final Map<String, StreamSubscription> _profileSubscriptions = {};
  final Map<String, Uint8List?> _profileImages = {};

  User? get currentUser => _currentUser;
  List<UserModel> get users => _users;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  Set<String> get pendingRequests => _pendingRequests;

  List<UserModel> get filteredUsers {
    if (_searchQuery.isEmpty) return _users;
    return _users.where((user) {
      return user.username.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          user.email.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  UsersProvider() {
    _currentUser = _auth.currentUser;
    _auth.authStateChanges().listen((user) {
      _currentUser = user;
      if (user != null) {
        initializeListener();
      } else {
        _disposeListeners();
      }
      notifyListeners();
    });
  }

  void initializeListener() {
    if (_currentUser == null) return;
    _isLoading = true;
    notifyListeners();

    // Listen to users collection
    _usersSubscription?.cancel();
    _usersSubscription = _firestore
        .collection('users')
        .orderBy('username')
        .snapshots()
        .listen((snapshot) {
      _users = snapshot.docs
          .map((doc) => UserModel.fromFirestore(doc.data()))
          .where((user) => user.uid != _currentUser!.uid) // Exclude current user
          .toList();

      _isLoading = false;
      notifyListeners();

      // Listen to profile images
      for (var user in _users) {
        _listenToProfileImage(user.uid);
      }
    }, onError: (error) {
      debugPrint('Error loading users: $error');
      _isLoading = false;
      notifyListeners();
    });

    // Listen to pending requests
    _loadPendingRequests();
  }

  void _loadPendingRequests() {
    if (_currentUser == null) return;
    _requestsSubscription?.cancel();
    _requestsSubscription = _firestore
        .collection('requests')
        .where('fromUserId', isEqualTo: _currentUser!.uid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen((snapshot) {
      _pendingRequests.clear();
      for (var doc in snapshot.docs) {
        final data = doc.data();
        _pendingRequests.add(data['toUserId'] ?? '');
      }
      notifyListeners();
    });
  }

  void _listenToProfileImage(String userId) {
    _profileSubscriptions[userId]?.cancel();
    _profileSubscriptions[userId] = _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final data = snapshot.data() as Map<String, dynamic>;
        final dynamic bytesField = data['user_profile_image_bytes'];
        Uint8List? imageBytes;

        if (bytesField is Uint8List) {
          imageBytes = bytesField;
        } else if (bytesField is Blob) {
          imageBytes = bytesField.bytes;
        } else if (bytesField is List) {
          imageBytes = Uint8List.fromList(List<int>.from(bytesField));
        }

        _profileImages[userId] = imageBytes;
        notifyListeners();
      }
    });
  }

  void updateSearchQuery(String query) {
    _searchQuery = query.toLowerCase();
    notifyListeners();
  }

  bool isPendingRequest(String userId) {
    return _pendingRequests.contains(userId);
  }

  ImageProvider? getUserProfileImage(String userId) {
    final imageBytes = _profileImages[userId];
    return imageBytes != null ? MemoryImage(imageBytes) : null;
  }

  Future<void> sendFriendRequest(
      String toUserId,
      String toUserToken,
      String toUsername,
      BuildContext context,
      ) async {
    if (_currentUser == null) return;
    try {
      // Get current user data
      final currentUserDoc = await _firestore
          .collection('users')
          .doc(_currentUser!.uid)
          .get();
      final currentUserData = currentUserDoc.data();
      final fromUsername = currentUserData?['username'] ?? 'Unknown User';

      // Check if request already exists
      final existingRequest = await _firestore
          .collection('requests')
          .where('fromUserId', isEqualTo: _currentUser!.uid)
          .where('toUserId', isEqualTo: toUserId)
          .get();

      if (existingRequest.docs.isNotEmpty) {
        _showSnackBar(context, 'Friend request already sent!', true);
        return;
      }

      // Create friend request
      await _firestore.collection('requests').add({
        'fromUserId': _currentUser!.uid,
        'fromUsername': fromUsername,
        'toUserId': toUserId,
        'toUsername': toUsername,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      _pendingRequests.add(toUserId);
      notifyListeners();

      // Get FCM token if not provided
      String targetToken = toUserToken;
      if (targetToken.isEmpty) {
        targetToken = await _getUserFcmToken(toUserId);
      }

      // Send FCM notification
      if (targetToken.isNotEmpty) {
        await _sendFCMNotification(
          targetToken,
          'New Friend Request',
          '$fromUsername sent you a friend request',
          {
            'type': 'friend_request',
            'fromUserId': _currentUser!.uid,
            'fromUsername': fromUsername,
            'toUserId': toUserId,
            'toUsername': toUsername,
          },
        );
      }

      _showSnackBar(context, 'Friend request sent to $toUsername!', false);
    } catch (e) {
      debugPrint('Error sending friend request: $e');
      _showSnackBar(context, 'Failed to send friend request', true);
    }
  }

  Future<String> _getUserFcmToken(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      final data = doc.data();
      return data?['user_fcm_token'] ?? '';
    } catch (e) {
      debugPrint('Error fetching user FCM token: $e');
      return '';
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
        debugPrint('FCM notification sent successfully');
      } else {
        debugPrint('Failed to send FCM notification: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error sending FCM notification: $e');
    }
  }

  void _showSnackBar(BuildContext context, String message, bool isError) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              size: 20,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _disposeListeners() {
    _usersSubscription?.cancel();
    _requestsSubscription?.cancel();
    for (var sub in _profileSubscriptions.values) {
      sub.cancel();
    }
    _profileSubscriptions.clear();
    _profileImages.clear();
    _users = [];
    _pendingRequests.clear();
  }

  @override
  void dispose() {
    _disposeListeners();
    super.dispose();
  }
}
