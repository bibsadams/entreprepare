class AiUsageInfo {
  final int? promptTokens;
  final int? completionTokens;
  final int? totalTokens;
  final int? limit;
  final int? remaining;
  final int? resetMs;
  final String? window; // minute|hour|day
  final DateTime fetchedAt;

  AiUsageInfo({
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
    this.limit,
    this.remaining,
    this.resetMs,
    this.window,
    DateTime? fetchedAt,
  }) : fetchedAt = fetchedAt ?? DateTime.now();
}

class AiUsageTracker {
  static AiUsageInfo? _last;
  static AiUsageInfo? get last => _last;

  static void updateFromResponse(Map<String, dynamic> json) {
    final usage = json['usage'] as Map<String, dynamic>?;
    final rate = json['rateMeta'] as Map<String, dynamic>?;
    _last = AiUsageInfo(
      promptTokens: usage == null ? null : _toInt(usage['prompt_tokens']),
      completionTokens: usage == null
          ? null
          : _toInt(usage['completion_tokens']),
      totalTokens: usage == null ? null : _toInt(usage['total_tokens']),
      limit: rate == null ? null : _toInt(rate['limit']),
      remaining: rate == null ? null : _toInt(rate['remaining']),
      resetMs: rate == null ? null : _toInt(rate['resetMs']),
      window: rate == null ? null : rate['window']?.toString(),
    );
  }

  static void updateFromHeaders(
    Map<String, String> headers, {
    Map<String, dynamic>? body,
  }) {
    final limit = _toInt(headers['x-ratelimit-limit']);
    final remaining = _toInt(headers['x-ratelimit-remaining']);
    final window = headers['x-ratelimit-window']?.toString();
    final retryAfter = _toInt(
      headers['retry-after'],
    ); // seconds, usually on 429
    final rate = body?['rateMeta'] as Map<String, dynamic>?;
    // Prefer body values if present
    _last = AiUsageInfo(
      promptTokens: body == null
          ? null
          : _toInt(body['usage']?['total_tokens']),
      totalTokens: body == null ? null : _toInt(body['usage']?['total_tokens']),
      limit: rate != null ? _toInt(rate['limit']) : limit,
      remaining: rate != null ? _toInt(rate['remaining']) : remaining,
      resetMs: rate != null
          ? _toInt(rate['resetMs'])
          : (retryAfter != null ? retryAfter * 1000 : null),
      window: rate != null ? rate['window']?.toString() : window,
    );
  }

  static int? _toInt(Object? v) {
    if (v == null) return null;
    final n = int.tryParse(v.toString());
    return n;
  }
}
