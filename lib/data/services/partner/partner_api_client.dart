import 'dart:async';
import 'dart:convert';
import '../../../core/constants/app_metadata.dart';
import 'auth_token_store.dart';
import 'partner_http_transport.dart';

/// Structured error returned by the Jal Aushadhi Partner API.
class PartnerApiException implements Exception {
  final int statusCode;
  final String code;
  final String message;
  final int? currentRev;
  final Map<String, dynamic>? currentSnapshot;
  final int? retryAfterSeconds;

  const PartnerApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.currentRev,
    this.currentSnapshot,
    this.retryAfterSeconds,
  });

  bool get isConflict => statusCode == 409;
  bool get isPairRevoked => statusCode == 410 && code == 'pair_revoked';
  bool get isUpgradeRequired => statusCode == 426;
  bool get isRateLimited => statusCode == 429;
  bool get isTransient => statusCode == 0 || statusCode >= 500 || statusCode == 429;

  @override
  String toString() => 'PartnerApiException($statusCode, $code): $message';
}

typedef DiagnosticCallback = Future<void> Function(
  String category,
  int? statusCode,
  String summary,
);

/// Typed REST client for `jal-aushadhi-api` with single-flight token refresh.
class PartnerApiClient {
  PartnerApiClient({
    required this.baseUrl,
    required AuthTokenStore tokenStore,
    required PartnerHttpTransport transport,
    DiagnosticCallback? onDiagnostic,
    int Function()? clockMs,
  })  : _tokenStore = tokenStore,
        _transport = transport,
        _onDiagnostic = onDiagnostic,
        _clockMs = clockMs ?? _defaultClockMs;

  static const String defaultProductionBaseUrl = 'https://jal-aushadhi-api.adityaaships.com';

  final String baseUrl;
  final AuthTokenStore _tokenStore;
  final PartnerHttpTransport _transport;
  final DiagnosticCallback? _onDiagnostic;
  final int Function() _clockMs;

  Completer<AuthTokens?>? _refreshInFlight;

  static int _defaultClockMs() => DateTime.now().millisecondsSinceEpoch;

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalizedBase = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return Uri.parse('$normalizedBase$path').replace(queryParameters: query);
  }

  Map<String, String> _baseHeaders({
    String? bearerToken,
    String? idempotencyKey,
    bool hasBody = false,
  }) {
    return {
      'X-Client-Version': AppMetadata.version,
      'X-Client-Schema-Version': '4',
      if (hasBody) 'Content-Type': 'application/json',
      if (bearerToken != null) 'Authorization': 'Bearer $bearerToken',
      'Idempotency-Key': ?idempotencyKey,
    };
  }

  Future<Map<String, dynamic>> getConfig() async {
    return _sendJson(method: 'GET', path: '/v1/config', authenticated: false);
  }

  Future<void> _storeSessionTokens(Map<String, dynamic> json) async {
    final expiresIn = (json['expiresInSeconds'] as num?)?.toInt() ?? 900;
    await _tokenStore.write(
      AuthTokens(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        expiresAtMs: _clockMs() + expiresIn * 1000,
        deviceId: json['deviceId'] as String,
      ),
    );
  }

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String displayName,
    required String timezoneId,
    String deviceLabel = 'Android phone',
    String? fcmToken,
  }) async {
    final json = await _sendJson(
      method: 'POST',
      path: '/v1/auth/register',
      authenticated: false,
      body: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'displayName': displayName,
        'timezoneId': timezoneId,
        'deviceLabel': deviceLabel,
        'appVersion': AppMetadata.version,
        'fcmToken': ?fcmToken,
      },
    );
    await _storeSessionTokens(json);
    return json;
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    String deviceLabel = 'Android phone',
    String? fcmToken,
  }) async {
    final json = await _sendJson(
      method: 'POST',
      path: '/v1/auth/login',
      authenticated: false,
      body: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'deviceLabel': deviceLabel,
        'appVersion': AppMetadata.version,
        'fcmToken': ?fcmToken,
      },
    );
    await _storeSessionTokens(json);
    return json;
  }

  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String recoveryCode,
    required String newPassword,
  }) async {
    return _sendJson(
      method: 'POST',
      path: '/v1/auth/reset-password',
      authenticated: false,
      body: {
        'email': email.trim().toLowerCase(),
        'recoveryCode': recoveryCode.trim(),
        'newPassword': newPassword,
      },
    );
  }

  Future<void> logout() async {
    try {
      await _sendJson(method: 'POST', path: '/v1/auth/logout');
    } finally {
      await _tokenStore.clear();
    }
  }

  Future<void> deleteAccount() async {
    await _sendJson(method: 'DELETE', path: '/v1/me');
    await _tokenStore.clear();
  }

  Future<Map<String, dynamic>> listLinks() async {
    return _sendJson(method: 'GET', path: '/v1/links');
  }

  Future<Map<String, dynamic>> pullOwnerSync({
    required String ownerUserId,
    required int sinceRev,
    int limit = 1000,
  }) async {
    return _sendJson(
      method: 'GET',
      path: '/v1/owners/$ownerUserId/sync',
      query: {'sinceRev': '$sinceRev', 'limit': '$limit'},
    );
  }

  Future<Map<String, dynamic>> listAlerts({int sinceMs = 0, int limit = 100}) async {
    return _sendJson(
      method: 'GET',
      path: '/v1/alerts',
      query: {'sinceMs': '$sinceMs', 'limit': '$limit'},
    );
  }

  Future<void> markAlertRead(String alertId) async {
    await _sendJson(method: 'POST', path: '/v1/alerts/$alertId/read');
  }

  Future<Map<String, dynamic>> createInvite({required String idempotencyKey}) {
    return _sendJson(
      method: 'POST',
      path: '/v1/invites',
      idempotencyKey: idempotencyKey,
      body: const {},
    );
  }

  Future<Map<String, dynamic>> claimInvite({
    required String code,
    required String idempotencyKey,
  }) {
    return _sendJson(
      method: 'POST',
      path: '/v1/invites/claim',
      idempotencyKey: idempotencyKey,
      body: {'code': code.trim()},
    );
  }

  Future<Map<String, dynamic>> approveLink({
    required String linkId,
    required String applyMode,
    required Map<String, dynamic> scopes,
    required String idempotencyKey,
  }) {
    return _sendJson(
      method: 'POST',
      path: '/v1/links/$linkId/approve',
      idempotencyKey: idempotencyKey,
      body: {'applyMode': applyMode, 'scopes': scopes},
    );
  }

  Future<Map<String, dynamic>> patchLink({
    required String linkId,
    required Map<String, dynamic> body,
  }) {
    return _sendJson(
      method: 'PATCH',
      path: '/v1/links/$linkId',
      body: body,
    );
  }

  Future<void> revokeLink(String linkId) async {
    await _sendJson(method: 'DELETE', path: '/v1/links/$linkId');
  }

  Future<Map<String, dynamic>> sendManualNudge({
    required String linkId,
    required String kind,
    required String idempotencyKey,
  }) {
    return _sendJson(
      method: 'POST',
      path: '/v1/links/$linkId/nudge',
      idempotencyKey: idempotencyKey,
      body: {'kind': kind},
    );
  }

  Future<Map<String, dynamic>> createMedicine({
    required String ownerUserId,
    required Map<String, dynamic> body,
    required String idempotencyKey,
  }) {
    return _sendJson(
      method: 'POST',
      path: '/v1/owners/$ownerUserId/medicines',
      idempotencyKey: idempotencyKey,
      body: body,
    );
  }

  Future<Map<String, dynamic>> updateMedicine({
    required String ownerUserId,
    required String medId,
    required Map<String, dynamic> body,
    required String idempotencyKey,
  }) {
    return _sendJson(
      method: 'PATCH',
      path: '/v1/owners/$ownerUserId/medicines/$medId',
      idempotencyKey: idempotencyKey,
      body: body,
    );
  }

  Future<Map<String, dynamic>> deleteMedicine({
    required String ownerUserId,
    required String medId,
    required int expectedRev,
    required String idempotencyKey,
  }) {
    return _sendJson(
      method: 'DELETE',
      path: '/v1/owners/$ownerUserId/medicines/$medId',
      idempotencyKey: idempotencyKey,
      body: {'expectedRev': expectedRev},
    );
  }

  Future<Map<String, dynamic>> logDoseForOwner({
    required String ownerUserId,
    required String medicineId,
    required String action,
    int? stockDelta,
    required String idempotencyKey,
  }) {
    return _sendJson(
      method: 'POST',
      path: '/v1/owners/$ownerUserId/dose-logs',
      idempotencyKey: idempotencyKey,
      body: {
        'medicineId': medicineId,
        'action': action,
        'stockDelta': ?stockDelta,
      },
    );
  }

  Future<Map<String, dynamic>> logWaterForOwner({
    required String ownerUserId,
    required int amountMl,
    String mealContext = 'partner_logged',
    required String idempotencyKey,
  }) {
    return _sendJson(
      method: 'POST',
      path: '/v1/owners/$ownerUserId/water-logs',
      idempotencyKey: idempotencyKey,
      body: {'amountMl': amountMl, 'mealContext': mealContext},
    );
  }

  Future<Map<String, dynamic>> upsertHydrationProfile({
    required String ownerUserId,
    required Map<String, dynamic> body,
    required String idempotencyKey,
  }) {
    return _sendJson(
      method: 'PUT',
      path: '/v1/owners/$ownerUserId/hydration-profile',
      idempotencyKey: idempotencyKey,
      body: body,
    );
  }

  Future<Map<String, dynamic>> decideProposal({
    required String ownerUserId,
    required String proposalId,
    required String decision,
    required String idempotencyKey,
  }) {
    return _sendJson(
      method: 'POST',
      path: '/v1/owners/$ownerUserId/proposals/$proposalId/decide',
      idempotencyKey: idempotencyKey,
      body: {'decision': decision},
    );
  }

  Future<Map<String, dynamic>> listAuditLogs(String ownerUserId, {int limit = 100}) {
    return _sendJson(
      method: 'GET',
      path: '/v1/owners/$ownerUserId/audit-logs',
      query: {'limit': '$limit'},
    );
  }

  Future<Map<String, dynamic>> updateDevicePushToken(String? fcmToken) {
    return _sendJson(
      method: 'PATCH',
      path: '/v1/me',
      body: {'fcmToken': fcmToken},
    );
  }

  Future<Map<String, dynamic>> changeEmail({
    required String currentPassword,
    required String newEmail,
  }) {
    return _sendJson(
      method: 'POST',
      path: '/v1/me/email/change',
      body: {
        'currentPassword': currentPassword,
        'newEmail': newEmail.trim().toLowerCase(),
      },
    );
  }

  Future<Map<String, dynamic>> exportCloudAccount() {
    return _sendJson(method: 'GET', path: '/v1/me/export');
  }

  /// Sends a queued outbox mutation verbatim with its original `Idempotency-Key`.
  Future<Map<String, dynamic>> sendRawMutation({
    required String method,
    required String path,
    required String rawJsonBody,
    required String idempotencyKey,
  }) async {
    return _sendJson(
      method: method,
      path: path,
      rawBody: rawJsonBody,
      idempotencyKey: idempotencyKey,
    );
  }

  Future<Map<String, dynamic>> _sendJson({
    required String method,
    required String path,
    Map<String, String>? query,
    Map<String, dynamic>? body,
    String? rawBody,
    String? idempotencyKey,
    bool authenticated = true,
    bool retriedAfterRefresh = false,
  }) async {
    final encodedBody = rawBody ?? (body != null ? json.encode(body) : null);
    String? token;
    if (authenticated) {
      final tokens = await _readValidTokens();
      token = tokens?.accessToken;
      if (token == null) {
        throw const PartnerApiException(
          statusCode: 401,
          code: 'unauthorized',
          message: 'Not signed in',
        );
      }
    }

    final response = await _transport.send(
      method: method,
      uri: _uri(path, query),
      headers: _baseHeaders(
        bearerToken: token,
        idempotencyKey: idempotencyKey,
        hasBody: encodedBody != null,
      ),
      body: encodedBody,
    );

    if (response.statusCode == 401 && authenticated && !retriedAfterRefresh) {
      final refreshed = await _refreshSingleFlight();
      if (refreshed != null) {
        return _sendJson(
          method: method,
          path: path,
          query: query,
          rawBody: encodedBody,
          idempotencyKey: idempotencyKey,
          authenticated: true,
          retriedAfterRefresh: true,
        );
      }
    }

    await _onDiagnostic?.call(
      'http',
      response.statusCode,
      '$method ${_redactPath(path)} -> ${response.statusCode}',
    );

    Map<String, dynamic> decoded = {};
    if (response.body.isNotEmpty) {
      final parsed = json.decode(response.body);
      if (parsed is Map<String, dynamic>) {
        decoded = parsed;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    final errorObj = decoded['error'] is Map<String, dynamic>
        ? decoded['error'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final retryAfterHeader = int.tryParse(response.headers['retry-after'] ?? '');
    throw PartnerApiException(
      statusCode: response.statusCode,
      code: (errorObj['code'] as String?) ?? 'http_${response.statusCode}',
      message: (errorObj['message'] as String?) ?? 'Request failed',
      currentRev: (errorObj['currentRev'] as num?)?.toInt(),
      currentSnapshot: errorObj['currentSnapshot'] is Map<String, dynamic>
          ? errorObj['currentSnapshot'] as Map<String, dynamic>
          : null,
      retryAfterSeconds: (errorObj['retryAfterSeconds'] as num?)?.toInt() ?? retryAfterHeader,
    );
  }

  Future<AuthTokens?> _readValidTokens() async {
    final current = await _tokenStore.read();
    if (current == null) return null;
    if (!current.isExpiredAt(_clockMs())) {
      return current;
    }
    return _refreshSingleFlight();
  }

  Future<AuthTokens?> _refreshSingleFlight() async {
    if (_refreshInFlight != null) {
      return _refreshInFlight!.future;
    }
    final completer = Completer<AuthTokens?>();
    _refreshInFlight = completer;
    try {
      final current = await _tokenStore.read();
      if (current == null) {
        completer.complete(null);
        return null;
      }
      final response = await _transport.send(
        method: 'POST',
        uri: _uri('/v1/auth/refresh'),
        headers: _baseHeaders(hasBody: true),
        body: json.encode({'refreshToken': current.refreshToken}),
      );
      if (response.statusCode != 200) {
        await _tokenStore.clear();
        await _onDiagnostic?.call('auth', response.statusCode, 'session refresh failed');
        completer.complete(null);
        return null;
      }
      final jsonMap = json.decode(response.body) as Map<String, dynamic>;
      final expiresIn = (jsonMap['expiresInSeconds'] as num?)?.toInt() ?? 900;
      final next = AuthTokens(
        accessToken: jsonMap['accessToken'] as String,
        refreshToken: jsonMap['refreshToken'] as String,
        expiresAtMs: _clockMs() + expiresIn * 1000,
        deviceId: current.deviceId,
      );
      await _tokenStore.write(next);
      completer.complete(next);
      return next;
    } catch (e) {
      await _onDiagnostic?.call('auth', null, 'refresh exception');
      completer.complete(null);
      return null;
    } finally {
      _refreshInFlight = null;
    }
  }

  String _redactPath(String path) {
    return path.replaceAll(
      RegExp(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', caseSensitive: false),
      ':id',
    );
  }
}
