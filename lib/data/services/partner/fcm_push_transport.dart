import 'dart:async';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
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

/// Android FCM HTTP v1 opaque wakeup transport (zero health text in FCM payloads).
class FcmPushTransport implements PartnerPushTransport {
  FcmPushTransport();

  final StreamController<PartnerWakeupEvent> _controller =
      StreamController<PartnerWakeupEvent>.broadcast();
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedSub;
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized || kIsWeb || !Platform.isAndroid) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(jalAushadhiFcmBackgroundHandler);
      _foregroundSub = FirebaseMessaging.onMessage.listen(_forwardMessage);
      _openedSub = FirebaseMessaging.onMessageOpenedApp.listen(_forwardMessage);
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
    if (!_initialized) return null;
    try {
      // Backend sends FCM HTTP v1 `message.token`; keep token API until FID migration.
      // ignore: deprecated_member_use
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FcmPushTransport getToken failed: $e');
      }
      return null;
    }
  }

  @override
  Stream<PartnerWakeupEvent> get onWakeup => _controller.stream;

  @override
  Future<void> dispose() async {
    await _foregroundSub?.cancel();
    await _openedSub?.cancel();
    await _controller.close();
  }
}
