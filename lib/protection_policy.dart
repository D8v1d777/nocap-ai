/// Non-destructive decision policy for future background message monitoring.
///
/// This class deliberately does not mutate the source SMS/chat/notification.
/// It produces a Nocap-local assessment only. A trained, calibrated classifier
/// and a validation-derived threshold are required before a high-risk alert.
enum MessageDomain {
  general,
  bankOrPayment,
  authenticationOrOtp,
  insurance,
  government,
  utilities,
  healthcare,
  deliveryOrCommerce,
  unknown,
}

enum ProtectionAssessment {
  highRiskAlert,
  reviewRequired,
  noStrongIndicators,
  notAssessed,
}

class ProtectionDecision {
  final ProtectionAssessment assessment;
  final bool addToLocalReviewQueue;
  final List<String> reasons;
  final MessageDomain domain;

  const ProtectionDecision({
    required this.assessment,
    required this.addToLocalReviewQueue,
    required this.reasons,
    required this.domain,
  });

  /// Source messages must remain in their original application.
  bool get preserveOriginalMessage => true;

  /// Nocap is never allowed to permanently delete a source message.
  bool get mayDeleteOriginalMessage => false;

  /// Nocap must not dismiss the source application's notification either.
  bool get mayDismissOriginalNotification => false;
}

class ProtectionPolicy {
  const ProtectionPolicy();

  ProtectionDecision assess({
    required MessageDomain domain,
    required Set<String> detectedSignals,
    required bool classifierReady,
    required bool calibrationVerified,
    required double? scamProbability,
    required double highRiskThreshold,
  }) {
    if (!highRiskThreshold.isFinite ||
        highRiskThreshold <= 0.5 ||
        highRiskThreshold >= 1.0) {
      throw ArgumentError.value(
        highRiskThreshold,
        'highRiskThreshold',
        'Must be a validation-derived threshold strictly between 0.5 and 1.0.',
      );
    }

    final signals = detectedSignals.toList()..sort();
    final hasSignals = signals.isNotEmpty;
    final modelUsable = classifierReady &&
        calibrationVerified &&
        scamProbability != null &&
        scamProbability.isFinite &&
        scamProbability >= 0 &&
        scamProbability <= 1;

    if (!modelUsable) {
      return ProtectionDecision(
        assessment: hasSignals
            ? ProtectionAssessment.reviewRequired
            : ProtectionAssessment.notAssessed,
        addToLocalReviewQueue: hasSignals,
        reasons: hasSignals
            ? [
                'Rule-based risk indicators require human review.',
                'A validated, calibrated classifier is not available; no scam/safe verdict was issued.',
              ]
            : [
                'No validated classifier is available; this message was not assessed.',
              ],
        domain: domain,
      );
    }

    final probability = scamProbability!;
    if (probability >= highRiskThreshold && signals.length >= 2) {
      final reasons = <String>[
        'The validated classifier crossed its validation-derived high-risk threshold.',
        'Multiple distinct risk signals were detected: ' + signals.join(', ') + '.',
      ];
      if (_isHighImpactDomain(domain)) {
        reasons.add(
          'This may be a financial, identity, government, or essential-service message. Preserve it and verify through an independent official channel.',
        );
      }
      return ProtectionDecision(
        assessment: ProtectionAssessment.highRiskAlert,
        addToLocalReviewQueue: true,
        reasons: reasons,
        domain: domain,
      );
    }

    if (probability >= highRiskThreshold || hasSignals) {
      final reasons = <String>[
        'Risk indicators are present, but the evidence does not meet the high-risk alert rule.',
      ];
      if (_isHighImpactDomain(domain)) {
        reasons.add(
          'Preserve this message. Verify the sender and request independently before acting.',
        );
      }
      return ProtectionDecision(
        assessment: ProtectionAssessment.reviewRequired,
        addToLocalReviewQueue: true,
        reasons: reasons,
        domain: domain,
      );
    }

    return ProtectionDecision(
      assessment: ProtectionAssessment.noStrongIndicators,
      addToLocalReviewQueue: false,
      reasons: const [
        'No strong risk indicators were identified by the current checks.',
        'This is not a guarantee that the message is safe.',
      ],
      domain: domain,
    );
  }

  bool _isHighImpactDomain(MessageDomain domain) =>
      domain == MessageDomain.bankOrPayment ||
      domain == MessageDomain.authenticationOrOtp ||
      domain == MessageDomain.insurance ||
      domain == MessageDomain.government ||
      domain == MessageDomain.utilities ||
      domain == MessageDomain.healthcare;
}
