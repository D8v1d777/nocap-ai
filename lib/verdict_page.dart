library verdict_page;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'classifier_service.dart';
import 'calibration.dart';
import 'explanations.dart';
import 'input_pipeline.dart';

/// Verdict page showing Scam / Suspicious / Safe with explanations
class VerdictPage extends StatefulWidget {
  final ProcessedInput input;
  final ClassificationResult result;
  final CalibrationManager calibration;
  final VoidCallback? onReanalyze;

  const VerdictPage({
    super.key,
    required this.input,
    required this.result,
    required this.calibration,
    this.onReanalyze,
  });

  @override
  State<VerdictPage> createState() => _VerdictPageState();
}

class _VerdictPageState extends State<VerdictPage> {
  late ClassificationResult _calibratedResult;
  late List<String> _explanations;
  String _displayLanguage = 'en';

  @override
  void initState() {
    super.initState();
    _calibratedResult = widget.calibration.apply(widget.result);
    _explanations = _generateExplanations();
    _displayLanguage = widget.input.detectedLanguage ?? 'en';
  }

  List<String> _generateExplanations() {
    final signals = SignalDetector.detectSignals(widget.input.text);
    return ExplanationGenerator.generate(
      verdict: _verdictLabel(_calibratedResult.label),
      probabilities: _calibratedResult.probabilities,
      language: _displayLanguage,
      signals: signals,
    );
  }

  String _verdictLabel(String label) {
    if (_calibratedResult.isUncertain) return 'suspicious';
    switch (label) {
      case 'scam':
        return 'scam';
      case 'spam':
        return 'suspicious';
      case 'safe':
        return 'safe';
      default:
        return 'suspicious';
    }
  }

  @override
  Widget build(BuildContext context) {
    final verdict = _verdictLabel(_calibratedResult.label);
    final color = _verdictColor(verdict);
    final icon = _verdictIcon(verdict);
    final title = _verdictTitle(verdict);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nocap AI — Analysis Result'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.language),
            onSelected: (lang) {
              setState(() {
                _displayLanguage = lang;
                _explanations = _generateExplanations();
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'en', child: Text('English')),
              const PopupMenuItem(value: 'hi', child: Text('हिंदी')),
              const PopupMenuItem(value: 'te', child: Text('తెలుగు')),
              const PopupMenuItem(value: 'bn', child: Text('বাংলা')),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Verdict Card
            Card(
              color: color.withOpacity(0.1),
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: color, width: 2),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(icon, size: 64, color: color),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _verdictSubtitle(verdict),
                      style: TextStyle(
                        fontSize: 16,
                        color: color.withOpacity(0.8),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (_calibratedResult.isUncertain) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.orange),
                        ),
                        child: const Text(
                          '⚠️ Uncertain — Low confidence prediction',
                          style: TextStyle(
                            color: Colors.orange,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    // Confidence bar
                    _ConfidenceBar(
                      probabilities: _calibratedResult.probabilities,
                      color: color,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Explanations
            const Text(
              'Why this verdict?',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ..._explanations.map((exp) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text(exp),
                    ),
                  ),
                )),

            const SizedBox(height: 24),

            // Probability breakdown
            const Text(
              'Probability Breakdown',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: _calibratedResult.probabilities.entries
                      .toList()
                        ..sort((a, b) => b.value.compareTo(a.value))
                        .map((e) => _ProbabilityRow(
                              label: _translateLabel(e.key),
                              probability: e.value,
                              color: _labelColor(e.key),
                            ))
                        .toList(),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Input preview
            Card(
              color: Colors.grey[100],
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Analyzed Text (${widget.input.source.name})',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      widget.input.text,
                      style: const TextStyle(fontSize: 14),
                    ),
                    if (widget.input.originalText != null) ...[
                      const SizedBox(height: 8),
                      const Divider(),
                      Text(
                        'Original (OCR)',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        widget.input.originalText!,
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Actions
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.onReanalyze,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Analyze Another'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _copyReport,
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy Report'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Disclaimer
            const Text(
              'This analysis runs entirely on your device. No message content is sent to any server. '
              'This tool assists with scam awareness but cannot guarantee safety. '
              'Always verify independently with official sources.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _copyReport() {
    final buffer = StringBuffer();
    buffer.writeln('Nocap AI Scam Analysis Report');
    buffer.writeln('==============================');
    buffer.writeln('Verdict: ${_verdictTitle(_verdictLabel(_calibratedResult.label))}');
    buffer.writeln('Confidence: ${(_calibratedResult.confidence * 100).toStringAsFixed(1)}%');
    buffer.writeln('Uncertain: ${_calibratedResult.isUncertain ? 'Yes' : 'No'}');
    buffer.writeln('');
    buffer.writeln('Probabilities:');
    for (final e in _calibratedResult.probabilities.entries) {
      buffer.writeln('  ${_translateLabel(e.key)}: ${(e.value * 100).toStringAsFixed(1)}%');
    }
    buffer.writeln('');
    buffer.writeln('Explanations:');
    for (final exp in _explanations) {
      buffer.writeln('  $exp');
    }
    buffer.writeln('');
    buffer.writeln('Source: ${widget.input.source.name}');
    buffer.writeln('Language: $_displayLanguage');

    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Report copied to clipboard')),
    );
  }

  Color _verdictColor(String verdict) {
    switch (verdict) {
      case 'scam':
        return Colors.red;
      case 'suspicious':
        return Colors.orange;
      case 'safe':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  IconData _verdictIcon(String verdict) {
    switch (verdict) {
      case 'scam':
        return Icons.warning_amber_rounded;
      case 'suspicious':
        return Icons.help_outline;
      case 'safe':
        return Icons.check_circle_outline;
      default:
        return Icons.help_outline;
    }
  }

  String _verdictTitle(String verdict) {
    switch (verdict) {
      case 'scam':
        return 'SCAM DETECTED';
      case 'suspicious':
        return 'SUSPICIOUS';
      case 'safe':
        return 'LIKELY SAFE';
      default:
        return 'UNCERTAIN';
    }
  }

  String _verdictSubtitle(String verdict) {
    switch (verdict) {
      case 'scam':
        return 'Strong indicators of fraud or theft attempt';
      case 'suspicious':
        return 'Some risk patterns detected — proceed with caution';
      case 'safe':
        return 'No strong risk indicators found';
      default:
        return 'Unable to determine with confidence';
    }
  }

  Color _labelColor(String label) {
    switch (label) {
      case 'scam':
        return Colors.red;
      case 'spam':
        return Colors.orange;
      case 'safe':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _translateLabel(String label) {
    const translations = {
      'safe': {'en': 'Safe', 'hi': 'सुरक्षित', 'te': 'సురక్షిత', 'bn': 'নিরাপদ'},
      'spam': {'en': 'Spam', 'hi': 'स्पैम', 'te': 'స్పామ్', 'bn': 'স্প্যাম'},
      'scam': {'en': 'Scam', 'hi': 'घोटाला', 'te': 'మోసం', 'bn': 'প্রতারণা'},
    };
    return translations[label]?[_displayLanguage] ?? label;
  }
}

/// Confidence bar visualization
class _ConfidenceBar extends StatelessWidget {
  final Map<String, double> probabilities;
  final Color color;

  const _ConfidenceBar({
    required this.probabilities,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final sorted = probabilities.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Model Confidence',
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        ...sorted.map((e) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_translateLabel(e.key), style: const TextStyle(fontSize: 14)),
                      Text('${(e.value * 100).toStringAsFixed(1)}%',
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: e.value,
                    backgroundColor: Colors.grey[300],
                    valueColor: AlwaysStoppedAnimation<Color>(_labelColor(e.key)),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            )),
      ],
    );
  }

  Color _labelColor(String label) {
    switch (label) {
      case 'scam':
        return Colors.red;
      case 'spam':
        return Colors.orange;
      case 'safe':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _translateLabel(String label) {
    const translations = {
      'safe': 'Safe',
      'spam': 'Spam',
      'scam': 'Scam',
    };
    return translations[label] ?? label;
  }
}

/// Probability row in breakdown
class _ProbabilityRow extends StatelessWidget {
  final String label;
  final double probability;
  final Color color;

  const _ProbabilityRow({
    required this.label,
    required this.probability,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 16)),
          ),
          Text(
            '${(probability * 100).toStringAsFixed(1)}%',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}