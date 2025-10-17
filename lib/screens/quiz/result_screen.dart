// ...existing code...
import 'package:flutter/material.dart';
import '../../services/business_service.dart';
import '../../models/business.dart';
import '../business/business_detail_screen.dart';
import '../../widgets/glass_card.dart';

class ResultScreen extends StatefulWidget {
  final Map<String, dynamic> answers;
  final List<Business>? topBusinesses;

  const ResultScreen({super.key, required this.answers, this.topBusinesses});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final BusinessService _businessService = BusinessService();
  List<Business> _topBusinesses = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // If QuizScreen passed a non-null list we use it directly (even empty -> show "no matches").
    // If null was passed it means QuizScreen couldn't compute; fetch here in background.
    if (widget.topBusinesses != null) {
      _topBusinesses = widget.topBusinesses!;
      _loading = false;
    } else {
      _fetchTopBusinesses();
    }
  }

  Future<void> _fetchTopBusinesses() async {
    setState(() => _loading = true);
    try {
      final top = await _businessService.getTop3(widget.answers);
      if (mounted) {
        setState(() {
          _topBusinesses = top;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to compute suggestions: $e')),
        );
      }
    }
  }

  String _capitalize(String text) {
    if (text.isEmpty) return text;
    return text
        .split(' ')
        .map((w) => w.isEmpty ? w : (w[0].toUpperCase() + w.substring(1)))
        .join(' ');
  }

  Widget _buildAnswerRow(String title, dynamic value) {
    if (value == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Text(
            '${_capitalize(title)}: ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Flexible(child: Text(_capitalize(value.toString()))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Solid header (no gradient) matching quiz style
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: cs.primary,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.10),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Text(
                      'Quiz Results',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),

                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(top: 8, bottom: 120),
                      children: [
                        // Answers summary
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: GlassCard(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Your Answers',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurface.withOpacity(0.95),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _buildAnswerRow(
                                  'Personality',
                                  widget.answers['personality'],
                                ),
                                _buildAnswerRow(
                                  'Budget',
                                  widget.answers['budget'],
                                ),
                                _buildAnswerRow('Time', widget.answers['time']),
                                _buildAnswerRow(
                                  'Skills',
                                  widget.answers['skills'],
                                ),
                                _buildAnswerRow(
                                  'Environment',
                                  widget.answers['environment'],
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        if (_topBusinesses.isEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: GlassCard(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'No suggested businesses found for your answers.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: cs.onSurface.withOpacity(0.9),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      OutlinedButton(
                                        onPressed: _fetchTopBusinesses,
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                            horizontal: 16,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          side: BorderSide(
                                            color: cs.primary.withOpacity(0.5),
                                          ),
                                        ),
                                        child: const Text('Retry'),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: ElevatedButton(
                                          onPressed: () {
                                            // Return to the root (MainTabsPage) so tabs are visible
                                            Navigator.of(context).popUntil(
                                              (route) => route.isFirst,
                                            );
                                          },
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: cs.primary,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 12,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            elevation: 6,
                                          ),
                                          child: const Text('Go to Home'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ] else ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'Suggested Businesses',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: cs.onSurface.withOpacity(0.95),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          ..._topBusinesses.map(_buildBusinessCard),
                          const SizedBox(height: 24),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: ElevatedButton(
                              onPressed: () {
                                // Return to the root (MainTabsPage) so tabs are visible
                                Navigator.of(
                                  context,
                                ).popUntil((route) => route.isFirst);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: cs.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 6,
                              ),
                              child: const Text('Go to Home'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildBusinessCard(Business b) {
    String capitalize(String s) =>
        s.isNotEmpty ? s[0].toUpperCase() + s.substring(1) : s;

    final tag = 'business-${b.docId ?? b.title}';

    return GlassCard(
      gradient: const LinearGradient(
        colors: [Color(0x334682B4), Color(0x1A4682B4)],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BusinessDetailScreen(business: b, answers: null),
          ),
        );
      },
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Hero(
            tag: tag,
            child: CircleAvatar(
              radius: 28,
              backgroundColor: Colors.blue.shade100,
              child: Text(
                (b.title.isNotEmpty ? b.title[0].toUpperCase() : '?'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        b.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right, color: Colors.black26),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  b.description,
                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (b.personality.isNotEmpty)
                      Chip(
                        label: Text(b.personality.map(capitalize).join(', ')),
                        visualDensity: VisualDensity.compact,
                      ),
                    if (b.budget.isNotEmpty)
                      Chip(
                        label: Text(
                          'Budget: ${b.budget.map(capitalize).join(', ')}',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    if (b.time.isNotEmpty)
                      Chip(
                        label: Text(
                          'Time: ${b.time.map(capitalize).join(', ')}',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
