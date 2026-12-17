/// ONNX Runtime Service for Flutter Android
/// Uses platform channels to communicate with native ONNX Runtime Mobile

import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import '../models/scam_result.dart';
import '../utils/constants.dart';
import 'rules_engine.dart';

class OnnxService {
  static const MethodChannel _channel = MethodChannel('indian_scam_detector/onnx');
  static const EventChannel _progressChannel = EventChannel('indian_scam_detector/onnx_progress');

  bool _isInitialized = false;
  bool _isModelLoaded = false;
  String? _modelPath;
  int _modelSizeBytes = 0;

  // Performance metrics
  double _lastLoadTimeMs = 0;
  double _lastInferenceTimeMs = 0;
  int _peakMemoryBytes = 0;
  StreamSubscription<dynamic>? _progressSubscription;

  /// Initialize the ONNX Runtime service
  Future<OnnxInitResult> initialize({String? modelAssetPath}) async {
    try {
      _modelPath = modelAssetPath ?? 'models/$modelFileName';

      final result = await _channel.invokeMethod('initialize', {
        'modelPath': _modelPath,
        'maxSequenceLength': AppConstants.maxSequenceLength,
      });

      _isInitialized = result['success'] as bool;
      _isModelLoaded = result['modelLoaded'] as bool? ?? false;
      _modelSizeBytes = result['modelSizeBytes'] as int? ?? 0;
      _lastLoadTimeMs = (result['loadTimeMs'] as num?)?.toDouble() ?? 0;

      if (_isInitialized) {
        // Set up progress listener for loading
        await _progressSubscription?.cancel();
        _progressSubscription = _progressChannel.receiveBroadcastStream().listen((event) {
          // Handle progress updates if needed
        });
      }

      return OnnxInitResult(
        success: _isInitialized,
        modelLoaded: _isModelLoaded,
        modelSizeBytes: _modelSizeBytes,
        loadTimeMs: _lastLoadTimeMs,
        error: result['error'] as String?,
      );
    } on PlatformException catch (e) {
      return OnnxInitResult(
        success: false,
        modelLoaded: false,
        modelSizeBytes: 0,
        loadTimeMs: 0,
        error: 'Platform error: ${e.message}',
      );
    } catch (e) {
      return OnnxInitResult(
        success: false,
        modelLoaded: false,
        modelSizeBytes: 0,
        loadTimeMs: 0,
        error: e.toString(),
      );
    }
  }

  /// Run inference on tokenized input
  Future<OnnxInferenceResult> runInference({
    required List<int> inputIds,
    required List<int> attentionMask,
  }) async {
    if (!_isInitialized) {
      return OnnxInferenceResult(
        success: false,
        error: 'ONNX service not initialized',
      );
    }

    try {
      final stopwatch = Stopwatch()..start();

      final result = await _channel.invokeMethod('runInference', {
        'inputIds': inputIds,
        'attentionMask': attentionMask,
      });

      _lastInferenceTimeMs = stopwatch.elapsedMilliseconds.toDouble();
      _peakMemoryBytes = (result['peakMemoryBytes'] as num?)?.toInt() ?? 0;

      final logits = (result['logits'] as List?)?.cast<double>() ?? [];

      return OnnxInferenceResult(
        success: result['success'] as bool? ?? false,
        logits: logits,
        inferenceTimeMs: _lastInferenceTimeMs,
        peakMemoryBytes: _peakMemoryBytes,
        error: result['error'] as String?,
      );
    } on PlatformException catch (e) {
      return OnnxInferenceResult(
        success: false,
        inferenceTimeMs: stopwatch.elapsedMilliseconds.toDouble(),
        error: 'Platform error: ${e.message}',
      );
    } catch (e) {
      return OnnxInferenceResult(
        success: false,
        inferenceTimeMs: stopwatch.elapsedMilliseconds.toDouble(),
        error: e.toString(),
      );
    }
  }

  /// Tokenize text using native tokenizer (if available) or fallback
  Future<TokenizeResult> tokenize(String text) async {
    if (!_isInitialized) {
      return TokenizeResult(
        success: false,
        error: 'ONNX service not initialized',
      );
    }

    try {
      final result = await _channel.invokeMethod('tokenize', {
        'text': text,
        'maxLength': AppConstants.maxSequenceLength,
      });

      return TokenizeResult(
        success: result['success'] as bool? ?? false,
        inputIds: (result['inputIds'] as List?)?.cast<int>() ?? [],
        attentionMask: (result['attentionMask'] as List?)?.cast<int>() ?? [],
        error: result['error'] as String?,
      );
    } on PlatformException catch (e) {
      return TokenizeResult(
        success: false,
        error: 'Platform error: ${e.message}',
      );
    } catch (e) {
      return TokenizeResult(
        success: false,
        error: e.toString(),
      );
    }
  }

  /// Classify text end-to-end (tokenize + inference)
  Future<ScamResult> classifyText(
    String text,
    String language, {
    RulesCheckResult? precomputedRules,
  }) async {
    final totalStopwatch = Stopwatch()..start();

    // Reuse the orchestrator's result when available. This avoids scanning all
    // regexes twice for every message.
    final rulesEngine = RulesEngine();
    final rulesResult = precomputedRules ?? rulesEngine.check(text);

    // If rules engine gives high-confidence result, return early
    if (rulesResult.verdict == 'scam' && rulesResult.confidence > 0.9) {
      totalStopwatch.stop();
      return ScamResult.scam(
        explanation: rulesEngine.getExplanation(rulesResult, language),
        language: language,
        processingTime: totalStopwatch.elapsed,
        matchedRules: rulesResult.matchedRules,
      );
    }

    // Otherwise, run ML inference
    try {
      // Tokenize
      final tokenizeResult = await tokenize(text);
      if (!tokenizeResult.success) {
        // Fallback to rules-only result
        totalStopwatch.stop();
        return _createResultFromRules(rulesResult, language, totalStopwatch.elapsed);
      }

      // Run inference
      final inferenceResult = await runInference(
        inputIds: tokenizeResult.inputIds,
        attentionMask: tokenizeResult.attentionMask,
      );

      totalStopwatch.stop();

      if (!inferenceResult.success) {
        // Fallback to rules-only result
        return _createResultFromRules(rulesResult, language, totalStopwatch.elapsed);
      }

      // Process logits to get probabilities
      final probs = _softmax(inferenceResult.logits);
      final classes = ['Safe', 'Suspicious', 'Scam'];

      // Get top prediction
      int maxIndex = 0;
      double maxProb = probs[0];
      for (int i = 1; i < probs.length; i++) {
        if (probs[i] > maxProb) {
          maxProb = probs[i];
          maxIndex = i;
        }
      }

      final verdict = _mapIndexToVerdict(maxIndex);
      final confidence = maxProb;

      // Combine with rules engine result
      final combinedRules = [...rulesResult.matchedRules];
      if (rulesResult.isMatch) {
        combinedRules.add('rules_${rulesResult.verdict}');
      }

      String explanation;
      if (verdict == VerdictType.scam) {
        explanation = _getScamExplanation(language, combinedRules);
      } else if (verdict == VerdictType.suspicious) {
        explanation = _getSuspiciousExplanation(language, combinedRules);
      } else {
        explanation = _getSafeExplanation(language);
      }

      return ScamResult(
        verdict: verdict,
        confidence: confidence,
        explanation: explanation,
        language: language,
        matchedRules: combinedRules,
        processingTime: totalStopwatch.elapsed,
      );
    } catch (e) {
      totalStopwatch.stop();
      // Ultimate fallback to rules
      return _createResultFromRules(rulesResult, language, totalStopwatch.elapsed);
    }
  }

  ScamResult _createResultFromRules(RulesCheckResult rulesResult, String language, Duration processingTime) {
    final rulesEngine = RulesEngine();
    final explanation = rulesEngine.getExplanation(rulesResult, language);

    switch (rulesResult.verdict) {
      case 'scam':
        return ScamResult.scam(
          explanation: explanation,
          language: language,
          processingTime: processingTime,
          matchedRules: rulesResult.matchedRules,
        );
      case 'suspicious':
        return ScamResult.suspicious(
          explanation: explanation,
          language: language,
          processingTime: processingTime,
          matchedRules: rulesResult.matchedRules,
        );
      default:
        return ScamResult.safe(
          explanation: explanation,
          language: language,
          processingTime: processingTime,
          matchedRules: rulesResult.matchedRules,
        );
    }
  }

  /// Softmax function
  List<double> _softmax(List<double> logits) {
    if (logits.isEmpty) return [0.33, 0.34, 0.33];
    final maxLogit = logits.reduce((a, b) => a > b ? a : b);
    final expLogits = logits.map((l) => exp(l - maxLogit)).toList();
    final sumExp = expLogits.reduce((a, b) => a + b);
    return expLogits.map((e) => e / sumExp).toList();
  }

  VerdictType _mapIndexToVerdict(int index) {
    switch (index) {
      case 0:
        return VerdictType.safe;
      case 1:
        return VerdictType.suspicious;
      case 2:
        return VerdictType.scam;
      default:
        return VerdictType.safe;
    }
  }

  String _getScamExplanation(String language, List<String> rules) {
    final baseExplanations = {
      'en': 'This message matches known scam patterns. Do not click links, share OTPs, or transfer money.',
      'hi': 'यह संदेश ज्ञात घोटाला पैटर्न से मेल खाता है। लिंक पर क्लिक न करें, OTP साझा न करें, या पैसे ट्रांसफर न करें।',
      'te': 'ఈ సందేశం తెలిసిన మోసం ప్యాటర్న్‌తో మేల్ అవుతుంది। లింక్‌లను క్లిక్ చేయకూడదు, OTP 들을 شیر్ చేయకూడదు, డబ్బులు ట్రాన్స్ఫర్ చేయకూడదు।',
    };
    return baseExplanations[language] ?? baseExplanations['en']!;
  }

  String _getSuspiciousExplanation(String language, List<String> rules) {
    final baseExplanations = {
      'en': 'This message has suspicious characteristics. Verify independently before taking action.',
      'hi': 'इस संदेश में संदिग्ध विशेषताएं हैं। कार्रवाई करने से पहले स्वतंत्र रूप से सत्यापित करें।',
      'te': 'ఈ సందేశం సందేహాస్పద లక్షణాలను కలిగి ఉంది। చర్య తీసునందు ముందు స్వతంత్రంగా ధృవీకరించండి।',
    };
    return baseExplanations[language] ?? baseExplanations['en']!;
  }

  String _getSafeExplanation(String language) {
    final baseExplanations = {
      'en': 'This message appears safe. No suspicious patterns detected.',
      'hi': 'यह संदेश सुरक्षित लगता है। कोई संदिग्ध पैटर्न नहीं मिला।',
      'te': 'ఈ సందేశం సురక్షితంగా కనిపిస్తుంది। ఏ సందేహాస్పద ప్యాటర్న్‌లు కనుగొనబడలేదు।',
    };
    return baseExplanations[language] ?? baseExplanations['en']!;
  }

  /// Get performance metrics
  OnnxMetrics getMetrics() {
    return OnnxMetrics(
      isInitialized: _isInitialized,
      isModelLoaded: _isModelLoaded,
      modelSizeBytes: _modelSizeBytes,
      modelSizeMB: _modelSizeBytes / (1024 * 1024),
      lastLoadTimeMs: _lastLoadTimeMs,
      lastInferenceTimeMs: _lastInferenceTimeMs,
      peakMemoryBytes: _peakMemoryBytes,
      peakMemoryMB: _peakMemoryBytes / (1024 * 1024),
    );
  }

  /// Release resources
  Future<void> dispose() async {
    try {
      await _progressSubscription?.cancel();
      _progressSubscription = null;
      await _channel.invokeMethod('dispose');
      _isInitialized = false;
      _isModelLoaded = false;
    } catch (e) {
      // Ignore disposal errors
    }
  }
}

/// Result of ONNX initialization
class OnnxInitResult {
  final bool success;
  final bool modelLoaded;
  final int modelSizeBytes;
  final double loadTimeMs;
  final String? error;

  const OnnxInitResult({
    required this.success,
    required this.modelLoaded,
    required this.modelSizeBytes,
    required this.loadTimeMs,
    this.error,
  });

  @override
  String toString() {
    return 'OnnxInitResult(success: $success, modelLoaded: $modelLoaded, size: ${modelSizeBytes / (1024*1024)}MB, loadTime: ${loadTimeMs.toStringAsFixed(1)}ms)';
  }
}

/// Result of tokenization
class TokenizeResult {
  final bool success;
  final List<int> inputIds;
  final List<int> attentionMask;
  final String? error;

  const TokenizeResult({
    required this.success,
    required this.inputIds,
    required this.attentionMask,
    this.error,
  });
}

/// Result of inference
class OnnxInferenceResult {
  final bool success;
  final List<double> logits;
  final double inferenceTimeMs;
  final int peakMemoryBytes;
  final String? error;

  const OnnxInferenceResult({
    required this.success,
    required this.logits,
    required this.inferenceTimeMs,
    required this.peakMemoryBytes,
    this.error,
  });
}

/// Performance metrics
class OnnxMetrics {
  final bool isInitialized;
  final bool isModelLoaded;
  final int modelSizeBytes;
  final double modelSizeMB;
  final double lastLoadTimeMs;
  final double lastInferenceTimeMs;
  final int peakMemoryBytes;
  final double peakMemoryMB;

  const OnnxMetrics({
    required this.isInitialized,
    required this.isModelLoaded,
    required this.modelSizeBytes,
    required this.modelSizeMB,
    required this.lastLoadTimeMs,
    required this.lastInferenceTimeMs,
    required this.peakMemoryBytes,
    required this.peakMemoryMB,
  });

  @override
  String toString() {
    return 'OnnxMetrics(loaded: $isModelLoaded, size: ${modelSizeMB.toStringAsFixed(1)}MB, loadTime: ${lastLoadTimeMs.toStringAsFixed(1)}ms, inferTime: ${lastInferenceTimeMs.toStringAsFixed(1)}ms, peakRAM: ${peakMemoryMB.toStringAsFixed(1)}MB)';
  }
}
