import 'package:flutter/material.dart';
import 'dart:async';
import '../../models/plan.dart';
import '../../services/plan_service.dart';
import '../../services/currency_scope.dart';
import '../../utils/currency_utils.dart';
import 'plan_detail_screen.dart';
import 'plan_editor_screen.dart';
import '../../widgets/glass_card.dart';

class PlanListScreen extends StatefulWidget {
  const PlanListScreen({super.key});
  @override
  State<PlanListScreen> createState() => _PlanListScreenState();
}

class _PlanListScreenState extends State<PlanListScreen> {
  final PlanService _service = PlanService();
  List<Plan> _plans = [];
  bool _loading = true;
  // currency now read from CurrencyScope
  final String _query = '';
  String _sort = 'date'; // 'date' | 'net'

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final plans = await _service.fetchPlans();
      if (mounted) {
        setState(() {
          _plans = plans;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _plans = [];
          _loading = false;
        });
      }
    }
  }

  List<Plan> get _filtered {
    final q = _query.trim().toLowerCase();
    var list = _plans
        .where((p) => q.isEmpty || p.title.toLowerCase().contains(q))
        .toList();
    if (_sort == 'net') {
      list.sort((a, b) => b.monthlyNetProfit.compareTo(a.monthlyNetProfit));
    } else {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return list;
  }

  double _progressOf(Plan p) {
    if (p.milestones.isEmpty) return 0.0;
    final done = p.milestones.where((m) => m.done).length;
    return done / p.milestones.length;
  }

  Future<void> _openEditor() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PlanEditorScreen()),
    );
    if (result == true) await _load();
  }

  Future<void> _openDetail(Plan p) async {
    final changed = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlanDetailScreen(plan: p)),
    );
    if (changed == true) await _load();
  }

  String _fmtDate(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    // Add generous bottom padding so the floating bottom nav and FAB don't hide the last items
    final double bottomPad = MediaQuery.of(context).padding.bottom + 120;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _filtered.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: PopupMenuButton<String>(
                        onSelected: (v) => setState(() => _sort = v),
                        itemBuilder: (c) => const [
                          PopupMenuItem(
                            value: 'date',
                            child: Text('Sort by date'),
                          ),
                          PopupMenuItem(
                            value: 'net',
                            child: Text('Sort by net profit'),
                          ),
                        ],
                        icon: const Icon(Icons.sort),
                      ),
                    ),
                  ),
                  const SizedBox(height: 64),
                  Icon(
                    Icons.workspace_premium,
                    size: 72,
                    color: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 16),
                  const Center(
                    child: Text(
                      'No plans yet',
                      style: TextStyle(fontSize: 18, color: Colors.black54),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 12,
                    ),
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Create your first plan'),
                      onPressed: () async => await _openEditor(),
                    ),
                  ),
                  SizedBox(height: bottomPad),
                ],
              )
            : ListView.separated(
                padding: EdgeInsets.fromLTRB(0, 12, 0, bottomPad),
                itemCount: _filtered.length + 1,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (c, i) {
                  if (i == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: PopupMenuButton<String>(
                              onSelected: (v) => setState(() => _sort = v),
                              itemBuilder: (c) => const [
                                PopupMenuItem(
                                  value: 'date',
                                  child: Text('Sort by date'),
                                ),
                                PopupMenuItem(
                                  value: 'net',
                                  child: Text('Sort by net profit'),
                                ),
                              ],
                              icon: const Icon(Icons.sort),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                          child: GlassCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: const TextField(
                              decoration: InputDecoration(
                                hintText: 'Search plans',
                                prefixIcon: Icon(Icons.search),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 12,
                                  horizontal: 8,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  final p = _filtered[i - 1];
                  final progress = _progressOf(p);
                  final netProfit = p.monthlyNetProfit;
                  final displayNet = netProfit < 0 ? 0.0 : netProfit;
                  final currency = CurrencyScope.of(context).currency;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: GlassCard(
                      onTap: () => _openDetail(p),
                      // Stronger blue tint for better contrast (matches Home)
                      gradient: const LinearGradient(
                        colors: [Color(0x664682B4), Color(0x334682B4)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: Colors.blue.shade600,
                            child: Text(
                              (p.title.isNotEmpty
                                  ? p.title[0].toUpperCase()
                                  : '?'),
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.title,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Chip(
                                      label: Text(
                                        'Net: ${formatCurrency(displayNet, currency)}/mo',
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    if (netProfit < 0)
                                      Chip(
                                        label: const Text('Needs adjustment'),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    Chip(
                                      label: Text(
                                        'Revenue: ${formatCurrency(p.monthlyRevenue, currency)}',
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    Chip(
                                      label: Text(
                                        'OpEx: ${formatCurrency(p.monthlyOperatingExpenses, currency)}',
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    Text(
                                      _fmtDate(p.createdAt),
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withOpacity(0.6),
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 6,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Icon(
                            Icons.chevron_right,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withOpacity(0.3),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        label: const Text('New Plan'),
        icon: const Icon(Icons.add),
        onPressed: () async => await _openEditor(),
      ),
    );
  }
}
