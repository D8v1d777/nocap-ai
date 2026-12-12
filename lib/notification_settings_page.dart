/// Notification Protection Settings Page
///
/// UI for managing opt-in notification monitoring:
/// - Notification access status and settings deep-link
/// - Source app selection
/// - Privacy and behavior explanations
library notification_settings_page;

import 'dart:async';

import 'package:flutter/material.dart';
import 'notification_listener.dart';

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({
    super.key,
    this.listener,
  });

  final NotificationListenerService? listener;

  @override
  State<NotificationSettingsPage> createState() => _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  late final NotificationListenerService _listener;

  StreamSubscription<NotificationAccessStatus>? _statusSub;
  StreamSubscription<List<SourceApp>>? _appsSub;

  NotificationAccessStatus _currentStatus = NotificationAccessStatus.unknown;
  List<SourceApp> _availableApps = [];
  bool _isLoading = true;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _listener = widget.listener ?? NotificationListenerService();
    _initialize();
  }

  Future<void> _initialize() async {
    // Subscribe to streams BEFORE awaiting initialize() so we don't miss
    // initial events emitted during initialization.
    _statusSub = _listener.statusStream.listen((status) {
      if (!_isDisposed && mounted) {
        setState(() => _currentStatus = status);
      }
    });

    _appsSub = _listener.appsStream.listen((apps) {
      if (!_isDisposed && mounted) {
        setState(() => _availableApps = apps);
      }
    });

    try {
      await _listener.initialize();
    } catch (e) {
      // Initialization failure - ensure we don't leave loading indicator permanently active
      if (!_isDisposed && mounted) {
        setState(() {
          _currentStatus = NotificationAccessStatus.notSupported;
          _isLoading = false;
        });
      }
      return;
    }

    if (!_isDisposed && mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _statusSub?.cancel();
    _appsSub?.cancel();
    // Only dispose the listener if we own it (i.e., it wasn't injected)
    // In tests, the mock is owned by the test and should not be disposed here.
    // The production singleton manages its own lifecycle.
    if (identical(_listener, NotificationListenerService())) {
      // This is the production singleton - don't dispose it as it's shared
    } else {
      // Injected dependency - dispose if it has a dispose method
      _listener.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notification Protection'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: _showInfoDialog,
            tooltip: 'How it works',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildContent(),
    );
  }

  Widget _buildContent() {
    final children = [
      // Status Card
      _buildStatusCard(),
      const SizedBox(height: 24),

      // What Nocap monitors
      _buildWhatWeMonitorCard(),
      const SizedBox(height: 24),

      // Source App Selection
      _buildSourceAppSelection(),
      const SizedBox(height: 24),

      // Privacy & Behavior
      _buildPrivacyCard(),
      const SizedBox(height: 24),

      // Limitations
      _buildLimitationsCard(),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildStatusCard() {
    final isEnabled = _currentStatus == NotificationAccessStatus.enabled;

    return Card(
      color: isEnabled
          ? Colors.green.withOpacity(0.1)
          : Colors.orange.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isEnabled ? Icons.check_circle : Icons.warning,
                  color: isEnabled ? Colors.green : Colors.orange,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEnabled ? 'Notification Access Enabled' : 'Notification Access Disabled',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isEnabled
                            ? 'Nocap is monitoring notifications from your selected apps.'
                            : 'Enable notification access to start monitoring.',
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (!isEnabled)
              FilledButton.icon(
                onPressed: () async {
                  await _listener.openNotificationSettings();
                },
                icon: const Icon(Icons.settings),
                label: const Text('Open Notification Access Settings'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: () async {
                  await _listener.openNotificationSettings();
                },
                icon: const Icon(Icons.manage_accounts),
                label: const Text('Manage Notification Access'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildWhatWeMonitorCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'What Nocap Monitors',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              'When notification access is enabled, Nocap only sees the notification content '
              'that Android makes available. This includes:',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            _buildFeatureRow(Icons.title, 'Notification title', 'The app name or sender name'),
            _buildFeatureRow(Icons.text_fields, 'Notification text', 'Preview text shown in notification'),
            _buildFeatureRow(Icons.expand_more, 'Expanded text', 'Full message when notification is expanded'),
            _buildFeatureRow(Icons.category, 'App category', 'Type of app (messaging, finance, etc.)'),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            const Text(
              'Nocap does NOT have access to:',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            _buildFeatureRow(Icons.lock, 'Full message history', 'Only current notification'),
            _buildFeatureRow(Icons.lock, 'Hidden/redacted content', 'Content hidden by app or user'),
            _buildFeatureRow(Icons.lock, 'Private chat databases', 'Not a full SMS/WhatsApp scanner'),
            _buildFeatureRow(Icons.lock, 'Deleted notifications', 'Only currently visible ones'),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String title, String description) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
                Text(description, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceAppSelection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Apps to Monitor',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                if (_currentStatus != NotificationAccessStatus.enabled)
                  Chip(
                    label: const Text('Enable notification access first'),
                    backgroundColor: Colors.orange.withOpacity(0.1),
                    labelStyle: const TextStyle(fontSize: 11, color: Colors.orange),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Select which apps Nocap may inspect. Only notification content from '
              'these apps will be analyzed. You can change this anytime.',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            if (_availableApps.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Column(
                    children: [
                      Icon(Icons.search_off, size: 48, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No messaging apps found'),
                      Text('Enable notification access to refresh', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _availableApps.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final app = _availableApps[index];
                  final isEnabled = _currentStatus == NotificationAccessStatus.enabled;
                  return SwitchListTile(
                    title: Text(app.appName),
                    subtitle: Text(app.packageName, style: const TextStyle(fontSize: 11)),
                    value: app.isEnabled,
                    onChanged: isEnabled
                        ? (value) async {
                            if (value) {
                              await _listener.enablePackage(app.packageName);
                            } else {
                              await _listener.disablePackage(app.packageName);
                            }
                          }
                        : null,
                    secondary: const Icon(Icons.message),
                  );
                },
              ),
            if (_availableApps.isNotEmpty && _currentStatus != NotificationAccessStatus.enabled)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  'Enable notification access above to activate monitoring',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrivacyCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.privacy_tip, color: Colors.green),
                SizedBox(width: 8),
                Text(
                  'Privacy & Behavior',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildPrivacyRow('Observation only', 'Nocap never deletes, hides, moves, or dismisses your original notifications or messages.'),
            _buildPrivacyRow('No automatic actions', 'No links clicked, no calls made, no replies sent, no senders blocked.'),
            _buildPrivacyRow('100% offline', 'No message content sent to any server. All analysis happens on your device.'),
            _buildPrivacyRow('No sensitive logging', 'Message text, OTPs, phone numbers, and URLs are never written to logs.'),
            _buildPrivacyRow('Shadow quarantine', 'Suspicious notifications create a Nocap-only review item. Original untouched.'),
            _buildPrivacyRow('Protected categories preserved', 'Bank, OTP, government, insurance, healthcare, and utility messages are never auto-dismissed even if suspicious.'),
          ],
        ),
      ),
    );
  }

  Widget _buildPrivacyRow(String title, String description) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(description, style: TextStyle(fontSize: 13, color: Colors.grey[700])),
        ],
      ),
    );
  }

  Widget _buildLimitationsCard() {
    return Card(
      color: Colors.amber.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.warning, color: Colors.amber),
                SizedBox(width: 8),
                Text(
                  'Important Limitations',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildLimitationRow('Notification-only', 'Cannot see messages if notifications are disabled, hidden, or truncated by the sender app.'),
            _buildLimitationRow('No guaranteed coverage', 'Doze mode, battery optimization, and OEM restrictions may delay or prevent notification delivery.'),
            _buildLimitationRow('Not a spam filter', 'This is a scam awareness tool, not an SMS filter or spam blocker.'),
            _buildLimitationRow('Classifier not validated', 'Until a trained, calibrated model passes independent validation, all assessments are "review required" only — no definitive scam/safe verdicts.'),
            _buildLimitationRow('User verification required', 'Always verify suspicious messages independently with your bank or official source.'),
          ],
        ),
      ),
    );
  }

  Widget _buildLimitationRow(String title, String description) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(description, style: TextStyle(fontSize: 13, color: Colors.grey[700])),
        ],
      ),
    );
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('How Notification Protection Works'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('1. You enable "Notification Access" for Nocap in Android Settings.', style: TextStyle(fontWeight: FontWeight.w500)),
              SizedBox(height: 8),
              Text('2. You select which apps Nocap may monitor (e.g., Messages, WhatsApp, banking apps).'),
              SizedBox(height: 8),
              Text('3. When a notification arrives from a selected app, Nocap receives the notification text.'),
              SizedBox(height: 8),
              Text('4. Nocap runs local checks (URL patterns, urgency language, OTP requests, etc.).'),
              SizedBox(height: 8),
              Text('5. If risk signals are found, Nocap creates a local review item with an explanation.'),
              SizedBox(height: 8),
              Text('6. The original notification and message stay exactly where they are.'),
              SizedBox(height: 16),
              Text('This is opt-in, observation-only, and 100% offline.', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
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