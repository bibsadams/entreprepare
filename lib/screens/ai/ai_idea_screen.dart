import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:uuid/uuid.dart';
import '../../config/ai_config.dart';
import '../../services/ai_idea_service.dart';
import '../../utils/ai_error_mapper.dart';
import '../../services/ai_solution_service.dart';
import '../../services/plan_service.dart';
import '../../models/plan.dart';
import '../../services/ai_plan_service.dart';
import '../../services/ai_health_service.dart';
import '../main_tabs_page.dart';
import '../../widgets/glass_card.dart';

class AiIdeaScreen extends StatefulWidget {
  const AiIdeaScreen({super.key});

  @override
  State<AiIdeaScreen> createState() => _AiIdeaScreenState();
}

class _AiIdeaScreenState extends State<AiIdeaScreen>
    with SingleTickerProviderStateMixin {
  final _ideaService = AiIdeaService();
  final _solutionService = AiSolutionService();
  final _planService = PlanService();
  final _aiPlanService = AiPlanService();

  late final TabController _tab;

  // Ideas
  final _queryCtl = TextEditingController();
  bool _loadingIdeas = false;
  List<String> _ideas = [];
  String _ideaError = '';
  String _ideaErrorCode = '';

  // Problem solver unified context
  final _contextCtl = TextEditingController();
  bool _loadingSolutions = false;
  List<ProblemSolutionSuggestion> _solutions = [];
  String _solutionError = '';
  String _solutionErrorCode = '';
  bool _creatingPlan = false;
  AiHealthStatus? _health;
  bool _healthLoading = false;
  bool _overridePlanLock = false;
  bool _showHealthBanner = false; // hide success banner by default

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _runHealthCheck();
  }

  Widget _buildSegmentedTabs() {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: AnimatedBuilder(
        animation: _tab,
        builder: (context, _) {
          final idx = _tab.index;
          return GlassCard(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (var i = 0; i < 2; i++)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _tab.animateTo(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: idx == i ? cs.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          i == 0 ? 'Ideas' : 'Problem Solver',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: idx == i
                                ? Colors.white
                                : cs.onSurface.withOpacity(0.8),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _tab.dispose();
    _queryCtl.dispose();
    _contextCtl.dispose();
    super.dispose();
  }

  Future<void> _runHealthCheck() async {
    setState(() {
      _healthLoading = true;
    });
    final svc = AiHealthService();
    final h = await svc.check();
    if (mounted) {
      setState(() {
        _health = h;
        _healthLoading = false;
      });
    }
  }

  Future<void> _runIdeas() async {
    final q = _queryCtl.text.trim();
    if (q.isEmpty) {
      setState(() {
        _ideas = [];
        _ideaError = '';
      });
      return;
    }
    setState(() {
      _loadingIdeas = true;
      _ideaError = '';
    });
    try {
      final results = await _ideaService.getIdeas(q);
      if (mounted) setState(() => _ideas = results);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ideaError = AiErrorMapper.map(e);
        _ideaErrorCode = e.toString().contains('missing_type')
            ? 'missing_type'
            : '';
      });
    } finally {
      if (mounted) setState(() => _loadingIdeas = false);
    }
  }

  Future<void> _addIdeaToPlan(
    String idea,
    List<String> fallbackSteps, {
    double? overrideCapital,
    double? overridePrice,
    int? overrideUnits,
  }) async {
    if (_creatingPlan) return;
    setState(() => _creatingPlan = true);
    try {
      final planGen = await _aiPlanService.generate(
        context: idea,
        suggestion: jsonEncode({'title': idea}),
      );
      double clampPct(double v) => v.isNaN ? 0 : v.clamp(0, 100);
      double clampNonNeg(double v) => v.isNaN ? 0 : (v < 0 ? 0 : v);
      final plan = Plan(
        id: '',
        businessId: '',
        title: planGen.title.isNotEmpty ? planGen.title : idea,
        summary: planGen.summary,
        capitalEstimated: overrideCapital ?? planGen.capitalRequired,
        pricePerUnit: overridePrice ?? planGen.pricePerUnit,
        estMonthlySales: overrideUnits ?? planGen.estMonthlyUnits,
        salesAssumptions: planGen.salesAssumptions,
        growthPctMonth: clampPct(planGen.growthPctMonth),
        inventory: planGen.inventory
            .map(
              (i) => PlanItem(
                id: const Uuid().v4(),
                name: i.name,
                qty: i.qty,
                unitCost: i.unitCost,
              ),
            )
            .toList(),
        milestones:
            (planGen.milestones.isNotEmpty ? planGen.milestones : fallbackSteps)
                .map((m) => Milestone(id: const Uuid().v4(), title: m))
                .toList(),
        expenses: planGen.expenses
            .map(
              (e) => ExpenseItem(
                id: const Uuid().v4(),
                name: e.name,
                monthlyCost: e.monthlyCost,
              ),
            )
            .toList(),
        innovations: planGen.innovations,
        grossMarginPct: clampPct(planGen.grossMarginPct),
        operatingMarginPct: clampPct(planGen.operatingMarginPct),
        breakevenMonths: clampNonNeg(planGen.breakevenMonths),
        createdAt: DateTime.now(),
        planVersion: planGen.planVersion,
      );
      await _planService.createPlan(plan);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Plan saved to My Plans')));
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => MainTabsPage(initialIndex: kAiIdeasEnabled ? 2 : 1),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Plan generation failed: $e')));
    } finally {
      if (mounted) setState(() => _creatingPlan = false);
    }
  }

  void _openIdeaDetails(String idea) {
    final futPlan = _aiPlanService.generate(
      context: idea,
      suggestion: jsonEncode({'title': idea}),
    );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final capitalCtl = TextEditingController(text: '0');
        final priceCtl = TextEditingController(text: '0');
        final salesCtl = TextEditingController(text: '0');
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (_, controller) {
            return FutureBuilder<AiGeneratedPlanResult>(
              future: futPlan,
              builder: (c, snapPlan) {
                if (snapPlan.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                if (snapPlan.hasError) {
                  final friendly = AiErrorMapper.map(snapPlan.error!);
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          idea,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          friendly,
                          style: const TextStyle(color: Colors.red),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tip: If you hit daily limits, try again later. If it\'s a short-term spike, wait ~1 minute and retry.',
                          style: TextStyle(color: Colors.black54),
                        ),
                        const Spacer(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Close'),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _openIdeaDetails(idea);
                              },
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }
                final p = snapPlan.data!;
                if (p.capitalRequired > 0) {
                  capitalCtl.text = p.capitalRequired.toStringAsFixed(0);
                }
                if (p.pricePerUnit > 0) {
                  priceCtl.text = p.pricePerUnit.toStringAsFixed(2);
                }
                if (p.estMonthlyUnits > 0) {
                  salesCtl.text = p.estMonthlyUnits.toString();
                }
                final steps = p.milestones;
                final estRevenue = (p.pricePerUnit * p.estMonthlyUnits)
                    .toDouble();
                final grossPct = p.grossMarginPct;
                final estCOGS =
                    estRevenue *
                    (1 - (grossPct.isNaN ? 0 : grossPct.clamp(0, 100) / 100.0));
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: ListView(
                    controller: controller,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.title.isNotEmpty ? p.title : idea,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      if (p.summary.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          p.summary,
                          style: const TextStyle(color: Colors.black87),
                        ),
                      ],
                      const SizedBox(height: 10),
                      const Text(
                        'Estimates',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          _chip(
                            'Price per item',
                            p.pricePerUnit > 0
                                ? p.pricePerUnit.toStringAsFixed(2)
                                : '—',
                          ),
                          _chip(
                            'Est. monthly sales',
                            p.estMonthlyUnits > 0
                                ? p.estMonthlyUnits.toString()
                                : '—',
                          ),
                          _chip(
                            'Estimated revenue',
                            estRevenue > 0
                                ? estRevenue.toStringAsFixed(0)
                                : '—',
                          ),
                          _chip(
                            'Gross margin %',
                            !grossPct.isNaN ? grossPct.toStringAsFixed(0) : '—',
                          ),
                          _chip(
                            'Estimated COGS (mo.)',
                            estCOGS > 0 ? estCOGS.toStringAsFixed(0) : '—',
                          ),
                          _chip(
                            'Estimated capital',
                            p.capitalRequired > 0
                                ? p.capitalRequired.toStringAsFixed(0)
                                : '—',
                          ),
                          _chip(
                            'Operating margin %',
                            !p.operatingMarginPct.isNaN
                                ? p.operatingMarginPct.toStringAsFixed(0)
                                : '—',
                          ),
                          _chip(
                            'Breakeven (months)',
                            p.breakevenMonths > 0
                                ? p.breakevenMonths.toStringAsFixed(1)
                                : '—',
                          ),
                        ],
                      ),
                      if (p.innovations.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Suggestions & Innovations',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        ...p.innovations.map(
                          (i) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.tips_and_updates_outlined,
                            ),
                            title: Text(i),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      const Text(
                        'Getting Started Steps',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      if (steps.isEmpty)
                        const Text('No steps generated yet.')
                      else
                        ...steps.asMap().entries.map(
                          (e) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              radius: 11,
                              child: Text(
                                '${e.key + 1}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                            title: Text(e.value),
                          ),
                        ),
                      const SizedBox(height: 14),
                      const Text(
                        'Quick Inputs (optional)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: capitalCtl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Estimated Capital',
                                hintText: '0',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: priceCtl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Price per item',
                                hintText: '0',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: salesCtl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Est. monthly sales (units)',
                          hintText: '0',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.add_task),
                          label: Text(
                            _creatingPlan ? 'Creating…' : 'Add to Plan',
                          ),
                          onPressed: steps.isEmpty || _creatingPlan
                              ? null
                              : () async {
                                  double toDouble(String s) {
                                    final v = double.tryParse(
                                      s.replaceAll(',', '').trim(),
                                    );
                                    return v == null || v.isNaN ? 0 : v;
                                  }

                                  int toInt(String s) {
                                    final v = int.tryParse(
                                      s.replaceAll(',', '').trim(),
                                    );
                                    return v ?? 0;
                                  }

                                  await _addIdeaToPlan(
                                    idea,
                                    steps,
                                    overrideCapital: toDouble(capitalCtl.text),
                                    overridePrice: toDouble(priceCtl.text),
                                    overrideUnits: toInt(salesCtl.text),
                                  );
                                },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _chip(String label, String value) {
    return Chip(label: Text('$label: $value'));
  }

  Future<void> _runSolutions() async {
    final ctx = _contextCtl.text.trim();
    // Log every button click regardless of input
    // ignore: avoid_print
    print(
      '[UI] Generate Strategies clicked. ctxLen=${ctx.length} preview="${ctx.length > 120 ? '${ctx.substring(0, 120)}…' : ctx}"',
    );
    if (ctx.isEmpty) {
      // ignore: avoid_print
      print('[UI] Context empty; skipping request.');
      return;
    }
    setState(() {
      _loadingSolutions = true;
      _solutionError = '';
    });
    try {
      final res = await _solutionService.generateFromContext(ctx);
      // ignore: avoid_print
      print('[UI] Solutions received: count=${res.length}');
      if (mounted) setState(() => _solutions = res);
    } catch (e) {
      // ignore: avoid_print
      print('[UI] Solutions error: $e');
      if (!mounted) return;
      setState(() {
        _solutionError = AiErrorMapper.map(e);
        _solutionErrorCode = e.toString().contains('missing_type')
            ? 'missing_type'
            : '';
      });
    } finally {
      if (mounted) setState(() => _loadingSolutions = false);
    }
  }

  Future<void> _addSuggestionToPlan(
    ProblemSolutionSuggestion s, {
    double? overrideCapital,
    double? overridePrice,
    int? overrideUnits,
  }) async {
    if (_creatingPlan) return;
    setState(() => _creatingPlan = true);
    try {
      final contextText = _contextCtl.text.trim();
      final planGen = await _aiPlanService.generate(
        context: contextText,
        suggestion: jsonEncode(s.toMap()),
      );
      double clampPct(double v) => v.isNaN ? 0 : v.clamp(0, 100);
      double clampNonNeg(double v) => v.isNaN ? 0 : (v < 0 ? 0 : v);
      final plan = Plan(
        id: '',
        businessId: '',
        title: planGen.title.isNotEmpty ? planGen.title : s.title,
        summary: planGen.summary,
        capitalEstimated: overrideCapital ?? planGen.capitalRequired,
        pricePerUnit: overridePrice ?? planGen.pricePerUnit,
        estMonthlySales: overrideUnits ?? planGen.estMonthlyUnits,
        salesAssumptions: planGen.salesAssumptions,
        growthPctMonth: clampPct(planGen.growthPctMonth),
        inventory: planGen.inventory
            .map(
              (i) => PlanItem(
                id: const Uuid().v4(),
                name: i.name,
                qty: i.qty,
                unitCost: i.unitCost,
              ),
            )
            .toList(),
        milestones:
            (planGen.milestones.isNotEmpty ? planGen.milestones : s.steps)
                .map((m) => Milestone(id: const Uuid().v4(), title: m))
                .toList(),
        expenses: planGen.expenses
            .map(
              (e) => ExpenseItem(
                id: const Uuid().v4(),
                name: e.name,
                monthlyCost: e.monthlyCost,
              ),
            )
            .toList(),
        innovations: planGen.innovations,
        grossMarginPct: clampPct(planGen.grossMarginPct),
        operatingMarginPct: clampPct(planGen.operatingMarginPct),
        breakevenMonths: clampNonNeg(planGen.breakevenMonths),
        createdAt: DateTime.now(),
        planVersion: planGen.planVersion,
      );
      await _planService.createPlan(plan);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Plan saved to My Plans')));
      // Navigate to My Plans tab (index depends on whether AI Ideas tab is present)
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => MainTabsPage(initialIndex: kAiIdeasEnabled ? 2 : 1),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Plan generation failed: $e')));
    } finally {
      if (mounted) setState(() => _creatingPlan = false);
    }
  }

  void _openSolutionDetails(ProblemSolutionSuggestion s) {
    final contextText = _contextCtl.text.trim();
    final fut = _aiPlanService.generate(
      context: contextText,
      suggestion: jsonEncode(s.toMap()),
    );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        final capitalCtl = TextEditingController(text: '0');
        final priceCtl = TextEditingController(text: '0');
        final salesCtl = TextEditingController(text: '0');
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (c, controller) {
            return FutureBuilder<AiGeneratedPlanResult>(
              future: fut,
              builder: (c2, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                if (snap.hasError) {
                  final friendly = AiErrorMapper.map(snap.error!);
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.title,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          friendly,
                          style: const TextStyle(color: Colors.red),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tip: If you hit daily limits, try again later. If it\'s a short-term spike, wait ~1 minute and retry.',
                          style: TextStyle(color: Colors.black54),
                        ),
                        const Spacer(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Close'),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _openSolutionDetails(s);
                              },
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }
                final p = snap.data!;
                if (p.capitalRequired > 0) {
                  capitalCtl.text = p.capitalRequired.toStringAsFixed(0);
                }
                if (p.pricePerUnit > 0) {
                  priceCtl.text = p.pricePerUnit.toStringAsFixed(2);
                }
                if (p.estMonthlyUnits > 0) {
                  salesCtl.text = p.estMonthlyUnits.toString();
                }
                final steps = p.milestones.isNotEmpty ? p.milestones : s.steps;
                final estRevenue = (p.pricePerUnit * p.estMonthlyUnits)
                    .toDouble();
                final grossPct = p.grossMarginPct;
                final estCOGS =
                    estRevenue *
                    (1 - (grossPct.isNaN ? 0 : grossPct.clamp(0, 100) / 100.0));
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: ListView(
                    controller: controller,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.title.isNotEmpty ? p.title : s.title,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      if (p.summary.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(p.summary),
                      ],
                      const SizedBox(height: 10),
                      const Text(
                        'Estimates',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          _chip(
                            'Price per item',
                            p.pricePerUnit > 0
                                ? p.pricePerUnit.toStringAsFixed(2)
                                : '—',
                          ),
                          _chip(
                            'Est. monthly sales',
                            p.estMonthlyUnits > 0
                                ? p.estMonthlyUnits.toString()
                                : '—',
                          ),
                          _chip(
                            'Estimated revenue',
                            estRevenue > 0
                                ? estRevenue.toStringAsFixed(0)
                                : '—',
                          ),
                          _chip(
                            'Gross margin %',
                            !grossPct.isNaN ? grossPct.toStringAsFixed(0) : '—',
                          ),
                          _chip(
                            'Estimated COGS (mo.)',
                            estCOGS > 0 ? estCOGS.toStringAsFixed(0) : '—',
                          ),
                          _chip(
                            'Estimated capital',
                            p.capitalRequired > 0
                                ? p.capitalRequired.toStringAsFixed(0)
                                : '—',
                          ),
                          _chip(
                            'Operating margin %',
                            !p.operatingMarginPct.isNaN
                                ? p.operatingMarginPct.toStringAsFixed(0)
                                : '—',
                          ),
                          _chip(
                            'Breakeven (months)',
                            p.breakevenMonths > 0
                                ? p.breakevenMonths.toStringAsFixed(1)
                                : '—',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (p.innovations.isNotEmpty) ...[
                        const Text(
                          'Suggestions & Innovations',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        ...p.innovations.map(
                          (i) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.tips_and_updates_outlined,
                            ),
                            title: Text(i),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      const Text(
                        'Step-by-step',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      ...steps.asMap().entries.map(
                        (e) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 11,
                            child: Text(
                              '${e.key + 1}',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          title: Text(e.value),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Quick Inputs (optional)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: capitalCtl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Capital needed',
                                hintText: '0',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: priceCtl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Price per unit',
                                hintText: '0',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: salesCtl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'First-month units',
                          hintText: '0',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                            label: const Text('Close'),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: _creatingPlan
                                ? null
                                : () async {
                                    double toDouble(String s) {
                                      final v = double.tryParse(
                                        s.replaceAll(',', '').trim(),
                                      );
                                      return v == null || v.isNaN ? 0 : v;
                                    }

                                    int toInt(String s) {
                                      final v = int.tryParse(
                                        s.replaceAll(',', '').trim(),
                                      );
                                      return v ?? 0;
                                    }

                                    await _addSuggestionToPlan(
                                      s,
                                      overrideCapital: toDouble(
                                        capitalCtl.text,
                                      ),
                                      overridePrice: toDouble(priceCtl.text),
                                      overrideUnits: toInt(salesCtl.text),
                                    );
                                  },
                            icon: const Icon(Icons.add_task),
                            label: Text(
                              _creatingPlan ? 'Creating…' : 'Add to Plan',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildIdeasTab() {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        children: [
          // Search input in a glass card
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.search, color: cs.onSurface.withOpacity(0.6)),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _queryCtl,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _runIdeas(),
                    decoration: const InputDecoration(
                      hintText: 'Search or describe a business idea',
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Search',
                  onPressed: _runIdeas,
                  icon: const Icon(Icons.arrow_forward_rounded),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_loadingIdeas) const LinearProgressIndicator(minHeight: 3),
          if (_ideaError.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _ideaError,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: _ideas.isEmpty && !_loadingIdeas
                ? const Center(
                    child: Text(
                      'Enter a keyword like "food", "tech", or describe a theme to get ideas.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 120),
                    itemCount: _ideas.length,
                    itemBuilder: (c, i) {
                      final idea = _ideas[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassCard(
                          gradient: const LinearGradient(
                            colors: [Color(0x334682B4), Color(0x1A4682B4)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          onTap: () => _openIdeaDetails(idea),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.lightbulb_outline),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      idea,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Suggestion #${i + 1}',
                                      style: TextStyle(
                                        color: cs.onSurface.withOpacity(0.7),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.copy),
                                onPressed: () {
                                  ScaffoldMessenger.of(c).showSnackBar(
                                    const SnackBar(
                                      content: Text('Copied idea'),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (kAiIdeasEndpoint.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Generated locally. Configure backend endpoint for richer AI output.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildProblemSolverTab() {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Context', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                SizedBox(
                  height: 140,
                  child: TextField(
                    controller: _contextCtl,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    decoration: const InputDecoration(
                      hintText:
                          'Describe your business, current challenges, goals, metrics, users...\nYou can paste multiple paragraphs.',
                      border: OutlineInputBorder(),
                      isDense: true,
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _loadingSolutions ? null : _runSolutions,
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('Generate Strategies'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: cs.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 6,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    IconButton(
                      tooltip: 'Clear',
                      onPressed: () {
                        _contextCtl.clear();
                        setState(() {
                          _solutions.clear();
                          _solutionError = '';
                        });
                      },
                      icon: const Icon(Icons.clear_all),
                    ),
                  ],
                ),
                if (_loadingSolutions)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator(minHeight: 3),
                  ),
                if (_solutionError.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _solutionError,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                if (!_loadingSolutions &&
                    _solutions.isEmpty &&
                    _solutionError.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Enter rich context then tap Generate. Examples: traction issues, churn, acquisition goal, launch plan.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _solutions.isEmpty
                ? const Center(child: Text('No strategies yet'))
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 120),
                    itemCount: _solutions.length,
                    itemBuilder: (c, i) {
                      final s = _solutions[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GlassCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            collapsedIconColor: cs.onSurface.withOpacity(0.6),
                            iconColor: cs.onSurface.withOpacity(0.8),
                            leading: const Icon(Icons.lightbulb_outline),
                            title: Text(
                              s.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(s.rationale),
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 8),
                                    ...s.steps.asMap().entries.map(
                                      (e) => ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: CircleAvatar(
                                          radius: 11,
                                          child: Text(
                                            '${e.key + 1}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        title: Text(e.value),
                                      ),
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: () =>
                                              _openSolutionDetails(s),
                                          icon: const Icon(Icons.info_outline),
                                          label: const Text('View details'),
                                        ),
                                        const SizedBox(width: 8),
                                        TextButton.icon(
                                          onPressed:
                                              _creatingPlan ||
                                                  (!(_health?.planSupported ??
                                                          true) &&
                                                      !_overridePlanLock)
                                              ? null
                                              : () => _addSuggestionToPlan(s),
                                          icon: const Icon(Icons.add_task),
                                          label: Text(
                                            _creatingPlan
                                                ? 'Creating…'
                                                : 'Add to Plan',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showTypeBanner =
        _ideaErrorCode == 'missing_type' ||
        _solutionErrorCode == 'missing_type';
    return Scaffold(
      body: Column(
        children: [
          SafeArea(bottom: false, child: _buildSegmentedTabs()),
          if (_healthLoading) const LinearProgressIndicator(minHeight: 2),
          if (!_healthLoading &&
              _health != null &&
              _health!.planSupported &&
              _showHealthBanner)
            Material(
              color: Colors.green.shade50,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.check_circle,
                      color: Colors.green,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'AI backend ready (v${_health!.version ?? '?'}) • Plan generation enabled',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.green,
                        ),
                      ),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: _runHealthCheck,
                      icon: const Icon(
                        Icons.refresh,
                        size: 18,
                        color: Colors.green,
                      ),
                      tooltip: 'Re-check',
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.close,
                        size: 18,
                        color: Colors.green,
                      ),
                      tooltip: 'Dismiss',
                      onPressed: () =>
                          setState(() => _showHealthBanner = false),
                    ),
                  ],
                ),
              ),
            ),
          if (!_healthLoading && _health != null && !_health!.planSupported)
            Material(
              color: Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.red,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Backend AI version: ${_health!.version ?? '?'} (need >=4). Reachable: ${_health!.reachable}. Message: ${_health!.message ?? '-'}${_health!.rawSnippet != null ? '\nSnippet: ${_health!.rawSnippet}' : ''}${!_overridePlanLock ? '\nAdd to Plan disabled until backend updated or FORCE pressed.' : '\nOverride active: attempting generation anyway.'}',
                        style: const TextStyle(fontSize: 12, color: Colors.red),
                      ),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: _runHealthCheck,
                      icon: const Icon(Icons.refresh, size: 18),
                      tooltip: 'Retry',
                    ),
                    if (!_overridePlanLock)
                      TextButton(
                        onPressed: () =>
                            setState(() => _overridePlanLock = true),
                        child: const Text(
                          'FORCE',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (showTypeBanner)
            Material(
              color: Colors.amber.shade100,
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Server reported missing_type. Client must send {"type":"..."}. Update or redeploy backend if this persists.',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() {
                        _ideaErrorCode = '';
                        _solutionErrorCode = '';
                      }),
                      tooltip: 'Dismiss',
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [_buildIdeasTab(), _buildProblemSolverTab()],
            ),
          ),
        ],
      ),
    );
  }
}
