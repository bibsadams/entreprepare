// Maps backend AI error codes / HTTP status based messages to user-friendly text.
class AiErrorMapper {
  static String map(Object error) {
    final raw = error.toString();
    // Try to extract code patterns like parse_failed, empty_solutions etc.
    final lower = raw.toLowerCase();
    // Friendly rate limit handling
    final is429 = lower.contains('429') || lower.contains('rate limit');
    final isTPD = lower.contains('tokens per day') || lower.contains('tpd');
    final isTPM = lower.contains('tokens per minute') || lower.contains('tpm');
    final isRPS = lower.contains('per second') || lower.contains('rps');
    if (is429) {
      if (isTPD) {
        return 'AI daily limit reached. This typically resets once per day. Please try again later.';
      }
      if (isTPM || isRPS) {
        return 'Too many AI requests right now. Wait a minute and try again.';
      }
      return 'AI usage limit reached. Please wait a bit and retry.';
    }
    if (lower.contains('missing_server_key')) {
      return 'AI server not configured yet. Please try again later.';
    }
    if (lower.contains('parse_failed')) {
      return 'AI response formatting issue. Retrying may fix it.';
    }
    if (lower.contains('empty_solutions')) {
      return 'No usable solutions returned. Try refining the problem description.';
    }
    if (lower.contains('invalid_milestone')) {
      return 'Could not structure milestone right now. Try again.';
    }
    if (lower.contains('groq_failed') ||
        lower.contains('model_unavailable') ||
        lower.contains('proxy_error')) {
      return 'AI model is busy or temporarily unavailable. Please retry shortly.';
    }
    if (lower.contains('remote ai disabled')) {
      return 'AI is disabled in settings.';
    }
    if (lower.contains('malformed ai response')) {
      return 'Unexpected AI output. Please retry.';
    }
    if (lower.contains('timeout')) {
      return 'AI request timed out. Check connection and retry.';
    }
    if (lower.contains('network') || lower.contains('failed host lookup')) {
      return 'Network issue reaching AI server.';
    }
    return 'AI request failed. Please try again.';
  }
}
