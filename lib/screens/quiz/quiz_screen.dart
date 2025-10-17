import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../config/auth_toggle.dart';
import '../../models/quiz_question.dart';
import '../../services/quiz_service.dart';
import '../../screens/quiz/result_screen.dart';
import '../../models/business.dart';
import '../../widgets/glass_card.dart';

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final QuizService _quizService = QuizService();
  late final List<QuizQuestion> _questions;
  final PageController _pageController = PageController();
  final Map<String, dynamic> _answers = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _questions = _quizService.getQuestions();
  }

  void _selectChoice(String questionId, String choice) {
    setState(() => _answers[questionId] = choice);
  }

  void _setSlider(String questionId, double value) {
    setState(() => _answers[questionId] = value.round());
  }

  bool _hasAnswer(String id) => _answers.containsKey(id);

  Future<void> _nextPage() async {
    final current = _pageController.page?.round() ?? 0;
    if (!_hasAnswer(_questions[current].id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an answer to continue')),
      );
      return;
    }
    if (current < _questions.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.ease,
      );
    } else {
      await _submit();
    }
  }

  void _prevPage() {
    if (_pageController.page! > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.ease,
      );
    }
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      if (!kAuthDisabled) {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Not logged in')));
          setState(() => _saving = false);
          return;
        }
      }

      await _quizService.saveAnswers(_answers);

      // try computing top businesses here with a short timeout
      // increase timeout to give compute a bit more time on larger datasets
      List<Business>? top;
      try {
        top = await _quizService
            .getTopBusinesses(_answers, topN: 3)
            .timeout(const Duration(seconds: 8)); // increased timeout
        // top may be an empty list meaning "no matches" (keep that)
      } on TimeoutException {
        // explicitly indicate "not computed" so ResultScreen will fetch/retry in background
        top = null;
      } catch (e) {
        // on other errors we also let ResultScreen try to fetch
        top = null;
      }

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ResultScreen(answers: _answers, topBusinesses: top),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Save failed: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildChoiceButton(String qid, String option) {
    final selected = _answers[qid] == option;
    const brandChoice = Color(0xFF8B4153);
    final cs = Theme.of(context).colorScheme;
    return GlassCard(
      onTap: () => _selectChoice(qid, option),
      gradient: selected
          ? const LinearGradient(
              colors: [brandChoice, brandChoice],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            )
          : null,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? brandChoice : cs.onSurface.withOpacity(0.45),
                width: 2,
              ),
              color: selected ? brandChoice : Colors.transparent,
            ),
            child: selected
                ? const Icon(Icons.check, size: 14, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              option,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : cs.onSurface.withOpacity(0.95),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionPage(QuizQuestion q) {
    final cs = Theme.of(context).colorScheme;
    final currentIndex =
        (_pageController.hasClients ? _pageController.page?.round() ?? 0 : 0) +
        1;
    final total = _questions.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Question header in a glass card
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        q.question,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primary.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: cs.primary.withOpacity(0.22)),
                      ),
                      child: Text(
                        '$currentIndex / $total',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: cs.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: currentIndex / total,
                    color: cs.primary,
                    backgroundColor: cs.primary.withOpacity(0.12),
                    minHeight: 6,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          if (q.type == 'choice')
            ...q.options.map(
              (opt) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6.0),
                child: _buildChoiceButton(q.id, opt),
              ),
            ),

          if (q.type == 'slider') ...[
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your selection: ${(_answers[q.id] ?? q.sliderMin ?? 0).toString()}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Slider(
                    min: (q.sliderMin ?? 0).toDouble(),
                    max: (q.sliderMax ?? 10).toDouble(),
                    divisions: q.sliderDivisions,
                    activeColor: const Color(0xFF8B4153),
                    value: (_answers[q.id] ?? q.sliderMin ?? 0).toDouble(),
                    onChanged: (v) => _setSlider(q.id, v),
                  ),
                ],
              ),
            ),
          ],

          const Spacer(),

          // Action row
          Row(
            children: [
              if ((_pageController.hasClients
                      ? _pageController.page?.round() ?? 0
                      : 0) >
                  0)
                Expanded(
                  child: OutlinedButton(
                    onPressed: _prevPage,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: cs.primary.withOpacity(0.5)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Back'),
                  ),
                ),
              if ((_pageController.hasClients
                      ? _pageController.page?.round() ?? 0
                      : 0) >
                  0)
                const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _nextPage,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    backgroundColor: cs.primary,
                    foregroundColor: Colors.white,
                    elevation: 6,
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(q == _questions.last ? 'Submit' : 'Next'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = _questions.length;
    final current =
        (_pageController.hasClients ? (_pageController.page ?? 0) : 0) + 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Gradient header replacing solid AppBar
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: cs.primary, // solid color, no fading
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.10),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Lifestyle Quiz',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: current / total,
                      color: Colors.white,
                      backgroundColor: Colors.white.withOpacity(0.35),
                      minHeight: 6,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: PageView.builder(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: total,
                itemBuilder: (context, index) =>
                    _buildQuestionPage(_questions[index]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
