import 'package:flutter/widgets.dart';
import '../../../../domain/models/partner/partner_link.dart';

/// Holds active `Me / <Partner>` context with Q18 safety guardrails:
/// resets to `Me` on cold start or after 15 minutes in the background.
class PartnerContextController extends ChangeNotifier {
  PartnerContextController({
    Duration backgroundResetTimeout = const Duration(minutes: 15),
    DateTime Function()? clock,
  })  : _backgroundResetTimeout = backgroundResetTimeout,
        _clock = clock ?? DateTime.now;

  final Duration _backgroundResetTimeout;
  final DateTime Function() _clock;

  PartnerLink? _activePartner;
  DateTime? _backgroundedAt;

  /// `null` means viewing/managing the signed-in owner's own local vault (`Me`).
  PartnerLink? get activePartner => _activePartner;
  bool get isViewingPartner => _activePartner != null;
  String get activeOwnerLabel => _activePartner?.peerDisplayName ?? 'me';

  void selectMe() {
    if (_activePartner == null) return;
    _activePartner = null;
    notifyListeners();
  }

  void selectPartner(PartnerLink link) {
    if (!link.isActive || !link.isIncomingPartner) return;
    if (_activePartner?.id == link.id) return;
    _activePartner = link;
    notifyListeners();
  }

  /// Drops back to `Me` if the previously selected link was revoked or removed.
  void reconcileLinks(List<PartnerLink> activeIncoming) {
    final current = _activePartner;
    if (current == null) return;
    final stillActive = activeIncoming.where((l) => l.id == current.id).toList();
    if (stillActive.isEmpty) {
      _activePartner = null;
      notifyListeners();
    } else {
      _activePartner = stillActive.first;
      notifyListeners();
    }
  }

  void handleLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _backgroundedAt ??= _clock();
      return;
    }
    if (state == AppLifecycleState.resumed) {
      final pausedAt = _backgroundedAt;
      _backgroundedAt = null;
      if (pausedAt != null &&
          _activePartner != null &&
          _clock().difference(pausedAt) >= _backgroundResetTimeout) {
        _activePartner = null;
        notifyListeners();
      }
    }
  }
}
