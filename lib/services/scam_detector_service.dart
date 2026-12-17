/// Main Scam Detector Service - Orchestrates all detection components
/// Combines Rules Engine, ONNX ML Classifier, and OCR for complete pipeline

import 'dart:async';
import 'package:flutter/services.dart';
import '../models/scam_result.dart';
import '../utils/constants.dart';
import 'rules_engine.dart';
import 'onnx_service.dart';
import 'ocr_service.dart';

class ScamDetectorService {
  final RulesEngine _rulesEngine = RulesEngine();
  final OnnxService _onnxService = OnnxService();
  final OcrService _ocrService = OcrService();

  bool _isInitialized = false;
  String _currentLanguage = 'en';

  // Performance tracking
  final List<Duration> _processingTimes = [];
  int _totalDetections = 0;
  int _scamDetections = 0;
  int _suspiciousDetections = 0;
  int _safeDetections = 0;

  /// Initialize all services
  Future<DetectorInitResult> initialize({
    String? modelPath,
    String? tessDataPath,
    List<String> ocrLanguages = const ['eng', 'hin', 'tel'],
  }) async {
    final results = <String, dynamic>{};

    // Initialize Rules Engine (always succeeds, synchronous)
    _rulesEngine.initialize();
    results['rulesEngine'] = true;

    // ONNX and OCR are independent native services. Start both immediately so
    // cold startup is bounded by the slower component instead of their sum.
    final onnxFuture = _onnxService.initialize(modelAssetPath: modelPath);
    final ocrFuture = _ocrService.initialize(
      tessDataPath: tessDataPath,
      languages: ocrLanguages,
    );

    final onnxResult = await onnxFuture;
    results['onnx'] = onnxResult.success;
    final ocrResult = await ocrFuture;
    results['ocr'] = ocrResult.success;

    _isInitialized = onnxResult.success && ocrResult.success;

    return DetectorInitResult(
      success: _isInitialized,
      components: results,
      onnxResult: onnxResult,
      ocrResult: ocrResult,
    );
  }

  /// Detect scam from text input
  Future<ScamResult> detectFromText({
    required String text,
    String? language,
  }) async {
    final stopwatch = Stopwatch()..start();

    // Determine language
    final detectedLang = language ?? _detectLanguage(text);
    _currentLanguage = detectedLang;

    // Run full detection pipeline
    final result = await _runDetectionPipeline(text, detectedLang);

    stopwatch.stop();

    // Update stats
    _processingTimes.add(stopwatch.elapsed);
    _totalDetections++;
    switch (result.verdict) {
      case VerdictType.scam:
        _scamDetections++;
        break;
      case VerdictType.suspicious:
        _suspiciousDetections++;
        break      case VerdictType.safe:
        _safeDetections++;
        break;
    }

    // Return result with actual processing time
    return ScamResult(
      verdict: result.verdict,
      confidence: result.confidence,
      explanation: result.explanation,
      language: result.language,
      matchedRules: result.matchedRules,
      processingTime: stopwatch.elapsed,
      originalText: text,
    );
  }

  /// Detect scam from image (OCR + classification)
  Future<ScamResult> detectFromImage({
    required Uint8List imageBytes,
    String? language,
  }) async {
    final stopwatch = Stopwatch()..start();

    // Step 1: OCR
    final ocrResult = await _ocrService.recognizeAutoLanguage(
      imageBytes: imageBytes,
    );

    if (!ocrResult.success || ocrResult.text.trim().isEmpty) {
      stopwatch.stop();
      return ScamResult.error(
        'Failed to extract text from image: ${ocrResult.error}',
        language ?? 'en',
      );
    }

    // Step 2: Classify extracted text
    final detectedLang = language ?? _detectLanguage(ocrResult.text);
    _currentLanguage = detectedLang;

    final classificationResult = await _runDetectionPipeline(ocrResult.text, detectedLang);

    stopwatch.stop();

    // Update stats
    _processingTimes.add(stopwatch.elapsed);
    _totalDetections++;
    switch (classificationResult.verdict) {
      case VerdictType.scam:
        _scamDetections++;
        break;
      case VerdictType.suspicious:
        _suspiciousDetections++;
        break;
      case VerdictType.safe:
        _safeDetections++;
        break;
    }

    // Combine OCR + classification info
    return ScamResult(
      verdict: classificationResult.verdict,
      confidence: classificationResult.confidence,
      explanation: '${classificationResult.explanation}\n\nExtracted text: "${ocrResult.text}"',
      language: classificationResult.language,
      matchedRules: [...classificationResult.matchedRules, 'ocr_extracted'],
      processingTime: stopwatch.elapsed,
      fromOCR: true,
      originalText: ocrResult.text,
    );
  }

  /// Run the core detection pipeline (rules + ML)
  Future<ScamResult> _runDetectionPipeline(String text, String language) async {
    // Step 1: Rules Engine (fast path)
    final rulesResult = _rulesEngine.check(text);

    // High-confidence rules result - return early
    if (rulesResult.verdict == 'scam' && rulesResult.confidence >= 0.9) {
      return ScamResult.scam(
        explanation: _rulesEngine.getExplanation(rulesResult, language),
        language: language,
        processingTime: Duration.zero, // Will be set by caller
        matchedRules: rulesResult.matchedRules,
      );
    }

    // Step 2: ML Classification (if ONNX available)
    try {
      final mlResult = await _onnxService.classifyText(
        text,
        language,
        precomputedRules: rulesResult,
      );

      // If ML and rules agree on scam, high confidence
      if (mlResult.verdict == VerdictType.scam && rulesResult.verdict == 'scam') {
        return ScamResult.scam(
          explanation: mlResult.explanation,
          language: language,
          processingTime: Duration.zero,
          matchedRules: [...mlResult.matchedRules, ...rulesResult.matchedRules],
        );
      }

      // If ML says safe but rules say suspicious, go with suspicious (conservative)
      if (mlResult.verdict == VerdictType.safe && rulesResult.verdict == 'suspicious') {
        return ScamResult.suspicious(
          explanation: _rulesEngine.getExplanation(rulesResult, language),
          language: language,
          processingTime: Duration.zero,
          matchedRules: rulesResult.matchedRules,
        );
      }

      // Otherwise return ML result
      return mlResult;
    } catch (e) {
      // ML failed, fall back to rules
      return _createResultFromRules(rulesResult, language);
    }
  }

  ScamResult _createResultFromRules(RulesCheckResult rulesResult, String language) {
    final explanation = _rulesEngine.getExplanation(rulesResult, language);

    switch (rulesResult.verdict) {
      case 'scam':
        return ScamResult.scam(
          explanation: explanation,
          language: language,
          processingTime: Duration.zero,
          matchedRules: rulesResult.matchedRules,
        );
      case 'suspicious':
        return ScamResult.suspicious(
          explanation: explanation,
          language: language,
          processingTime: Duration.zero,
          matchedRules: rulesResult.matchedRules,
        );
      default:
        return ScamResult.safe(
          explanation: explanation,
          language: language,
          processingTime: Duration.zero,
          matchedRules: rulesResult.matchedRules,
        );
    }
  }

  /// Simple language detection from text
  String _detectLanguage(String text) {
    // Check for Devanagari (Hindi)
    if (RegExp(r'[ऀ-ॿ]').hasMatch(text)) {
      return 'hi';
    }
    // Check for Telugu
    if (RegExp(r'[ఀ-౿]').hasMatch(text)) {
      return 'te';
    }
    // Default to English
    return 'en';
  }

  /// Get supported language from code
  SupportedLanguage getLanguage(String code) {
    switch (code) {
      case 'hi':
        return SupportedLanguage.hindi;
      case 'te':
        return SupportedLanguage.telugu;
      default:
        return SupportedLanguage.english;
    }
  }

  /// Get performance statistics
  DetectorStats getStats() {
    final avgProcessingTime = _processingTimes.isNotEmpty
        ? _processingTimes.fold<Duration>(Duration.zero, (a, b) => a + b) ~/ _processingTimes.length
        : Duration.zero;

    return DetectorStats(
      totalDetections: _totalDetections,
      scamDetections: _scamDetections,
      suspiciousDetections: _suspiciousDetections,
      safeDetections: _safeDetections,
      averageProcessingTime: avgProcessingTime,
      onnxMetrics: _onnxService.getMetrics(),
      isInitialized: _isInitialized,
    );
  }

  /// Reset statistics
  void resetStats() {
    _processingTimes.clear();
    _totalDetections = 0;
    _scamDetections = 0;
    _suspiciousDetections = 0;
    _safeDetections = 0;
  }

  /// Check if services are initialized
  bool get isInitialized => _isInitialized;
  bool get isOnnxLoaded => _onnxService.getMetrics().isModelLoaded;
  bool get isOcrLoaded => _ocrService.isInitialized;

  /// Dispose all services
  Future<void> dispose() async {
    await _onnxService.dispose();
    await _ocrService.dispose();
    _isInitialized = false;
  }
}

/// Result of detector initialization
class DetectorInitResult {
  final bool success;
  final Map<String, dynamic> components;
  final OnnxInitResult onnxResult;
  final OcrInitResult ocrResult;

  const DetectorInitResult({
    required this.success,
    required this.components,
    required this.onnxResult,
    required this.ocrResult,
  });

  @override
  String toString() {
    return 'DetectorInitResult(success: $success, components: $components)';
  }
}

/// Detector performance statistics
class DetectorStats {
  final int totalDetections;
  final int scamDetections;
  final int suspiciousDetections;
  final int safeDetections;
  final Duration averageProcessingTime;
  final OnnxMetrics onnxMetrics;
  final bool isInitialized;

  const DetectorStats({
    required this.totalDetections,
    required this.scamDetections,
    required this.suspiciousDetections,
    required this.safeDetections,
    required this.averageProcessingTime,
    required this.onnxMetrics,
    required this.isInitialized,
  });

  double get scamRate => totalDetections > 0 ? scamDetections / totalDetections : 0.0;
  double get suspiciousRate => totalDetections > 0 ? suspiciousDetections / totalDetections : 0.0;
  double get safeRate => totalDetections > 0 ? safeDetections / totalDetections : 0.0;

  @override
  String toString() {
    return 'DetectorStats(total: $totalDetections, scam: $scamDetections, suspicious: $suspiciousDetections, safe: $safeDetections, avgTime: ${averageProcessingTime.inMilliseconds}ms)';
  }
}
