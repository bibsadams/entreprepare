import 'dart:async';
import 'package:flutter/material.dart';
import '../services/settings_service.dart';
import '../services/currency_scope.dart';
import '../services/ai_usage_tracker.dart';
import '../services/ai_api_client.dart';
import '../config/ai_config.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SettingsService _svc = SettingsService();
  late final AiApiClient _aiClient = AiApiClient(
    baseUrl: kAiIdeasEndpoint,
    debug: kAiDebugLogging,
  );

  bool _loading = true;
  String? _draftCurrency; // local draft before saving

  @override
  void initState() {
    super.initState();
  }

  bool _didInit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInit) {
      _didInit = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final notifier = CurrencyScope.of(context);
      final s = await _svc.fetchSettings();
      if (!mounted) return;
      _draftCurrency = (s?.currency ?? notifier.currency).toUpperCase();
    } catch (e) {
      if (!mounted) return;
      try {
        // Fallback to current currency and surface non-blocking error
        _draftCurrency = CurrencyScope.of(context).currency;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load settings. Using defaults. ($e)'),
          ),
        );
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _loading = true);
    final selected = (_draftCurrency ?? CurrencyScope.of(context).currency)
        .toUpperCase();
    final settings = Settings(
      currency: selected,
      plan: 'trial',
      features: {},
      updatedAt: DateTime.now(),
    );
    try {
      await _svc.saveSettings(settings);
      // update notifier immediately
      await CurrencyScope.of(context).setCurrency(selected);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Settings saved')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshQuota() async {
    try {
      // Lightweight ping to retrieve rateMeta from server (no heavy model call)
      await _aiClient.postType('ideas', {
        'query': 'quota',
        'limit': 1,
        'forceFallback': true,
      });
      if (mounted) setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to refresh: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencies = ['PHP', 'USD', 'EUR'];
    final current = CurrencyScope.of(context).currency.toUpperCase();
    String value = (_draftCurrency ?? current).toUpperCase();
    if (!currencies.contains(value)) {
      // Fallback to first option if saved value is not in the list
      value = currencies.first;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Currency',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: value,
                          items: currencies
                              .map(
                                (c) =>
                                    DropdownMenuItem(value: c, child: Text(c)),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _draftCurrency = (v ?? value)),
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.save),
                            label: const Text('Save settings'),
                            onPressed: _save,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _buildQuotaCard(),
              ],
            ),
    );
  }

  Widget _buildQuotaCard() {
    final info = AiUsageTracker.last;
    final hasRate = info?.limit != null && info?.remaining != null;
    String title = 'AI Requests';
    String body;
    if (hasRate) {
      final remaining = info!.remaining!.clamp(0, info.limit!);
      final limit = info.limit!;
      final wnd = (info.window ?? 'minute').toLowerCase();
      final resetInSec = ((info.resetMs ?? 0) / 1000).round();
      final resetText = resetInSec <= 0
          ? 'resets soon'
          : 'resets in ${_formatDuration(resetInSec)}';
      final wndLabel = wnd == 'hour'
          ? 'per hour'
          : wnd == 'day'
          ? 'per day'
          : 'per minute';
      body = '$remaining of $limit remaining ($wndLabel), $resetText.';
    } else {
      body =
          'We show your remaining AI requests after your first request this session.';
    }
    final tokens = info?.totalTokens;
    final tokenLine = tokens == null
        ? ''
        : ' Last call used ~$tokens tokens.';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton.icon(
                  onPressed: _refreshQuota,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Refresh'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(body + tokenLine),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.info_outline, size: 16, color: Colors.black45),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'If you hit the limit, try again after it resets.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds / 60).floor();
    final seconds = totalSeconds % 60;
    if (minutes >= 60) {
      final hours = (minutes / 60).floor();
      final remMin = minutes % 60;
      if (remMin == 0) return '$hours h';
      return '$hours h $remMin m';
    }
    if (minutes > 0) return '$minutes m ${seconds}s';
    return '${seconds}s';
  }
}
