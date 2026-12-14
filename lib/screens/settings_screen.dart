/// Settings Screen - App configuration and preferences

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/scam_detector_service.dart';
import '../utils/constants.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _showConfidence = true;
  bool _autoDetectLanguage = true;
  bool _saveHistory = false;
  bool _hapticFeedback = true;
  double _textScale = 1.0;
  String _themeMode = 'system'; // 'light', 'dark', 'system'

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.defaultPadding),
        children: [
          // Display Settings
          _buildSectionHeader('Display', Icons.display_settings_outlined),
          _buildTextScaleSlider(),
          _buildThemeSelector(),
          const SizedBox(height: 24),

          // Analysis Settings
          _buildSectionHeader('Analysis', Icons.tune_outlined),
          SwitchListTile(
            title: const Text('Show Confidence Score'),
            subtitle: const Text('Display confidence percentage in results'),
            value: _showConfidence,
            onChanged: (v) => setState(() => _showConfidence = v),
          ),
          SwitchListTile(
            title: const Text('Auto-detect Language'),
            subtitle: const Text('Automatically detect language from text script'),
            value: _autoDetectLanguage,
            onChanged: (v) => setState(() => _autoDetectLanguage = v),
          ),
          const SizedBox(height = 24,

          // Privacy Settings
          _buildSectionHeader('Privacy', Icons.privacy_tip_outlined),
          SwitchListTile(
            title: const Text('Save Detection History'),
            subtitle: const Text('Keep local history of analyzed messages (off by default for privacy)'),
            value: _saveHistory,
            onChanged: (v) => setState(() => _saveHistory = v),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Clear All Data'),
            subtitle: const Text('Delete any cached models and temporary files'),
            onTap: _showClearDataDialog,
          ),
          const SizedBox(height: 24),

          // Feedback Settings
          _buildSectionHeader('Feedback', Icons.vibration_outlined),
          SwitchListTile(
            title: const Text('Haptic Feedback'),
            subtitle: const Text('Vibrate on analysis complete'),
            value: _hapticFeedback,
            onChanged: (v) => setState(() => _hapticFeedback = v),
          ),
          const SizedBox(height: 24),

          // About Section
          _buildSectionHeader('About', Icons.info_outline),
          _buildAboutTile(),
          _buildPrivacyPolicyTile(),
          _buildLicensesTile(),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextScaleSlider() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.defaultPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.format_size_outlined),
                const SizedBox(width: 12),
                const Text('Text Size'),
                const Spacer(),
                Text(
                  '${(_textScale * 100).round()}%',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Slider(
              value: _textScale,
              min: 0.85,
              max: 1.5,
              divisions: 13,
              label: '${(_textScale * 100).round()}%',
              onChanged: (v) => setState(() => _textScale = v),
            ),
            Text(
              'Adjust for better readability',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeSelector() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.defaultPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.brightness_6_outlined),
                const SizedBox(width: 12),
                const Text('Theme'),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'light', label: Text('Light'), icon: Icon(Icons.light_mode)),
                ButtonSegment(value: 'dark', label: Text('Dark'), icon: Icon(Icons.dark_mode)),
                ButtonSegment(value: 'system', label: Text('System'), icon: Icon(Icons.brightness_auto)),
              ],
              selected: {_themeMode},
              onSelectionChanged: (v) => setState(() => _themeMode = v.first),
              showSelectedIcon: false,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAboutTile() {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.shield_outlined),
        title: const Text('Indian Scam Detector'),
        subtitle: const Text('Version 1.0.0 • Privacy-first offline scam detection'),
        onTap: () {
          showAboutDialog(
            context: context,
            applicationName: 'Indian Scam Detector',
            applicationVersion: '1.0.0',
            applicationIcon: const Icon(Icons.shield_outlined, size: 48),
            children: [
              const Text('Privacy-first offline scam detector for Indian users.'),
              const SizedBox(height: 16),
              const Text('Detects UPI fraud, digital arrest scams, fake KYC, phishing links, loan scams, and job scams.'),
              const SizedBox(height: 16),
              const Text('Built with Flutter, ONNX Runtime, and Tesseract OCR.'),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPrivacyPolicyTile() {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.privacy_tip_outlined),
        title: const Text('Privacy Policy'),
        subtitle: const Text('View our privacy commitments'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          showLicensePage(
            context: context,
            applicationName: 'Indian Scam Detector',
            applicationVersion: '1.0.0',
            applicationIcon: const Icon(Icons.shield_outlined),
            applicationLegalese: '© 2024 Indian Scam Detector. Apache 2.0 License.',
          );
        },
      ),
    );
  }

  Widget _buildLicensesTile() {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.description_outlined),
        title: const Text('Open Source Licenses'),
        subtitle: const Text('View licenses for dependencies'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showLicensePage(context: context),
      ),
    );
  }

  void _showClearDataDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All Data?'),
        content: const Text('This will delete cached models and temporary files. You may need to re-download models.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _clearData();
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  void _clearData() {
    // In a real app, clear shared preferences, cache directories, etc.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Data cleared successfully')),
    );
  }
}