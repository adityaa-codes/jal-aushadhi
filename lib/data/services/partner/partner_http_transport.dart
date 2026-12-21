import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Normalized HTTP response returned by [PartnerHttpTransport].
class PartnerHttpResponse {
  final int statusCode;
  final String body;
  final Map<String, String> headers;

  const PartnerHttpResponse({
    required this.statusCode,
    required this.body,
    this.headers = const {},
  });
}

/// Injectable HTTP transport so Partner API tests run fully offline.
abstract class PartnerHttpTransport {
  Future<PartnerHttpResponse> send({
    required String method,
    required Uri uri,
    Map<String, String> headers = const {},
    String? body,
    Duration timeout = const Duration(seconds: 15),
  });
}

/// Zero-dependency `dart:io` HTTP transport for Android/desktop Partner Mode.
class IoPartnerHttpTransport implements PartnerHttpTransport {
  const IoPartnerHttpTransport();

  @override
  Future<PartnerHttpResponse> send({
    required String method,
    required Uri uri,
    Map<String, String> headers = const {},
    String? body,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.openUrl(method, uri).timeout(timeout);
      headers.forEach(request.headers.set);
      if (body != null) {
        final bytes = utf8.encode(body);
        request.contentLength = bytes.length;
        request.add(bytes);
      }
      final response = await request.close().timeout(timeout);
      final responseBody = await utf8.decoder.bind(response).join().timeout(timeout);
      final headerMap = <String, String>{};
      response.headers.forEach((name, values) {
        if (values.isNotEmpty) {
          headerMap[name.toLowerCase()] = values.join(', ');
        }
      });
      return PartnerHttpResponse(
        statusCode: response.statusCode,
        body: responseBody,
        headers: headerMap,
      );
    } finally {
      client.close(force: false);
    }
  }
}
