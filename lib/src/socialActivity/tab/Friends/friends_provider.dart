import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:crypto/crypto.dart';
import 'friends_model.dart';

class FriendsProvider with ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  User? _currentUser;
  List<FriendModel> _friends = [];
  String _searchQuery = '';
  bool _isLoading = false;
  StreamSubscription? _friendsSubscription;
  final Map<String, StreamSubscription> _messageSubscriptions = {};
  final Map<String, StreamSubscription> _unreadSubscriptions = {};
  final Map<String, StreamSubscription> _profileSubscriptions = {};
  final Map<String, Uint8List?> _profileImages = {};

  User? get currentUser => _currentUser;
  List<FriendModel> get friends => _friends;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;

  List<FriendModel> get filteredFriends {
    if (_searchQuery.isEmpty) return _friends;
    return _friends.where((friend) {
      return friend.friendUsername.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  FriendsProvider() {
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

    _friendsSubscription?.cancel();
    _friendsSubscription = _firestore
        .collection('users')
        .doc(_currentUser!.uid)
        .collection('my_friends')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((snapshot) {
      _friends = snapshot.docs.map((doc) {
        return FriendModel.fromFirestore(doc.data());
      }).toList();

      _isLoading = false;
      notifyListeners();

      for (var friend in _friends) {
        _listenToMessages(friend.friendId);
        _listenToUnreadCount(friend.friendId);
        _listenToProfileImage(friend.friendId);
      }
    }, onError: (error) {
      debugPrint('Error loading friends: $error');
      _isLoading = false;
      notifyListeners();
    });
  }

  void _listenToMessages(String friendId) {
    final chatId = _generateChatId(_currentUser!.uid, friendId);
    _messageSubscriptions[friendId]?.cancel();
    _messageSubscriptions[friendId] = _firestore
        .collection('chat_details')
        .doc(chatId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .limit(1)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.docs.isNotEmpty) {
        final data = snapshot.docs.first.data();
        final encryptedMessage = data['encryptedMessage']?.toString() ?? '';
        if (encryptedMessage.isNotEmpty) {
          final decryptedMessage = _decryptForFriend(friendId, encryptedMessage);
          final friendIndex = _friends.indexWhere((f) => f.friendId == friendId);
          if (friendIndex != -1) {
            _friends[friendIndex].lastMessage = decryptedMessage;
            notifyListeners();
          }
        }
      }
    });
  }

  void _listenToUnreadCount(String friendId) {
    final chatId = _generateChatId(_currentUser!.uid, friendId);
    _unreadSubscriptions[friendId]?.cancel();
    _unreadSubscriptions[friendId] = _firestore
        .collection('chat_details')
        .doc(chatId)
        .collection('messages')
        .where('receiverId', isEqualTo: _currentUser!.uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
      final friendIndex = _friends.indexWhere((f) => f.friendId == friendId);
      if (friendIndex != -1) {
        _friends[friendIndex].unreadCount = snapshot.docs.length;
        notifyListeners();
      }
    });
  }

  void _listenToProfileImage(String friendId) {
    _profileSubscriptions[friendId]?.cancel();
    _profileSubscriptions[friendId] = _firestore
        .collection('users')
        .doc(friendId)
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

        _profileImages[friendId] = imageBytes;
        notifyListeners();
      }
    });
  }

  void updateSearchQuery(String query) {
    _searchQuery = query.toLowerCase();
    notifyListeners();
  }

  ImageProvider? getFriendProfileImage(String friendId) {
    final imageBytes = _profileImages[friendId];
    return imageBytes != null ? MemoryImage(imageBytes) : null;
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
      if (_currentUser == null || encryptedMessage.isEmpty) return '';
      final encrypter = _buildEncrypter(_currentUser!.uid, friendId);
      final iv = _buildIv(_currentUser!.uid, friendId);
      final encrypted = encrypt.Encrypted.fromBase64(encryptedMessage);
      return encrypter.decrypt(encrypted, iv: iv);
    } catch (e) {
      return 'Message';
    }
  }

  Future<void> removeFriend(String friendId) async {
    if (_currentUser == null) return;
    try {
      final batch = _firestore.batch();
      final currentUserFriendRef = _firestore
          .collection('users')
          .doc(_currentUser!.uid)
          .collection('my_friends')
          .doc(friendId);
      batch.delete(currentUserFriendRef);

      final friendUserRef = _firestore
          .collection('users')
          .doc(friendId)
          .collection('my_friends')
          .doc(_currentUser!.uid);
      batch.delete(friendUserRef);

      await batch.commit();
    } catch (e) {
      debugPrint('Error removing friend: $e');
      rethrow;
    }
  }

  void _disposeListeners() {
    _friendsSubscription?.cancel();
    for (var sub in _messageSubscriptions.values) {
      sub.cancel();
    }
    for (var sub in _unreadSubscriptions.values) {
      sub.cancel();
    }
    for (var sub in _profileSubscriptions.values) {
      sub.cancel();
    }
    _messageSubscriptions.clear();
    _unreadSubscriptions.clear();
    _profileSubscriptions.clear();
    _profileImages.clear();
    _friends = [];
  }

  @override
  void dispose() {
    _disposeListeners();
    super.dispose();
  }
}
