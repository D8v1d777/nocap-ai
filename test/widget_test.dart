library widget_test;

import 'package:flutter_test/flutter_test.dart';
import 'package:nocap_ai/main.dart';
import 'package:nocap_ai/tokenizer.dart';
import 'package:nocap_ai/explanations.dart';
import 'package:nocap_ai/calibration.dart';
import 'package:nocap_ai/input_pipeline.dart';
import 'package:nocap_ai/classifier_service.dart';
import 'package:nocap_ai/privacy.dart';

void main() {
  group('NocapApp', () {
    testWidgets('app builds and shows home page', (WidgetTester tester) async {
      await tester.pumpWidget(const NocapApp());
      await tester.pumpAndSettle();

      // App bar title should always be present
      expect(find.text('Nocap AI'), findsOneWidget);

      // The input UI (with "Ready — Offline Mode" and "Paste or type a message")
      // only appears after successful classifier initialization, which requires
      // model assets not present in test environment. Just verify app builds.
    });
  });

  group('BPETokenizer', () {
    test('tokenize adds special tokens', () {
      final vocab = <String, int>{
        '[PAD]': 0,
        '[UNK]': 100,
        '[CLS]': 101,
        '[SEP]': 102,
        'Ġ': 103,
        'Ġhello': 104,
        'Ġworld': 105,
      };
      final merges = <List<String>>[
        ['Ġ', 'hello'],
        ['Ġ', 'world'],
      ];

      final tokenizer = BPETokenizer.fromMaps(
        vocab: vocab,
        merges: merges,
        maxLength: 64,
      );

      final result = tokenizer.tokenize('hello world');
      expect(result.inputIds.first, equals(101)); // [CLS]
      expect(result.inputIds[result.sequenceLength - 1], equals(102)); // [SEP]
    });

    test('truncation works at max length', () {
      final vocab = <String, int>{
        '[PAD]': 0,
        '[UNK]': 100,
        '[CLS]': 101,
        '[SEP]': 102,
        'Ġ': 103,
        'Ġtest': 104,
      };
      final merges = <List<String>>[
        ['Ġ', 'test'],
      ];

      final tokenizer = BPETokenizer.fromMaps(
        vocab: vocab,
        merges: merges,
        maxLength: 16,
      );

      final longText = 'test ' * 50;
      final result = tokenizer.tokenize(longText);
      expect(result.inputIds.length, equals(16));
    });
  });

  group('SignalDetector', () {
    test('detects UPI patterns', () {
      final signals = SignalDetector.detectSignals('Please approve UPI payment to user@upi');
      expect(signals, contains('upi_request'));
    });

    test('detects OTP requests', () {
      final signals = SignalDetector.detectSignals('Share your OTP for verification');
      expect(signals, contains('otp_request'));
    });

    test('detects KYC threats', () {
      final signals = SignalDetector.detectSignals('Your KYC will expire, account will be blocked');
      expect(signals, contains('kyc_threat'));
    });

    test('detects suspicious URLs', () {
      final signals = SignalDetector.detectSignals('Click here: bit.ly/scam');
      expect(signals, contains('suspicious_url'));
    });

    test('detects impersonation', () {
      final signals = SignalDetector.detectSignals('This is RBI calling about your bank account');
      expect(signals, contains('impersonation'));
    });

    test('detects job offers', () {
      final signals = SignalDetector.detectSignals('Work from home, earn 50000 per month, no experience');
      expect(signals, contains('job_offer'));
    });

    test('detects loan offers', () {
      final signals = SignalDetector.detectSignals('Instant personal loan approved, no credit check');
      expect(signals, contains('loan_offer'));
    });

    test('detects lottery scams', () {
      final signals = SignalDetector.detectSignals('Congratulations! You won a lottery prize');
      expect(signals, contains('lottery_prize'));
    });

    test('detects courier fraud', () {
      final signals = SignalDetector.detectSignals('Your parcel is held at customs, pay duty to receive');
      expect(signals, contains('courier_delivery'));
    });

    test('detects digital arrest', () {
      final signals = SignalDetector.detectSignals('Digital arrest warrant issued, legal action pending');
      expect(signals, contains('digital_arrest'));
    });

    test('detects investment scams', () {
      final signals = SignalDetector.detectSignals('Guaranteed 100% return on crypto investment');
      expect(signals, contains('investment_crypto'));
    });

    test('detects refund scams', () {
      final signals = SignalDetector.detectSignals('Claim your tax refund now, provide bank details');
      expect(signals, contains('refund_offer'));
    });

    test('safe message has no signals', () {
      final signals = SignalDetector.detectSignals('Hey, how are you? Meeting at 5pm.');
      expect(signals, isEmpty);
    });
  });

  group('ExplanationGenerator', () {
    test('generates English explanations for scam', () {
      final explanations = ExplanationGenerator.generate(
        verdict: 'scam',
        probabilities: {'scam': 0.9, 'spam': 0.05, 'safe': 0.05},
        language: 'en',
        signals: ['upi_request', 'otp_request'],
      );

      expect(explanations, isNotEmpty);
      expect(explanations.any((e) => e.contains('UPI')), isTrue);
      expect(explanations.any((e) => e.contains('OTP')), isTrue);
      expect(explanations.any((e) => e.contains('90%')), isTrue);
    });

    test('generates Hindi explanations', () {
      final explanations = ExplanationGenerator.generate(
        verdict: 'scam',
        probabilities: {'scam': 0.9, 'spam': 0.05, 'safe': 0.05},
        language: 'hi',
        signals: ['upi_request'],
      );

      expect(explanations, isNotEmpty);
      expect(explanations.any((e) => e.contains('UPI') || e.contains('यूपीआई')), isTrue);
    });

    test('generates Telugu explanations', () {
      final explanations = ExplanationGenerator.generate(
        verdict: 'safe',
        probabilities: {'safe': 0.8, 'spam': 0.1, 'scam': 0.1},
        language: 'te',
        signals: [],
      );

      expect(explanations, isNotEmpty);
    });

    test('generates Bengali explanations', () {
      final explanations = ExplanationGenerator.generate(
        verdict: 'suspicious',
        probabilities: {'scam': 0.4, 'spam': 0.3, 'safe': 0.3},
        language: 'bn',
        signals: ['suspicious_url'],
      );

      expect(explanations, isNotEmpty);
    });
  });

  group('CalibrationManager', () {
    test('identity calibration preserves probabilities', () {
      final calibration = CalibrationManager.identity();
      final result = ClassificationResult(
        label: 'scam',
        confidence: 0.9,
        probabilities: {'scam': 0.9, 'spam': 0.05, 'safe': 0.05},
        isUncertain: false,
      );

      final calibrated = calibration.apply(result);
      expect(calibrated.label, equals('scam'));
      expect(calibrated.confidence, closeTo(0.9, 0.01));
    });

    test('temperature scaling adjusts probabilities', () {
      final calibration = CalibrationManager.fromPhase2Results(
        temperature: 2.0, // Higher temperature = softer probabilities
      );

      final result = ClassificationResult(
        label: 'scam',
        confidence: 0.9,
        probabilities: {'scam': 0.9, 'spam': 0.05, 'safe': 0.05},
        isUncertain: false,
      );

      final calibrated = calibration.apply(result);
      // With higher temperature, confidence should decrease
      expect(calibrated.confidence, lessThan(0.9));
    });
  });

  group('InputPipeline', () {
    test('normalizes text', () async {
      final input = await InputPipeline.processPaste('  Hello   world  ');
      expect(input.text, equals('Hello world'));
    });

    test('detects English', () async {
      final input = await InputPipeline.processPaste('Hello world');
      expect(input.detectedLanguage, equals('en'));
    });

    test('detects Hindi (Devanagari)', () async {
      final input = await InputPipeline.processPaste('नमस्ते दुनिया');
      expect(input.detectedLanguage, equals('hi'));
    });

    test('detects Telugu', () async {
      final input = await InputPipeline.processPaste('నమస్కారం ప్రపంచం');
      expect(input.detectedLanguage, equals('te'));
    });

    test('detects Bengali', () async {
      final input = await InputPipeline.processPaste('নমস্কার বিশ্ব');
      expect(input.detectedLanguage, equals('bn'));
    });

    test('removes control characters', () async {
      final input = await InputPipeline.processPaste('Hello\x00\x1Fworld');
      expect(input.text, equals('Helloworld'));
    });
  });

  group('PrivacyEnforcer', () {
    test('sanitizes phone numbers', () {
      final sanitized = PrivacyEnforcer.sanitizeForLog('Call me at +91 98765 43210');
      expect(sanitized, contains('[PHONE]'));
    });

    test('sanitizes emails', () {
      final sanitized = PrivacyEnforcer.sanitizeForLog('Email: test@example.com');
      expect(sanitized, contains('[EMAIL]'));
    });

    test('sanitizes UPI IDs', () {
      final sanitized = PrivacyEnforcer.sanitizeForLog('Pay to user@upi');
      expect(sanitized, contains('[UPI]'));
    });

    test('sanitizes URLs', () {
      final sanitized = PrivacyEnforcer.sanitizeForLog('Visit https://example.com');
      expect(sanitized, contains('[URL]'));
    });

    test('sanitizes OTPs', () {
      final sanitized = PrivacyEnforcer.sanitizeForLog('Your OTP is 123456');
      expect(sanitized, contains('[CODE]'));
    });
  });
}