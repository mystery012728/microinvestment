import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microinvestment/services/push_notification_service.dart';
import 'dart:async';

class VideoCallScreen extends StatefulWidget {
  final String callerId;
  final String callerName;
  final String receiverId;
  final String receiverName;
  final String channelName;

  const VideoCallScreen({
    Key? key,
    required this.callerId,
    required this.callerName,
    required this.receiverId,
    required this.receiverName,
    required this.channelName,
  }) : super(key: key);

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();

  bool _isMuted = false;
  bool _isVideoDisabled = false;
  bool _isFrontCamera = true;
  bool _isSpeakerOn = true;
  bool _callConnected = false;
  DateTime? _callStartTime;

  // Firestore listeners
  StreamSubscription<DocumentSnapshot>? _callDocSub;
  StreamSubscription<QuerySnapshot>? _callerCandSub;
  StreamSubscription<QuerySnapshot>? _calleeCandSub;
  bool _isCaller = false;

  @override
  void initState() {
    super.initState();
    _initRenderers();
    _setupCall();
    _sendCallNotification();
  }

  @override
  void dispose() {
    _hangup(cleanSignal: true);
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }

  Future<void> _initRenderers() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
  }

  Future<void> _setupCall() async {
    // Permissions
    await [Permission.microphone, Permission.camera].request();

    // Create local media
    final Map<String, dynamic> mediaConstraints = {
      'audio': true,
      'video': {
        'facingMode': _isFrontCamera ? 'user' : 'environment',
        'width': {'ideal': 640},
        'height': {'ideal': 480},
        'frameRate': {'ideal': 24},
      }
    };
    _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
    _localRenderer.srcObject = _localStream;

    // Create RTCPeerConnection
    final config = {
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ]
    };
    _pc = await createPeerConnection(config);

    // Add local tracks
    for (var track in _localStream!.getTracks()) {
      await _pc!.addTrack(track, _localStream!);
    }

    // Remote track handler
    _pc!.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        setState(() {
          _remoteStream = event.streams[0];
          _remoteRenderer.srcObject = _remoteStream;
          _callConnected = true;
          _callStartTime = DateTime.now();
        });
      }
    };

    // ICE candidates to Firestore
    final callDoc = _firestore.collection('webrtc_calls').doc(widget.channelName);
    final callerCandidates = callDoc.collection('callerCandidates');
    final calleeCandidates = callDoc.collection('calleeCandidates');

    _pc!.onIceCandidate = (RTCIceCandidate cand) {
      if (cand.candidate == null) return;
      final data = {
        'candidate': cand.candidate,
        'sdpMid': cand.sdpMid,
        'sdpMLineIndex': cand.sdpMLineIndex,
        'ts': FieldValue.serverTimestamp(),
      };
      (_isCaller ? callerCandidates : calleeCandidates).add(data);
    };

    // Determine role: caller if no doc, else callee
    final snapshot = await callDoc.get();
    if (!snapshot.exists) {
      _isCaller = true;
      // Create offer
      final offer = await _pc!.createOffer();
      await _pc!.setLocalDescription(offer);
      await callDoc.set({
        'offer': {'sdp': offer.sdp, 'type': offer.type},
        'callerId': widget.callerId,
        'callerName': widget.callerName,
        'receiverId': widget.receiverId,
        'receiverName': widget.receiverName,
        'status': 'calling',
        'createdAt': FieldValue.serverTimestamp(),
        'type': 'video_call',
      });

      // Listen for answer
      _callDocSub = callDoc.snapshots().listen((doc) async {
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) return;
        final currentRemote = await _pc!.getRemoteDescription();
        if (data['answer'] != null && currentRemote == null) {
          final answer = data['answer'] as Map<String, dynamic>;
          final sdp = RTCSessionDescription(answer['sdp'], answer['type']);
          await _pc!.setRemoteDescription(sdp);
        }
      });

      // Listen for callee ICE
      _calleeCandSub = calleeCandidates.snapshots().listen((snap) async {
        for (final doc in snap.docChanges) {
          if (doc.type == DocumentChangeType.added) {
            final cand = doc.doc.data() as Map<String, dynamic>;
            await _pc!.addCandidate(RTCIceCandidate(
              cand['candidate'],
              cand['sdpMid'],
              cand['sdpMLineIndex'],
            ));
          }
        }
      });
    } else {
      _isCaller = false;
      // Callee: set remote offer, create answer
      final data = snapshot.data() as Map<String, dynamic>;
      final offer = data['offer'] as Map<String, dynamic>;
      await _pc!.setRemoteDescription(
          RTCSessionDescription(offer['sdp'], offer['type']));

      final answer = await _pc!.createAnswer();
      await _pc!.setLocalDescription(answer);
      await callDoc.update({'answer': {'sdp': answer.sdp, 'type': answer.type}, 'status': 'connected'});

      // Listen for caller ICE
      _callerCandSub = callerCandidates.snapshots().listen((snap) async {
        for (final doc in snap.docChanges) {
          if (doc.type == DocumentChangeType.added) {
            final cand = doc.doc.data() as Map<String, dynamic>;
            await _pc!.addCandidate(RTCIceCandidate(
              cand['candidate'],
              cand['sdpMid'],
              cand['sdpMLineIndex'],
            ));
          }
        }
      });

      // Also watch call doc for end
      _callDocSub = callDoc.snapshots().listen((doc) {
        final d = doc.data() as Map<String, dynamic>?;
        if (d != null && d['status'] == 'ended') {
          _endCall();
        }
      });
    }
  }

  Future<void> _sendCallNotification() async {
    try {
      // Store call information in Firestore
      await _firestore.collection('video_calls').doc(widget.channelName).set({
        'callerId': widget.callerId,
        'callerName': widget.callerName,
        'receiverId': widget.receiverId,
        'receiverName': widget.receiverName,
        'channelName': widget.channelName,
        'status': 'calling',
        'startTime': FieldValue.serverTimestamp(),
        'type': 'video_call',
      });

      // Send push notification to receiver
      final receiverDoc = await _firestore.collection('users').doc(widget.receiverId).get();
      final receiverData = receiverDoc.data();
      final String? fcmToken = receiverData?['user_fcm_token'];

      if (fcmToken != null && fcmToken.isNotEmpty) {
        await PushNotificationService.sendToToken(
          deviceToken: fcmToken,
          title: '${widget.callerName} is calling…',
          body: 'Tap to join the video call',
          data: {
            'type': 'incoming_call',
            'channelName': widget.channelName,
            'callerId': widget.callerId,
            'callerName': widget.callerName,
            'receiverId': widget.receiverId,
            'receiverName': widget.receiverName,
          },
          androidChannelId: 'microinvestment_channel',
          clickAction: 'FLUTTER_NOTIFICATION_CLICK',
          collapseKey: 'incoming_call_${widget.receiverId}',
        );
      }
    } catch (e) {
      print('Error sending call notification: $e');
    }
  }

  Future<void> _hangup({bool cleanSignal = false}) async {
    try {
      _callDocSub?.cancel();
      _callerCandSub?.cancel();
      _calleeCandSub?.cancel();

      // Update status
      final callDoc = _firestore.collection('webrtc_calls').doc(widget.channelName);
      if (cleanSignal) {
        await callDoc.set({'status': 'ended', 'endTime': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      }

      // Close pc and streams
      await _pc?.close();
      await _localStream?.dispose();
      await _remoteStream?.dispose();
    } catch (_) {}
  }

  void _endCall() {
    Navigator.pop(context);
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
    });
    _localStream?.getAudioTracks().forEach((t) => t.enabled = !_isMuted);
  }

  void _toggleVideo() {
    setState(() {
      _isVideoDisabled = !_isVideoDisabled;
    });
    _localStream?.getVideoTracks().forEach((t) => t.enabled = !_isVideoDisabled);
  }

  void _switchCamera() {
    setState(() {
      _isFrontCamera = !_isFrontCamera;
    });
    for (var videoTrack in _localStream?.getVideoTracks() ?? []) {
      Helper.switchCamera(videoTrack);
    }
  }

  void _toggleSpeaker() {
    setState(() {
      _isSpeakerOn = !_isSpeakerOn;
    });
    // flutter_webrtc routes audio automatically; optional control via setSpeakerphoneOn
    Helper.setSpeakerphoneOn(_isSpeakerOn);
  }

  String _getCallDuration() {
    if (_callStartTime == null) return "Connecting...";
    final duration = DateTime.now().difference(_callStartTime!);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return "${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";
  }

  Widget _buildLocalPreview() {
    if (_isVideoDisabled || _localStream == null) {
      return Container(
        width: 120,
        height: 160,
        decoration: BoxDecoration(
          color: Colors.black87,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: Text(
                widget.callerName.isNotEmpty ? widget.callerName[0].toUpperCase() : 'Y',
                style: const TextStyle(fontSize: 24, color: Colors.white),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You',
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: 120,
      height: 160,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: RTCVideoView(_localRenderer, mirror: true),
      ),
    );
  }

  Widget _buildRemoteVideo() {
    if (_remoteStream == null) {
      return Container(
        width: double.infinity,
        height: double.infinity,
        color: Colors.black87,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 50,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: Text(
                widget.receiverName.isNotEmpty ? widget.receiverName[0].toUpperCase() : 'R',
                style: const TextStyle(fontSize: 40, color: Colors.white),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _callConnected ? widget.receiverName : "Calling ${widget.receiverName}...",
              style: const TextStyle(fontSize: 20, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              _getCallDuration(),
              style: const TextStyle(fontSize: 16, color: Colors.white70),
            ),
          ],
        ),
      );
    }

    return RTCVideoView(_remoteRenderer);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Remote video (full screen)
          _buildRemoteVideo(),

          // Local video (small preview)
          Positioned(
            top: 80,
            right: 20,
            child: _buildLocalPreview(),
          ),

          // Call duration
          if (_callConnected)
            Positioned(
              top: 60,
              left: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  _getCallDuration(),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
            ),

          // Controls
          Positioned(
            bottom: 100,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Mute button
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isMuted ? Colors.red : Colors.white24,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: _toggleMute,
                    icon: Icon(
                      _isMuted ? Icons.mic_off : Icons.mic,
                      color: Colors.white,
                    ),
                  ),
                ),

                // Video button
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isVideoDisabled ? Colors.red : Colors.white24,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: _toggleVideo,
                    icon: Icon(
                      _isVideoDisabled ? Icons.videocam_off : Icons.videocam,
                      color: Colors.white,
                    ),
                  ),
                ),

                // End call button
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: _endCall,
                    icon: const Icon(
                      Icons.call_end,
                      color: Colors.white,
                    ),
                  ),
                ),

                // Switch camera button
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: Colors.white24,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: _switchCamera,
                    icon: const Icon(
                      Icons.flip_camera_ios,
                      color: Colors.white,
                    ),
                  ),
                ),

                // Speaker button
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isSpeakerOn ? Colors.blue : Colors.white24,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: _toggleSpeaker,
                    icon: Icon(
                      _isSpeakerOn ? Icons.volume_up : Icons.volume_off,
                      color: Colors.white,
                    ),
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
