import 'dart:convert';
import 'package:http/http.dart' as http;
import 'ai_usage_tracker.dart';
import 'local_store.dart';

class AiApiException implements Exception {
  final String code;
  final String? message;
  AiApiException(this.code, [this.message]);
  @override
  String toString() => 'AiApiException($code ${message ?? ''})';
}

class AiApiClient {
  final String baseUrl; // e.g. https://your-app.vercel.app/api/ai
  final String? groqDevKey; // optional dev key header
  final String? appSecret; // optional X-App-Secret
  final bool debug;

  AiApiClient({
    required this.baseUrl,
    this.groqDevKey,
    this.appSecret,
    this.debug = false,
  });

  Future<Map<String, dynamic>> postType(
    String type,
    Map<String, dynamic> body,
  ) async {
    final uri = Uri.parse(baseUrl);
    final payload = {'type': type, ...body};
    if (debug) {
      final enc = jsonEncode(payload);
      final max = enc.length > 400 ? 400 : enc.length;
      // ignore: avoid_print
      print('[AiApiClient] -> $type (${enc.length}b) ${enc.substring(0, max)}');
    }
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (groqDevKey != null && groqDevKey!.isNotEmpty) {
      headers['X-Groq-Key'] = groqDevKey!;
    }
    if (appSecret != null && appSecret!.isNotEmpty) {
      headers['X-App-Secret'] = appSecret!;
    }
    try {
      final cid = await LocalStoreIdentity.getClientId();
      headers['X-Client-Id'] = cid;
    } catch (_) {}
    final resp = await http.post(
      uri,
      headers: headers,
      body: jsonEncode(payload),
    );
    if (debug) {
      final bodyPreview = resp.body.length > 400
          ? '${resp.body.substring(0, 400)}…'
          : resp.body;
      // ignore: avoid_print
      print(
        '[AiApiClient] HTTP ${resp.statusCode} <- $type len=${resp.body.length} preview=${bodyPreview.replaceAll('\n', ' ')}',
      );
    }
    Map<String, dynamic>? decoded;
    try {
      decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    } catch (_) {}
    // Update usage tracker from headers and body on every response
    try {
      AiUsageTracker.updateFromHeaders(resp.headers, body: decoded);
    } catch (_) {}
    if (resp.statusCode != 200) {
      final code = decoded?['error']?.toString() ?? 'http_${resp.statusCode}';
      final msg =
          decoded?['hint']?.toString() ??
          decoded?['detail']?.toString() ??
          decoded?['error']?.toString();
      throw AiApiException(code, msg);
    }
    if (debug) {
      // ignore: avoid_print
      print(
        '[AiApiClient] <- $type status=${resp.statusCode} keys=${decoded?.keys.toList()}',
      );
    }
    final map = decoded ?? <String, dynamic>{};
    try {
      AiUsageTracker.updateFromResponse(map);
    } catch (_) {}
    return map;
  }
}
