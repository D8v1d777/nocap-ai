/// Home Screen - Main entry point for the scam detector app

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/scam_result.dart';
import '../services/scam_detector_service.dart';
import '../utils/constants.dart';
import '../widgets/verdict_card.dart';
import '../widgets/input_section.dart';
import '../widgets/language_selector.dart';
import '../widgets/stats_bar.dart';
import 'result_screen.dart';

class HomeScreen extends StatefulWidget {
  final ScamDetectorService detectorService;

  const HomeScreen({
    super.key,
    required this.detectorService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _textFocusNode = FocusNode();
  SupportedLanguage _selectedLanguage = SupportedLanguage.english;
  bool _isProcessing = false;
  bool _showStats = false;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    _textFocusNode.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _onAnalyzePressed() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      _showSnackBar('Please enter a message to analyze');
      return;
    }

    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    try {
      final result = await widget.detectorService.detectFromText(
        text: text,
        language: _selectedLanguage.code,
      );

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ResultScreen(
              result: result,
              detectorService: widget.detectorService,
            ),
          ),
        );
      }
    } catch (e) {
      _showSnackBar('Analysis failed: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _onScreenshotPressed() async {
    _showSnackBar('Screenshot analysis coming in Phase 3');
  }

  Future<void> _onPastePressed() async {
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    if (clipboardData?.text != null && clipboardData!.text!.isNotEmpty) {
      _textController.text = clipboardData.text!;
      _showSnackBar('Pasted from clipboard');
    } else {
      _showSnackBar('Clipboard is empty');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Indian Scam Detector'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.colorScheme.surface,
        foregroundColor: theme.colorScheme.onSurface,
        actions: [
          IconButton(
            icon: const Icon(Icons.analytics_outlined),
            onPressed: () => setState(() => _showStats = !_showStats),
            tooltip: 'Statistics',
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.pushNamed(context, '/settings'),
            tooltip: 'Settings',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Status indicator
            _buildStatusBar(),

            // Main content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(AppConstants.defaultPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Language selector
                    LanguageSelector(
                      selectedLanguage: _selectedLanguage,
                      onChanged: (lang) => setState(() => _selectedLanguage = lang),
                    ),

                    const SizedBox(height: 24),

                    // Input section
                    InputSection(
                      controller: _textController,
                      focusNode: _textFocusNode,
                      onAnalyze: _onAnalyzePressed,
                      onPaste: _onPastePressed,
                      onScreenshot: _onScreenshotPressed,
                      isProcessing: _isProcessing,
                      selectedLanguage: _selectedLanguage,
                    ),

                    const SizedBox(height: 24),

                    // Quick examples
                    _buildQuickExamples(),

                    const SizedBox(height: 24),

                    // Stats bar (collapsible)
                    if (_showStats) ...[
                      StatsBar(detectorService: widget.detectorService),
                      const SizedBox(height: 16),
                    ],

                    // Privacy notice
                    _buildPrivacyNotice(),
                  ],
                ),
              ),
            ),

            // Bottom action bar
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBar() {
    final onnxLoaded = widget.detectorService.isOnnxLoaded;
    final ocrLoaded = widget.detectorService.isOcrLoaded;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          _buildStatusChip('Rules Engine', true, Icons.check_circle),
          const SizedBox(width: 12),
          _buildStatusChip('ML Classifier', onnxLoaded, onnxLoaded ? Icons.check_circle : Icons.cloud_off),
          const SizedBox(width: 12),
          _buildStatusChip('OCR', ocrLoaded, ocrLoaded ? Icons.check_circle : Icons.cloud_off),
          const Spacer(),
          if (!onnxLoaded || !ocrLoaded)
            Text(
              'Offline Mode',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String label, bool active, IconData icon) {
    final color = active
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w500,
              ),
        ),
      ],
    );
  }

  Widget _buildQuickExamples() {
    final examples = [
      {
        'label': 'UPI Scam',
        'text': 'URGENT: Your account credited ₹50,000. Click bit.ly/verify to confirm transfer.',
        'icon': Icons.warning_amber_rounded,
      },
      {
        'label': 'Fake KYC',
        'text': 'Dear Customer, Your KYC expires today. Update now: tinyurl.com/kyc-update',
        'icon': Icons.credit_card_off,
      },
      {
        'label': 'Digital Arrest',
        'text': 'CBI has filed case against you. Pay ₹10,000 to avoid digital arrest. Call 9876543210',
        'icon': Icons.gavel,
      },
      {
        'label': 'Legitimate OTP',
        'text': 'Your OTP for transaction ₹5000 is 123456. Do not share with anyone. -HDFC Bank',
        'icon': Icons.verified,
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Examples',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: examples.map((ex) {
            return ActionChip(
              avatar: Icon(ex['icon'] as IconData, size: 18),
              label: Text(ex['label'] as String),
              onPressed: () {
                _textController.text = ex['text'] as String;
                _textFocusNode.requestFocus();
              },
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildPrivacyNotice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.2),
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.security_outlined,
            color: Theme.of(context).colorScheme.primary,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Privacy First',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'All analysis runs on your device. No data leaves your phone. Ever.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(AppConstants.defaultPadding),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
            width: 0.5,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _onPastePressed,
                icon: const Icon(Icons.content_paste),
                label: const Text('Paste'),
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
              flex: 2,
              child: AnimatedScale(
                scale: _isProcessing ? 1.0 : _pulseAnimation.value,
                duration: const Duration(milliseconds: 100),
                child: FilledButton.icon(
                  onPressed: _isProcessing ? null : _onAnalyzePressed,
                  icon: _isProcessing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.shield_outlined),
                  label: Text(_isProcessing ? 'Analyzing...' : 'Analyze Message'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}