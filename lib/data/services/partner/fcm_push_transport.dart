import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../../../core/platform/runtime_platform.dart';
import 'partner_push_transport.dart';

/// Top-level background handler invoked when an opaque FCM wakeup arrives while terminated.
@pragma('vm:entry-point')
Future<void> jalAushadhiFcmBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (e) {
    if (kDebugMode) {
      debugPrint('FCM background init skipped: $e');
    }
  }
}

/// Android FCM HTTP v1 opaque wakeup transport using Firebase Installation IDs (FID).
class FcmPushTransport implements PartnerPushTransport {
  FcmPushTransport();

  final StreamController<PartnerWakeupEvent> _controller =
      StreamController<PartnerWakeupEvent>.broadcast();
  final StreamController<String> _registrationController =
      StreamController<String>.broadcast();

  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedSub;
  StreamSubscription<String>? _registeredSub;
  String? _latestFid;
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized || !RuntimePlatform.isAndroid) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(jalAushadhiFcmBackgroundHandler);
      _foregroundSub = FirebaseMessaging.onMessage.listen(_forwardMessage);
      _openedSub = FirebaseMessaging.onMessageOpenedApp.listen(_forwardMessage);
      _registeredSub = FirebaseMessaging.instance.onRegistered.listen((fid) {
        final clean = fid.trim();
        if (clean.isEmpty) return;
        _latestFid = clean;
        if (!_registrationController.isClosed) {
          _registrationController.add(clean);
        }
      });
      await FirebaseMessaging.instance.register();
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        _forwardMessage(initial);
      }
      _initialized = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FcmPushTransport init skipped: $e');
      }
    }
  }

  void _forwardMessage(RemoteMessage message) {
    final event = PartnerWakeupEvent.tryParse(message.data);
    if (event != null && !_controller.isClosed) {
      _controller.add(event);
    }
  }

  @override
  Future<String?> getToken() async {
    if (!_initialized) {
      await initialize();
    }
    if (_latestFid != null) return _latestFid;
    if (!_initialized) return null;
    try {
      return await _registrationController.stream.first
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FcmPushTransport FID registration wait timed out: $e');
      }
      return _latestFid;
    }
  }

  @override
  Stream<String> get onRegistrationChanged => _registrationController.stream;

  @override
  Stream<PartnerWakeupEvent> get onWakeup => _controller.stream;

  @override
  Future<void> dispose() async {
    await _foregroundSub?.cancel();
    await _openedSub?.cancel();
    await _registeredSub?.cancel();
    await _registrationController.close();
    await _controller.close();
  }
}
