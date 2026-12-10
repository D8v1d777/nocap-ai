library main;

import 'package:flutter/material.dart';
import 'input_pipeline.dart';
import 'classifier_service.dart';
import 'calibration.dart';
import 'verdict_page.dart';
import 'privacy.dart';
import 'notification_settings_page.dart';
import 'notification_listener.dart';

void main() => runApp(const NocapApp());

class NocapApp extends StatelessWidget {
  const NocapApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Nocap AI',
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: Colors.indigo,
          brightness: Brightness.light,
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: Colors.indigo,
          brightness: Brightness.dark,
        ),
        home: const HomePage(),
        debugShowCheckedModeBanner: false,
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ClassifierService _classifier = ClassifierService();
  final CalibrationManager _calibration = CalibrationManager.identity();
  final TextEditingController _textController = TextEditingController();
  bool _isInitializing = true;
  bool _isClassifying = false;
  String? _initError;

  @override
  void initState() {
    super.initState();
    _initializeClassifier();
    _checkShareIntent();
    _initializeNotificationListener();
  }

  Future<void> _initializeNotificationListener() async {
    // Initialize notification listener service in background
    // This is opt-in, so we just prepare the service
    try {
      final listener = NotificationListenerService();
      await listener.initialize();
      // Don't keep reference - service manages its own lifecycle
    } catch (e) {
      // Notification listener not available on this platform
      SecureLogger.logError(e, StackTrace.current, context: 'notification_listener_init');
    }
  }

  Future<void> _initializeClassifier() async {
    setState(() => _isInitializing = true);

    final success = await _classifier.initialize(
      modelAsset: 'assets/models/scam-classifier.onnx',
      metadataAsset: 'assets/models/scam-classifier-metadata.json',
      vocabAsset: 'assets/tokenizer/vocab.txt',
      maxLength: 512,
    );

    setState(() {
      _isInitializing = false;
      if (!success) {
        _initError = _classifier.initializationError ?? 'Unknown error';
      }
    });
  }

  Future<void> _checkShareIntent() async {
    // Check if app was launched via share intent
    final hasShared = await InputPipeline.hasShareIntent();
    if (hasShared) {
      final text = await InputPipeline.getSharedText();
      if (text != null && text.isNotEmpty) {
        await _analyzeText(text, InputSource.share);
      }
    }
  }

  Future<void> _analyzePastedText() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    await _analyzeText(text, InputSource.paste);
  }

  Future<void> _analyzeText(String text, InputSource source) async {
    setState(() => _isClassifying = true);

    try {
      final input = await InputPipeline.processPaste(text);

      SecureLogger.logInput(source.name, text);

      final result = await _classifier.classify(input.text);

      SecureLogger.logClassification(result);

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => VerdictPage(
            input: input,
            result: result,
            calibration: _calibration,
            onReanalyze: () => Navigator.pop(context),
          ),
        ),
      );
    } catch (e, stack) {
      SecureLogger.logError(e, stack, context: 'classify');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Analysis failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isClassifying = false);
    }
  }

  Future<void> _pickScreenshot() async {
    // TODO: Implement image picker
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Screenshot analysis coming soon')),
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    _classifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nocap AI'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_active),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const NotificationSettingsPage()),
            ),
            tooltip: 'Notification Protection',
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: _showInfoDialog,
            tooltip: 'About',
          ),
        ],
      ),
      body: _isInitializing
          ? const Center(child: CircularProgressIndicator())
          : _initError != null
              ? _buildErrorState()
              : _buildInputUI(),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            const Text(
              'Verified detection model unavailable',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            const Text(
              'This build does not contain a validated scam-classification model. '
              'The ONNX benchmark feature extractor cannot produce scam, suspicious, or safe verdicts. '
              'Nocap will not guess or present benchmark output as a detection result.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _initError!,
              style: const TextStyle(color: Colors.grey, fontSize: 11),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _initializeClassifier,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputUI() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Status indicator
          Card(
            color: Colors.green.withOpacity(0.1),
            child: const ListTile(
              leading: Icon(Icons.security, color: Colors.green),
              title: Text('Ready — Offline Mode'),
              subtitle: Text(
                'All processing happens on your device. No data leaves your phone.',
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Text input
          const Text(
            'Paste or type a message',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _textController,
            maxLines: 6,
            minLines: 3,
            decoration: InputDecoration(
              hintText: 'Paste suspicious SMS, WhatsApp message, or email here...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Colors.grey[50],
            ),
          ),

          const SizedBox(height: 16),

          // Analyze button
          FilledButton.icon(
            onPressed: _isClassifying ? null : _analyzePastedText,
            icon: _isClassifying
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search),
            label: Text(_isClassifying ? 'Analyzing...' : 'Analyze Message'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),

          const SizedBox(height: 24),

          // Alternative inputs
          const Divider(),
          const SizedBox(height: 8),
          const Text(
            'Or analyze from',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickScreenshot,
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Screenshot'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Share a message to Nocap AI from any app'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.share),
                  label: const Text('Share Sheet'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Supported languages
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Supported Languages',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _LanguageChip('English', 'en', Icons.check_circle, Colors.green),
                      _LanguageChip('हिंदी (Hindi)', 'hi', Icons.check_circle, Colors.green),
                      _LanguageChip('తెలుగు (Telugu)', 'te', Icons.check_circle, Colors.green),
                      _LanguageChip('বাংলা (Bengali)', 'bn', Icons.check_circle, Colors.green),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Disclaimer
          const Text(
            'Privacy First: This app runs 100% offline. '
            'No message content is ever sent to any server. '
            'Results are for awareness only — always verify with official sources.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('About Nocap AI'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nocap AI is an offline scam message detector for Indian users.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12),
              Text('Detects: UPI fraud, KYC scams, OTP theft, job/loan scams, '
                   'courier fraud, digital arrest threats, and more.'),
              SizedBox(height: 12),
              Text('Languages: English, Hindi, Telugu, Bengali (code-mixed supported)'),
              SizedBox(height: 12),
              Text('Privacy: 100% offline. No network permissions. '
                   'No message content logged or transmitted.'),
              SizedBox(height: 12),
              Text('⚠️ This tool assists with awareness but cannot guarantee safety. '
                   'Always verify independently with your bank or official sources.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}

class _LanguageChip extends StatelessWidget {
  final String label;
  final String code;
  final IconData icon;
  final Color color;

  const _LanguageChip(this.label, this.code, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16, color: color),
      label: Text('$label ($code)'),
      backgroundColor: color.withOpacity(0.1),
    );
  }
}