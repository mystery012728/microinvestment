import 'dart:async';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:microinvestment/services/push_notification_service.dart';
import 'requests_model.dart';

class RequestsProvider with ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  User? _currentUser;
  List<RequestModel> _requests = [];
  bool _isLoading = false;
  StreamSubscription? _requestsSubscription;
  final Map<String, StreamSubscription> _profileSubscriptions = {};
  final Map<String, Uint8List?> _profileImages = {};

  User? get currentUser => _currentUser;
  List<RequestModel> get requests => _requests;
  bool get isLoading => _isLoading;

  RequestsProvider() {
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

    _requestsSubscription?.cancel();
    _requestsSubscription = _firestore
        .collection('requests')
        .where('toUserId', isEqualTo: _currentUser!.uid)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((snapshot) {
      _requests = snapshot.docs
          .map((doc) => RequestModel.fromFirestore(doc.id, doc.data()))
          .toList();

      _isLoading = false;
      notifyListeners();

      // Listen to profile images
      for (var request in _requests) {
        _listenToProfileImage(request.fromUserId);
      }
    }, onError: (error) {
      debugPrint('Error loading requests: $error');
      _isLoading = false;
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

  ImageProvider? getUserProfileImage(String userId) {
    final imageBytes = _profileImages[userId];
    return imageBytes != null ? MemoryImage(imageBytes) : null;
  }

  Future<void> handleRequest(
      String requestId,
      String action,
      String fromUserId,
      String fromUsername,
      BuildContext context,
      ) async {
    if (_currentUser == null) return;

    try {
      final currentUserDoc = await _firestore
          .collection('users')
          .doc(_currentUser!.uid)
          .get();

      final currentUserData = currentUserDoc.data();
      final currentUsername = currentUserData?['username'] ?? 'Unknown User';

      await _firestore.collection('requests').doc(requestId).update({
        'status': action,
        'respondedAt': FieldValue.serverTimestamp(),
      });

      if (action == 'accepted') {
        final batch = _firestore.batch();

        final currentUserFriendRef = _firestore
            .collection('users')
            .doc(_currentUser!.uid)
            .collection('my_friends')
            .doc(fromUserId);

        batch.set(currentUserFriendRef, {
          'friendId': fromUserId,
          'friendUsername': fromUsername,
          'createdAt': FieldValue.serverTimestamp(),
        });

        final senderFriendRef = _firestore
            .collection('users')
            .doc(fromUserId)
            .collection('my_friends')
            .doc(_currentUser!.uid);

        batch.set(senderFriendRef, {
          'friendId': _currentUser!.uid,
          'friendUsername': currentUsername,
          'createdAt': FieldValue.serverTimestamp(),
        });

        await batch.commit();
      }

      await _sendResponseNotification(
        toUserId: fromUserId,
        action: action,
        responderUsername: currentUsername,
        responderId: _currentUser!.uid,
        requestId: requestId,
      );

      _showSnackBar(
        context,
        'Friend request ${action == 'accepted' ? 'accepted' : 'declined'}!',
        false,
      );
    } catch (e) {
      debugPrint('Error handling request: $e');
      _showSnackBar(
        context,
        'Failed to ${action == 'accepted' ? 'accept' : 'decline'} request',
        true,
      );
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
      final userDoc = await _firestore.collection('users').doc(toUserId).get();
      final userData = userDoc.data();
      final String? fcmToken = userData?['user_fcm_token'] as String?;

      if (fcmToken == null || fcmToken.isEmpty) {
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
      debugPrint('Error sending response notification: $e');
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
    _requestsSubscription?.cancel();
    for (var sub in _profileSubscriptions.values) {
      sub.cancel();
    }
    _profileSubscriptions.clear();
    _profileImages.clear();
    _requests = [];
  }

  @override
  void dispose() {
    _disposeListeners();
    super.dispose();
  }
}
