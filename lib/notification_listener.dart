/// Nocap Notification Listener - Flutter integration for Android NotificationListenerService
///
/// Provides opt-in notification monitoring with:
/// - Permission status checking and settings deep-link
/// - Source app selection UI
/// - Observation-only notification intake
/// - Integration with ProtectionPolicy for risk assessment
library notification_listener;

import 'dart:async';
import 'package:flutter/services.dart';
import 'protection_policy.dart';

/// Notification data received from Android NotificationListenerService
class NotificationEvent {
  final String packageName;
  final int notificationId;
  final int postTime;
  final String title;
  final String text;
  final String bigText;
  final String summaryText;
  final String fullText;
  final bool isAssessable;
  final bool isRedacted;
  final bool isOngoing;
  final bool isGroupSummary;
  final String category;

  const NotificationEvent({
    required this.packageName,
    required this.notificationId,
    required this.postTime,
    required this.title,
    required this.text,
    required this.bigText,
    required this.summaryText,
    required this.fullText,
    required this.isAssessable,
    required this.isRedacted,
    required this.isOngoing,
    required this.isGroupSummary,
    required this.category,
  });

  factory NotificationEvent.fromMap(Map<dynamic, dynamic> map) {
    return NotificationEvent(
      packageName: map['packageName'] as String? ?? '',
      notificationId: map['notificationId'] as int? ?? 0,
      postTime: map['postTime'] as int? ?? 0,
      title: map['title'] as String? ?? '',
      text: map['text'] as String? ?? '',
      bigText: map['bigText'] as String? ?? '',
      summaryText: map['summaryText'] as String? ?? '',
      fullText: map['fullText'] as String? ?? '',
      isAssessable: map['isAssessable'] as bool? ?? false,
      isRedacted: map['isRedacted'] as bool? ?? false,
      isOngoing: map['isOngoing'] as bool? ?? false,
      isGroupSummary: map['isGroupSummary'] as bool? ?? false,
      category: map['category'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'packageName': packageName,
    'notificationId': notificationId,
    'postTime': postTime,
    'title': title,
    'text': text,
    'bigText': bigText,
    'summaryText': summaryText,
    'fullText': fullText,
    'isAssessable': isAssessable,
    'isRedacted': isRedacted,
    'isOngoing': isOngoing,
    'isGroupSummary': isGroupSummary,
    'category': category,
  };
}

/// Available source app for monitoring
class SourceApp {
  final String packageName;
  final String appName;
  bool isEnabled;

  SourceApp({
    required this.packageName,
    required this.appName,
    this.isEnabled = false,
  });

  factory SourceApp.fromMap(Map<dynamic, dynamic> map) {
    return SourceApp(
      packageName: map['packageName'] as String? ?? '',
      appName: map['appName'] as String? ?? '',
      isEnabled: map['isEnabled'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'packageName': packageName,
    'appName': appName,
    'isEnabled': isEnabled,
  };
}

/// Notification access status
enum NotificationAccessStatus {
  unknown,
  enabled,
  disabled,
  notSupported,
}

/// Main service for managing notification listener
class NotificationListenerService {
  static const MethodChannel _methodChannel = MethodChannel('com.nocap.ai/notification_listener');
  static const EventChannel _eventChannel = EventChannel('com.nocap.ai/notification_events');
  static final NotificationListenerService _instance = NotificationListenerService._internal();

  factory NotificationListenerService() => _instance;

  NotificationListenerService._internal();

  final _notificationController = StreamController<NotificationEvent>.broadcast();
  final _statusController = StreamController<NotificationAccessStatus>.broadcast();
  final _appsController = StreamController<List<SourceApp>>.broadcast();

  Stream<NotificationEvent> get notificationStream => _notificationController.stream;
  Stream<NotificationAccessStatus> get statusStream => _statusController.stream;
  Stream<List<SourceApp>> get appsStream => _appsController.stream;

  bool _isInitialized = false;
  List<SourceApp> _availableApps = [];
  Set<String> _enabledPackages = {};
  StreamSubscription<dynamic>? _eventSubscription;

  /// Initialize the notification listener service
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Set up event channel for receiving notifications from native
      _eventSubscription = _eventChannel.receiveBroadcastStream().listen(
        (event) {
          final map = Map<dynamic, dynamic>.from(event as Map);
          final notificationEvent = NotificationEvent.fromMap(map);
          _notificationController.add(notificationEvent);
        },
        onError: (error) {
          // Handle event channel errors silently
        },
      );

      // Check initial status
      await _refreshStatus();
      await _refreshAvailableApps();

      _isInitialized = true;
    } catch (e) {
      // Platform not supported or other error
      _statusController.add(NotificationAccessStatus.notSupported);
    }
  }

  /// Check if notification listener is enabled
  Future<bool> isEnabled() async {
    try {
      return await _methodChannel.invokeMethod('isNotificationListenerEnabled') as bool? ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Refresh notification access status
  Future<void> _refreshStatus() async {
    final enabled = await isEnabled();
    _statusController.add(enabled ? NotificationAccessStatus.enabled : NotificationAccessStatus.disabled);
  }

  /// Refresh available apps for monitoring
  Future<void> _refreshAvailableApps() async {
    try {
      final result = await _methodChannel.invokeMethod('getInstalledApps') as List?;
      if (result != null) {
        _availableApps = result
            .cast<Map<dynamic, dynamic>>()
            .map((m) => SourceApp.fromMap(m))
            .toList();

        // Restore enabled state from stored packages
        for (var app in _availableApps) {
          app.isEnabled = _enabledPackages.contains(app.packageName);
        }

        _appsController.add(List.from(_availableApps));
      }
    } catch (e) {
      // Error getting apps
    }
  }

  /// Open Android notification access settings
  Future<void> openNotificationSettings() async {
    try {
      await _methodChannel.invokeMethod('openNotificationListenerSettings');
      // Wait a bit then refresh status
      await Future.delayed(const Duration(seconds: 1));
      await _refreshStatus();
    } catch (e) {
      // Error opening settings
    }
  }

  /// Enable monitoring for a package
  Future<void> enablePackage(String packageName) async {
    _enabledPackages.add(packageName);
    _updateAppEnabledState(packageName, true);
    await _syncEnabledPackages();
  }

  /// Disable monitoring for a package
  Future<void> disablePackage(String packageName) async {
    _enabledPackages.remove(packageName);
    _updateAppEnabledState(packageName, false);
    await _syncEnabledPackages();
  }

  void _updateAppEnabledState(String packageName, bool enabled) {
    for (var app in _availableApps) {
      if (app.packageName == packageName) {
        app.isEnabled = enabled;
        break;
      }
    }
    _appsController.add(List.from(_availableApps));
  }

  /// Sync enabled packages to native side
  Future<void> _syncEnabledPackages() async {
    try {
      await _methodChannel.invokeMethod('setEnabledPackages', {
        'packages': _enabledPackages.toList(),
      });
    } catch (e) {
      // Error syncing
    }
  }

  /// Get current status
  NotificationAccessStatus get currentStatus {
    // This is a placeholder - in reality we'd track the last emitted status
    return NotificationAccessStatus.unknown;
  }

  /// Get available apps
  List<SourceApp> get availableApps => List.unmodifiable(_availableApps);

  /// Get enabled packages
  Set<String> get enabledPackages => Set.unmodifiable(_enabledPackages);

  /// Check if a package is enabled
  bool isPackageEnabled(String packageName) => _enabledPackages.contains(packageName);

  /// Dispose resources
  void dispose() {
    _notificationController.close();
    _statusController.close();
    _appsController.close();
    _eventSubscription?.cancel();
    _isInitialized = false;
  }
}

/// Assessment result for a notification
class NotificationAssessment {
  final NotificationEvent event;
  final ProtectionDecision decision;
  final Set<String> detectedSignals;
  final MessageDomain domain;

  const NotificationAssessment({
    required this.event,
    required this.decision,
    required this.detectedSignals,
    required this.domain,
  });

  /// Whether this notification should generate a user-visible warning
  bool get shouldWarn => decision.assessment == ProtectionAssessment.highRiskAlert ||
                          decision.assessment == ProtectionAssessment.reviewRequired;

  /// Whether the original notification/message must be preserved
  bool get mustPreserveOriginal => decision.preserveOriginalMessage;

  Map<String, dynamic> toJson() => {
    'event': event.toJson(),
    'assessment': decision.assessment.name,
    'addToReviewQueue': decision.addToLocalReviewQueue,
    'reasons': decision.reasons,
    'domain': domain.name,
    'shouldWarn': shouldWarn,
    'mustPreserveOriginal': mustPreserveOriginal,
  };
}

/// Extension for integrating notification assessment with ProtectionPolicy
extension NotificationAssessmentExtension on NotificationListenerService {
  /// Assess a notification event using the protection policy
  NotificationAssessment assessNotification(
    NotificationEvent event, {
    required bool classifierReady,
    required bool calibrationVerified,
    required double? scamProbability,
    required double highRiskThreshold,
    required Set<String> detectedSignals,
    required MessageDomain domain,
  }) {
    final policy = ProtectionPolicy();
    final decision = policy.assess(
      domain: domain,
      detectedSignals: detectedSignals,
      classifierReady: classifierReady,
      calibrationVerified: calibrationVerified,
      scamProbability: scamProbability,
      highRiskThreshold: highRiskThreshold,
    );

    return NotificationAssessment(
      event: event,
      decision: decision,
      detectedSignals: detectedSignals,
      domain: domain,
    );
  }

  /// Determine message domain from notification content
  MessageDomain detectDomain(NotificationEvent event) {
    final text = event.fullText.toLowerCase();

    // Bank/Payment keywords
    if (RegExp(r'\b(bank|upi|imps|neft|rtgs|transfer|payment|account|balance|transaction|txn|credited|debited|vpa|mmid)\b', caseSensitive: false).hasMatch(text)) {
      return MessageDomain.bankOrPayment;
    }

    // Authentication/OTP keywords
    if (RegExp(r'\b(otp|one.?time.?password|verification.?code|auth.?code|passcode|pin|do.?not.?share|never.?share)\b', caseSensitive: false).hasMatch(text)) {
      return MessageDomain.authenticationOrOtp;
    }

    // Insurance keywords
    if (RegExp(r'\b(insurance|policy|premium|renewal|claim|lic|hdfc.?life|icici.?prudential|sbi.?life|max.?life|bajaj.?allianz)\b', caseSensitive: false).hasMatch(text)) {
      return MessageDomain.insurance;
    }

    // Government keywords
    if (RegExp(r'\b(gov\.in|nic\.in|government|ministry|department|income.?tax|cbic|gst|mca|epfo|esic|pf|provident.?fund|uan|digital.?india|mygov|umang|digilocker|parivahan|sarathi)\b', caseSensitive: false).hasMatch(text)) {
      return MessageDomain.government;
    }

    // Utilities keywords
    if (RegExp(r'\b(electricity|water|gas|bill|utility|meter|reading|connection|disconnection|reconnection)\b', caseSensitive: false).hasMatch(text)) {
      return MessageDomain.utilities;
    }

    // Healthcare keywords
    if (RegExp(r'\b(hospital|clinic|doctor|appointment|prescription|lab|test|report|diagnostic|pharmacy|medicine|ayushman|pmjay|health.?card|beneficiary)\b', caseSensitive: false).hasMatch(text)) {
      return MessageDomain.healthcare;
    }

    // Delivery/Commerce keywords
    if (RegExp(r'\b(delivery|courier|package|shipment|tracking|order|amazon|flipkart|meesho|blinkit|zepto|bigbasket|grofers|swiggy|zomato)\b', caseSensitive: false).hasMatch(text)) {
      return MessageDomain.deliveryOrCommerce;
    }

    return MessageDomain.general;
  }

  /// Detect risk signals from notification content
  Set<String> detectSignals(NotificationEvent event) {
    final signals = <String>{};
    final text = event.fullText.toLowerCase();

    // URL-based signals
    if (RegExp(r'https?://|bit\.ly|tinyurl|short\.link|t\.co|cutt\.ly|rb\.ly').hasMatch(text)) {
      signals.add('suspicious_url');
    }

    // Urgency signals
    if (RegExp(r'\b(urgent|immediately|right.?now|within.?\d+.?(min|hour)|act.?now|last.?chance|hurry)\b', caseSensitive: false).hasMatch(text)) {
      signals.add('urgency_language');
    }

    // Verification/KYC signals
    if (RegExp(r'\b(verify|update|complete|re-?kyc|e-?kyc|video.?kyc|know.?your.?customer)\b', caseSensitive: false).hasMatch(text)) {
      signals.add('verification_request');
    }

    // OTP sharing signals
    if (RegExp(r'\b(share.?otp|send.?otp|forward.?otp|tell.?otp|read.?otp)\b', caseSensitive: false).hasMatch(text)) {
      signals.add('otp_sharing_request');
    }

    // Threat/legal action signals
    if (RegExp(r'\b(pay.?fine|pay.?penalty|avoid.?arrest|avoid.?action|legal.?action|court.?case|fir.?filed|digital.?arrest)\b', caseSensitive: false).hasMatch(text)) {
      signals.add('threat_language');
    }

    // Lottery/prize signals
    if (RegExp(r'\b(lottery|won|winner|prize|claim.?now|congratulations|selected|reward)\b', caseSensitive: false).hasMatch(text)) {
      signals.add('prize_scam');
    }

    // Account freeze/block signals
    if (RegExp(r'\b(freeze|block|suspend|deactivate|close.?account|account.?closed|deactivate.?sim|sim.?block)\b', caseSensitive: false).hasMatch(text)) {
      signals.add('account_threat');
    }

    // Remote access signals
    if (RegExp(r'\b(remote.?access|anydesk|teamviewer|quick.?support|screen.?share|install.?app|download.?app|apk)\b', caseSensitive: false).hasMatch(text)) {
      signals.add('remote_access_request');
    }

    // OTP pattern (4-6 digits)
    if (RegExp(r'\b\d{4,6}\b').hasMatch(text)) {
      signals.add('otp_pattern');
    }

    return signals;
  }
}