import '../config/ai_config.dart';
import 'ai_api_client.dart';

class MilestoneSuggestion {
  final String definition;
  final List<String> steps;
  MilestoneSuggestion({required this.definition, required this.steps});

  factory MilestoneSuggestion.fromMap(Map<String, dynamic> m) =>
      MilestoneSuggestion(
        definition: (m['definition'] ?? '').toString(),
        steps: (m['steps'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
      );
  Map<String, dynamic> toMap() => {'definition': definition, 'steps': steps};
}

class AiMilestoneService {
  late final AiApiClient _client;

  AiMilestoneService() {
    _client = AiApiClient(
      baseUrl: kAiMilestoneEndpoint,
      debug: kAiDebugLogging,
    );
  }
  MilestoneSuggestion _fallback(String title) {
    final t = title.trim();
    final safe = t.isEmpty ? 'this milestone' : t;
    return MilestoneSuggestion(
      definition: "Practical steps to accomplish '$safe'.",
      steps: [
        'Define scope and success criteria for $safe',
        'Research examples and best practices',
        'Break down tasks and assign owners',
        'Prepare tools, content, and required assets',
        'Execute tasks and track progress',
        'Review outcomes and iterate',
        'Mark complete and plan next milestone',
      ],
    );
  }

  Future<MilestoneSuggestion> generate(String title) async {
    if (title.trim().isEmpty) {
      return MilestoneSuggestion(definition: '', steps: const []);
    }
    if (!(kAiRemoteEnabled && kAiMilestoneEndpoint.isNotEmpty)) {
      return _fallback(title);
    }
    try {
      final data = await _client.postType('milestone', {'title': title});
      if (data['definition'] is String && data['steps'] is List) {
        return MilestoneSuggestion(
          definition: (data['definition'] as String).trim(),
          steps: (data['steps'] as List)
              .map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList(),
        );
      }
      return _fallback(title);
    } on AiApiException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('rate') ||
          code.contains('429') ||
          code.contains('model_unavailable') ||
          code.contains('proxy') ||
          code.contains('network') ||
          code.contains('timeout')) {
        return _fallback(title);
      }
      return _fallback(title);
    } catch (_) {
      return _fallback(title);
    }
  }
}
