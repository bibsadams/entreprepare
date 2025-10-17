import 'package:flutter/material.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/business_service.dart';
import '../config/auth_toggle.dart';
import '../services/local_store.dart';
import '../models/business.dart';
import '../screens/quiz/quiz_screen.dart';
import 'business/business_detail_screen.dart';
import '../services/plan_service.dart' as ps;
import '../models/plan.dart';
import '../utils/currency_utils.dart';
import '../services/currency_scope.dart';
import 'planner/plan_detail_screen.dart';
import 'planner/plan_list_screen.dart';
import '../config/ai_config.dart';
import '../widgets/glass_card.dart';

class HomeScreen extends StatefulWidget {
  final void Function(int index)? onSelectTab;
  const HomeScreen({super.key, this.onSelectTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final BusinessService _businessService = BusinessService();
  final ps.PlanService _planService = ps.PlanService();
  bool _loading = true;
  bool _quizCompleted = false;
  List<Business> _topBusinesses = [];
  List<Business> _savedBusinesses = [];
  List<Plan> _plans = [];
  // Currency now provided globally by CurrencyScope

  @override
  void initState() {
    super.initState();
    _initializeHome();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadSavedBusinesses() async {
    if (kAuthDisabled) {
      final saved = await _businessService.loadOfflineFavorites();
      if (mounted) setState(() => _savedBusinesses = saved);
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _savedBusinesses = []);
      return;
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('favorites')
          .get();
      final saved = snap.docs.map((d) {
        final m = Map<String, dynamic>.from(d.data());
        return Business.fromMap(m, docId: d.id);
      }).toList();
      if (mounted) setState(() => _savedBusinesses = saved);
    } catch (_) {
      if (mounted) setState(() => _savedBusinesses = []);
    }
  }

  Future<void> _initializeHome({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() => _loading = true);
    }

    // load saved favorites first
    await _loadSavedBusinesses();
    // load plans and settings
    await _loadPlans();

    if (kAuthDisabled) {
      try {
        final quizCompleted = await LocalStore.loadQuizCompleted();
        Map<String, dynamic> answers = {};
        if (quizCompleted) {
          answers = await LocalStore.loadQuizAnswers();
          final topBusinesses = await _businessService.getTop3(
            answers,
            topN: 3,
          );
          if (mounted) {
            setState(() {
              _quizCompleted = quizCompleted;
              _topBusinesses = topBusinesses;
            });
          }
        } else {
          if (mounted) setState(() => _quizCompleted = false);
        }
      } catch (_) {}
      if (showSpinner && mounted) setState(() => _loading = false);
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (showSpinner && mounted) setState(() => _loading = false);
      return;
    }
    try {
      final quizCompleted = await _businessService.fetchUserQuizStatus(
        user.uid,
      );
      Map<String, dynamic> answers = {};
      List<Business> topBusinesses = [];
      if (quizCompleted) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        answers =
            (userDoc.data()?['quizAnswers'] ?? {}) as Map<String, dynamic>;
        topBusinesses = await _businessService.getTop3(answers, topN: 3);
      }
      if (mounted) {
        setState(() {
          _quizCompleted = quizCompleted;
          _topBusinesses = topBusinesses;
        });
      }
    } catch (_) {
      // ignore
    } finally {
      if (showSpinner && mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadPlans() async {
    try {
      final plans = await _planService.fetchPlans();
      if (mounted) setState(() => _plans = plans);
    } catch (_) {
      if (mounted) setState(() => _plans = []);
    }
  }

  void _startQuiz() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const QuizScreen()),
    );
    await _initializeHome(); // Refresh top businesses after quiz
  }

  Widget _buildQuizCard() {
    final cs = Theme.of(context).colorScheme;
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _quizCompleted ? 'Quiz Completed' : 'Start your Quiz',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _quizCompleted
                ? 'Your personalized recommendations are below.'
                : 'Answer a few quick questions to get personalized business ideas tailored to you.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: cs.onSurface.withOpacity(0.75),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              _InfoChip(icon: Icons.schedule, label: '2–3 mins'),
              _InfoChip(icon: Icons.bolt, label: 'Personalized'),
              _InfoChip(icon: Icons.lock_open, label: 'No commitment'),
            ],
          ),
          const SizedBox(height: 16),
          _PrimaryGradientButton(
            label: _quizCompleted ? 'Retake Quiz' : 'Start Quiz',
            icon: Icons.arrow_forward_rounded,
            onPressed: _startQuiz,
          ),
        ],
      ),
    );
  }

  Widget _buildBusinessCard(Business b) {
    String capitalize(String s) =>
        s.isNotEmpty ? s[0].toUpperCase() + s.substring(1) : s;

    final tag = 'business-${b.docId ?? b.title}';

    return GlassCard(
      // Stronger blue tint for better contrast
      gradient: const LinearGradient(
        colors: [Color(0x664682B4), Color(0x334682B4)],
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
              backgroundColor: Colors.blue.shade600,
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
                          fontWeight: FontWeight.bold,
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

  Widget _buildPlanCard(Plan p) {
    return GlassCard(
      // Stronger blue tint for better contrast
      gradient: const LinearGradient(
        colors: [Color(0x664682B4), Color(0x334682B4)],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
      onTap: () async {
        final changed = await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PlanDetailScreen(plan: p)),
        );
        if (changed == true) await _loadPlans();
      },
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: Colors.blue.shade600,
            child: Text(
              p.title.isNotEmpty ? p.title[0].toUpperCase() : '?',
              style: const TextStyle(color: Colors.white),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    Builder(
                      builder: (ctx) {
                        final net = p.monthlyNetProfit;
                        final disp = net < 0 ? 0.0 : net;
                        final cur = CurrencyScope.of(ctx).currency;
                        return Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Chip(
                              label: Text('Net: ${formatCurrency(disp, cur)}'),
                              visualDensity: VisualDensity.compact,
                            ),
                            if (net < 0)
                              const Chip(
                                label: Text('Needs adjustment'),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Colors.black26),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _initializeHome(showSpinner: false),
              child: ListView(
                // Add extra bottom padding so the floating bottom nav doesn't overlap
                // the last items (e.g., "Recommended for You").
                padding: const EdgeInsets.only(top: 24, bottom: 120),
                children: [
                  _buildQuizCard(),

                  // MY PLANS section
                  if (_plans.isNotEmpty) ...[
                    _SectionHeaderGradient(
                      title: 'My Plans',
                      trailingLabel: 'See all',
                      onTrailingTap: () async {
                        if (widget.onSelectTab != null) {
                          // Tabs: [Home, (AI Ideas?), Plans, Learn, Settings, About]
                          final plansIndex = 1 + (kAiIdeasEnabled ? 1 : 0);
                          widget.onSelectTab!(plansIndex);
                        } else {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PlanListScreen(),
                            ),
                          );
                          await _loadPlans();
                        }
                      },
                    ),
                    ..._plans.take(3).map(_buildPlanCard),
                    const SizedBox(height: 8),
                  ],

                  // SAVED section (inserted here)
                  if (_savedBusinesses.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Text(
                        'Saved',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    ..._savedBusinesses.map(_buildBusinessCard),
                    const SizedBox(height: 8),
                  ],

                  // Recommended for You (existing block)
                  if (_quizCompleted && _topBusinesses.isNotEmpty) ...[
                    const _SectionHeaderGradient(title: 'Recommended for You'),
                    ..._topBusinesses.map(_buildBusinessCard),
                  ],
                ],
              ),
            ),
    );
  }
}

class _SectionHeaderGradient extends StatelessWidget {
  final String title;
  final String? trailingLabel;
  final VoidCallback? onTrailingTap;
  const _SectionHeaderGradient({
    required this.title,
    this.trailingLabel,
    this.onTrailingTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final gradient = LinearGradient(
      colors: [cs.primary.withOpacity(0.85), cs.primaryContainer],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: gradient,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trailingLabel != null && onTrailingTap != null)
            InkWell(
              onTap: onTrailingTap,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF9370DB),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      trailingLabel!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.chevron_right,
                      color: Colors.white70,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.primary.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.primary.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: cs.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: cs.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryGradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onPressed;
  const _PrimaryGradientButton({
    required this.label,
    required this.onPressed,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final start = cs.primary;
    // Lighten primary a bit for the gradient end.
    final hsl = HSLColor.fromColor(cs.primary);
    final end = hsl.withLightness((hsl.lightness + 0.12).clamp(0, 1)).toColor();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        splashColor: Colors.white24,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [start, end]),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.20),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: Colors.white),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
