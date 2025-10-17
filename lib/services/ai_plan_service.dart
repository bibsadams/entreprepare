import 'dart:convert';
import '../config/ai_config.dart';
import 'ai_api_client.dart';
import '../utils/plan_templates.dart';

class AiGeneratedPlanResult {
  final String title;
  final String summary;
  final double pricePerUnit;
  final double capitalRequired;
  final int estMonthlyUnits;
  final List<String> salesAssumptions;
  final double growthPctMonth;
  final List<AiPlanInventoryItem> inventory;
  final List<AiPlanExpenseItem> expenses;
  final List<String> milestones;
  final List<String> innovations;
  final double grossMarginPct;
  final double operatingMarginPct;
  final double breakevenMonths;
  final int planVersion;
  AiGeneratedPlanResult({
    required this.title,
    required this.summary,
    required this.pricePerUnit,
    required this.capitalRequired,
    required this.estMonthlyUnits,
    required this.salesAssumptions,
    required this.growthPctMonth,
    required this.inventory,
    required this.expenses,
    required this.milestones,
    required this.innovations,
    required this.grossMarginPct,
    required this.operatingMarginPct,
    required this.breakevenMonths,
    required this.planVersion,
  });
}

class AiPlanInventoryItem {
  final String name;
  final int qty;
  final double unitCost;
  AiPlanInventoryItem({
    required this.name,
    required this.qty,
    required this.unitCost,
  });
}

class AiPlanExpenseItem {
  final String name;
  final double monthlyCost;
  AiPlanExpenseItem({required this.name, required this.monthlyCost});
}

class AiPlanService {
  late final AiApiClient _client;

  AiPlanService() {
    _client = AiApiClient(
      baseUrl: kAiMilestoneEndpoint,
      debug: kAiDebugLogging,
    );
  }
  Future<AiGeneratedPlanResult> generate({
    required String context,
    required String suggestion,
  }) async {
    if (!(kAiRemoteEnabled && kAiMilestoneEndpoint.isNotEmpty)) {
      throw Exception('Remote AI disabled. Configure endpoints and enable.');
    }
    try {
      final data = await _client.postType('plan', {
        'context': context,
        'suggestion': suggestion,
      });
      if (data['plan'] is Map) {
        final p = data['plan'] as Map<String, dynamic>;
        final pricing = (p['pricing'] as Map?) ?? {};
        final sales = (p['sales'] as Map?) ?? {};
        final metrics = (p['metrics'] as Map?) ?? {};
        List<AiPlanInventoryItem> inv = [];
        if (p['inventory'] is List) {
          inv = (p['inventory'] as List)
              .map(
                (e) => e is Map
                    ? AiPlanInventoryItem(
                        name: (e['name'] ?? '').toString(),
                        qty: (e['qty'] ?? 0) is int
                            ? e['qty'] as int
                            : int.tryParse(e['qty'].toString()) ?? 0,
                        unitCost: (e['unitCost'] ?? 0).toDouble(),
                      )
                    : null,
              )
              .whereType<AiPlanInventoryItem>()
              .toList();
        }
        List<AiPlanExpenseItem> exps = [];
        if (p['expenses'] is List) {
          exps = (p['expenses'] as List)
              .map(
                (e) => e is Map
                    ? AiPlanExpenseItem(
                        name: (e['name'] ?? '').toString(),
                        monthlyCost: (e['monthlyCost'] ?? 0).toDouble(),
                      )
                    : null,
              )
              .whereType<AiPlanExpenseItem>()
              .toList();
        }
        final base = AiGeneratedPlanResult(
          title: (p['title'] ?? '').toString(),
          summary: (p['summary'] ?? '').toString(),
          pricePerUnit: (pricing['pricePerUnit'] ?? 0).toDouble(),
          capitalRequired: (pricing['capitalRequired'] ?? 0).toDouble(),
          estMonthlyUnits: (sales['estMonthlyUnits'] ?? 0) is int
              ? sales['estMonthlyUnits'] as int
              : int.tryParse(sales['estMonthlyUnits'].toString()) ?? 0,
          salesAssumptions: (sales['assumptions'] as List? ?? [])
              .map((e) => e.toString())
              .toList(),
          growthPctMonth: (sales['growthPctMonth'] ?? 0).toDouble(),
          inventory: inv,
          expenses: exps,
          milestones: (p['milestones'] as List? ?? [])
              .map((e) => e.toString())
              .toList(),
          innovations: (p['innovations'] as List? ?? [])
              .map((e) => e.toString())
              .toList(),
          grossMarginPct: (metrics['grossMarginPct'] ?? 0).toDouble(),
          operatingMarginPct: (metrics['operatingMarginPct'] ?? 0).toDouble(),
          breakevenMonths: (metrics['breakevenMonths'] ?? 0).toDouble(),
          planVersion: (data['planVersion'] ?? p['planVersion'] ?? 1) is int
              ? (data['planVersion'] ?? p['planVersion'] ?? 1) as int
              : int.tryParse(
                      (data['planVersion'] ?? p['planVersion'] ?? '1')
                          .toString(),
                    ) ??
                    1,
        );
        return _ensureNonNegativeNet(base);
      }
      throw Exception('Malformed AI plan response');
    } on AiApiException catch (e) {
      final code = (e.code).toLowerCase();
      final msg = (e.message ?? '').toLowerCase();
      final rateOrBusy =
          code.contains('429') ||
          code.contains('rate') ||
          code.contains('model_unavailable') ||
          code.contains('groq_failed') ||
          code.contains('proxy_error') ||
          msg.contains('rate limit') ||
          msg.contains('tokens per day') ||
          msg.contains('tokens per minute');
      if (rateOrBusy) {
        return _fallbackFromTemplate(context: context, suggestion: suggestion);
      }
      throw Exception(
        'AI plan failed: ${e.code}${e.message != null ? ': ${e.message!}' : ''}',
      );
    }
  }

  Future<Map<String, dynamic>> regenerateFinancials({
    required String context,
  }) async {
    if (!(kAiRemoteEnabled && kAiMilestoneEndpoint.isNotEmpty)) {
      throw Exception('Remote AI disabled. Configure endpoints and enable.');
    }
    try {
      final data = await _client.postType('plan_financials', {
        'context': context,
      });
      if (data['plan'] is Map) {
        final p = data['plan'] as Map<String, dynamic>;
        return {
          'pricing': p['pricing'] ?? {},
          'sales': p['sales'] ?? {},
          'expenses': p['expenses'] ?? {},
          'inventory': p['inventory'] ?? {},
          'metrics': p['metrics'] ?? {},
          'projectedRevenueMonths': p['projectedRevenueMonths'] ?? [],
          'grossProfitMonths': p['grossProfitMonths'] ?? [],
          'netProfitMonths': p['netProfitMonths'] ?? [],
          'cumulativeNetProfitMonths': p['cumulativeNetProfitMonths'] ?? [],
          'computedBreakevenMonth': p['computedBreakevenMonth'],
          'validationWarnings': p['validationWarnings'] ?? [],
          'planVersion': data['planVersion'] ?? 4,
        };
      }
      throw Exception('Malformed plan_financials response');
    } on AiApiException catch (e) {
      throw Exception(
        'AI plan_financials failed: ${e.code}${e.message != null ? ': ${e.message!}' : ''}',
      );
    }
  }
}

AiGeneratedPlanResult _ensureNonNegativeNet(AiGeneratedPlanResult p) {
  // Compute averages and totals
  final avgUnitCost = p.inventory.isEmpty
      ? 0.0
      : p.inventory.map((i) => i.unitCost).fold<double>(0, (s, e) => s + e) /
            p.inventory.length;
  final opEx = p.expenses.fold<double>(0.0, (s, e) => s + e.monthlyCost);
  final units = (p.estMonthlyUnits <= 0) ? 50 : p.estMonthlyUnits;

  // Minimum price to break even: avg unit cost + opEx per unit
  final requiredPrice = avgUnitCost + (units > 0 ? opEx / units : 0.0);
  double price = p.pricePerUnit;
  bool adjusted = false;
  if (price < requiredPrice) {
    price = double.parse(requiredPrice.toStringAsFixed(2));
    adjusted = true;
  }

  final revenue = price * units;
  final cogs = avgUnitCost * units;
  final net = revenue - cogs - opEx;
  final grossMarginPct = revenue > 0
      ? ((revenue - cogs) / revenue) * 100.0
      : 0.0;
  final operatingMarginPct = revenue > 0 ? (net / revenue) * 100.0 : 0.0;
  final breakevenMonths = net > 0 && p.capitalRequired > 0
      ? (p.capitalRequired / net)
      : 0.0;

  final assumptions = List<String>.from(p.salesAssumptions);
  if (adjusted) {
    assumptions.add(
      'Auto-adjusted to break even: price set to ${price.toStringAsFixed(2)} for ${units} units/mo',
    );
  }

  return AiGeneratedPlanResult(
    title: p.title,
    summary: p.summary,
    pricePerUnit: price,
    capitalRequired: p.capitalRequired,
    estMonthlyUnits: units,
    salesAssumptions: assumptions,
    growthPctMonth: p.growthPctMonth,
    inventory: p.inventory,
    expenses: p.expenses,
    milestones: p.milestones,
    innovations: p.innovations,
    grossMarginPct: grossMarginPct,
    operatingMarginPct: operatingMarginPct,
    breakevenMonths: breakevenMonths,
    planVersion: p.planVersion,
  );
}

AiGeneratedPlanResult _fallbackFromTemplate({
  required String context,
  required String suggestion,
}) {
  String title = context.trim();
  try {
    final m = jsonDecode(suggestion);
    if (m is Map && (m['title'] ?? '').toString().trim().isNotEmpty) {
      title = m['title'].toString().trim();
    }
  } catch (_) {}
  final tmpl =
      getTemplateForTitle(title) ??
      const SuggestedPlanTemplate(
        capital: 1000,
        pricePerUnit: 100,
        estMonthlySales: 50,
        inventory: [
          {'name': 'Per-unit variable cost', 'qty': 1, 'unitCost': 20},
        ],
        milestones: [
          'Validate market and pricing',
          'Set up basic operations',
          'Acquire first customers',
          'Collect feedback and refine',
        ],
      );
  final price = tmpl.pricePerUnit;
  final units = tmpl.estMonthlySales;
  final capital = tmpl.capital;
  double perUnitCost = 0;
  if (tmpl.inventory.isNotEmpty) {
    final u = (tmpl.inventory.first['unitCost'] as num?)?.toDouble() ?? 0.0;
    perUnitCost = u;
  }
  final revenue = price * units;
  final cogs = perUnitCost * units;
  final opEx = revenue * 0.15;
  final grossMarginPct = revenue > 0
      ? ((revenue - cogs) / revenue) * 100.0
      : 0.0;
  final operatingMarginPct = revenue > 0
      ? ((revenue - cogs - opEx) / revenue) * 100.0
      : 0.0;
  final netProfit = revenue - cogs - opEx;
  final breakevenMonths = netProfit > 1 ? (capital / netProfit) : 0.0;
  final inv = tmpl.inventory
      .map(
        (e) => AiPlanInventoryItem(
          name: (e['name'] ?? 'Item').toString(),
          qty: (e['qty'] as int?) ?? 1,
          unitCost: (e['unitCost'] as num?)?.toDouble() ?? 0.0,
        ),
      )
      .toList();
  final expenses = <AiPlanExpenseItem>[
    AiPlanExpenseItem(name: 'Operating overhead', monthlyCost: opEx),
  ];
  final assumptions = <String>[
    'Price per unit: $price',
    'Estimated monthly units: $units',
    'Assumed per-unit cost: $perUnitCost',
  ];
  return _ensureNonNegativeNet(
    AiGeneratedPlanResult(
      title: title,
      summary: 'Offline estimate based on templates due to AI rate limits.',
      pricePerUnit: price,
      capitalRequired: capital,
      estMonthlyUnits: units,
      salesAssumptions: assumptions,
      growthPctMonth: 5.0,
      inventory: inv,
      expenses: expenses,
      milestones: tmpl.milestones,
      innovations: const <String>[],
      grossMarginPct: grossMarginPct,
      operatingMarginPct: operatingMarginPct,
      breakevenMonths: breakevenMonths,
      planVersion: 4,
    ),
  );
}
