import 'package:flutter_test/flutter_test.dart';
import 'package:nocap_ai/protection_policy.dart';

void main() {
  const policy = ProtectionPolicy();

  group('Non-destructive protection policy', () {
    test('does not issue verdicts when the classifier is unavailable', () {
      final decision = policy.assess(
        domain: MessageDomain.bankOrPayment,
        detectedSignals: {'credential_request'},
        classifierReady: false,
        calibrationVerified: false,
        scamProbability: null,
        highRiskThreshold: 0.98,
      );

      expect(decision.assessment, ProtectionAssessment.reviewRequired);
      expect(decision.addToLocalReviewQueue, isTrue);
      expect(decision.preserveOriginalMessage, isTrue);
      expect(decision.mayDeleteOriginalMessage, isFalse);
      expect(decision.mayDismissOriginalNotification, isFalse);
    });

    test('high-risk bank warning preserves the original message', () {
      final decision = policy.assess(
        domain: MessageDomain.bankOrPayment,
        detectedSignals: {'credential_request', 'impersonation'},
        classifierReady: true,
        calibrationVerified: true,
        scamProbability: 0.995,
        highRiskThreshold: 0.98,
      );

      expect(decision.assessment, ProtectionAssessment.highRiskAlert);
      expect(decision.addToLocalReviewQueue, isTrue);
      expect(decision.preserveOriginalMessage, isTrue);
      expect(decision.mayDeleteOriginalMessage, isFalse);
      expect(decision.mayDismissOriginalNotification, isFalse);
      expect(
        decision.reasons.any((reason) => reason.contains('Preserve') || reason.contains('Preserve it')),
        isTrue,
      );
    });

    test('one signal is insufficient for an automatic high-risk alert', () {
      final decision = policy.assess(
        domain: MessageDomain.insurance,
        detectedSignals: {'suspicious_url'},
        classifierReady: true,
        calibrationVerified: true,
        scamProbability: 0.999,
        highRiskThreshold: 0.98,
      );

      expect(decision.assessment, ProtectionAssessment.reviewRequired);
      expect(decision.addToLocalReviewQueue, isTrue);
      expect(decision.mayDeleteOriginalMessage, isFalse);
    });

    test('no model means not assessed, not safe', () {
      final decision = policy.assess(
        domain: MessageDomain.general,
        detectedSignals: const {},
        classifierReady: false,
        calibrationVerified: false,
        scamProbability: null,
        highRiskThreshold: 0.98,
      );

      expect(decision.assessment, ProtectionAssessment.notAssessed);
      expect(decision.addToLocalReviewQueue, isFalse);
      expect(
        decision.reasons.join(' ').toLowerCase(),
        contains('not assessed'),
      );
    });

    test('no strong indicators is not described as a safety guarantee', () {
      final decision = policy.assess(
        domain: MessageDomain.general,
        detectedSignals: const {},
        classifierReady: true,
        calibrationVerified: true,
        scamProbability: 0.01,
        highRiskThreshold: 0.98,
      );

      expect(decision.assessment, ProtectionAssessment.noStrongIndicators);
      expect(decision.reasons.join(' '), contains('not a guarantee'));
      expect(decision.preserveOriginalMessage, isTrue);
      expect(decision.mayDeleteOriginalMessage, isFalse);
    });

    test('rejects a non-finite or unvalidated threshold', () {
      expect(
        () => policy.assess(
          domain: MessageDomain.general,
          detectedSignals: const {},
          classifierReady: true,
          calibrationVerified: true,
          scamProbability: 0.99,
          highRiskThreshold: 0.5,
        ),
        throwsArgumentError,
      );
      expect(
        () => policy.assess(
          domain: MessageDomain.general,
          detectedSignals: const {},
          classifierReady: true,
          calibrationVerified: true,
          scamProbability: 0.99,
          highRiskThreshold: double.nan,
        ),
        throwsArgumentError,
      );
    });
  });
}
