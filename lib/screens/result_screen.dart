/// Result Screen - Displays scam detection verdict with explanation

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../models/scam_result.dart';
import '../services/scam_detector_service.dart';
import '../utils/constants.dart';
import '../widgets/verdict_card.dart';
import '../widgets/explanation_card.dart';
import '../widgets/matched_rules_chip.dart';

class ResultScreen extends StatefulWidget {
  final ScamResult result;
  final ScamDetectorService detectorService;

  const ResultScreen({
    super.key,
    required this.result,
    required this.detectorService,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> with TickerProviderStateMixin {
  late AnimationController _slideController;
  late AnimationController _scaleController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _scaleAnimation;
  bool _showDetails = false;

  @override
  void initState() {
    super.initState();

    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _scaleController,
      curve: Curves.elasticOut,
    ));

    _slideController.forward();
    _scaleController.forward();
    HapticFeedback.heavyImpact();
  }

  @override
  void dispose() {
    _slideController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  void _onSharePressed() {
    final lang = widget.detectorService.getLanguage(widget.result.language);
    final verdictLabel = widget.result.getLocalizedVerdict(lang);

    final text = '''
Indian Scam Detector Result
============================
Verdict: $verdictLabel (${(widget.result.confidence * 100).toStringAsFixed(1)}%)
Language: ${lang.nativeName}

Explanation:
${widget.result.explanation}

Processing Time: ${widget.result.processingTime.inMilliseconds}ms
${widget.result.fromOCR ? 'Source: Screenshot (OCR)' : 'Source: Text Input'}
''';

    Share.share(text, subject: 'Scam Detection Result');
  }

  void _onReanalyzePressed() {
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lang = widget.detectorService.getLanguage(widget.result.language);
    final verdictLabel = widget.result.getLocalizedVerdict(lang);

    return Scaffold(
      backgroundColor: widget.result.verdict.color.withOpacity(0.08),
      appBar: AppBar(
        title: const Text('Analysis Result'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: theme.colorScheme.onSurface,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: _onSharePressed,
            tooltip: 'Share Result',
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(AppConstants.defaultPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Main verdict card with animation
              SlideTransition(
                position: _slideAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: VerdictCard(
                    verdict: widget.result.verdict,
                    confidence: widget.result.confidence,
                    verdictLabel: verdictLabel,
                    processingTime: widget.result.processingTime,
                    fromOCR: widget.result.fromOCR,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Explanation card
              SlideTransition(
                position: _slideAnimation,
                child: ExplanationCard(
                  explanation: widget.result.getLocalizedExplanation(lang),
                  language: lang,
                ),
              ),

              const SizedBox(height: 16),

              // Matched rules (if any)
              if (widget.result.matchedRules.isNotEmpty) ...[
                SlideTransition(
                  position: _slideAnimation,
                  child: MatchedRulesChips(
                    rules: widget.result.matchedRules,
                    language: widget.result.language,
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // Original text (if from OCR or long text)
              if (widget.result.originalText != null &&
                  widget.result.originalText!.length > 50) ...[
                _buildOriginalTextCard(),
                const SizedBox(height: 24),
              ],

              // Action buttons
              _buildActionButtons(),

              const SizedBox(height: 16),

              // Disclaimer
              _buildDisclaimer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOriginalTextCard() {
    return Card(
      child: ExpansionTile(
        title: Text(
          'Original Text',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        leading: const Icon(Icons.text_snippet_outlined),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SelectableText(
              widget.result.originalText!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontFamily: 'monospace',
                    fontSize: 13,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        // Primary action - Analyze another
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _onReanalyzePressed,
            icon: const Icon(Icons.refresh),
            label: const Text('Analyze Another Message'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Secondary actions
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: widget.result.explanation));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Explanation copied')),
                  );
                },
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Copy Explanation'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _onSharePressed,
                icon: const Icon(Icons.share_outlined),
                label: const Text('Share Result'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDisclaimer() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 18,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'This is an automated analysis. Always verify independently before taking financial action. '
              'Report scams to cybercrime.gov.in or call 1930.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}