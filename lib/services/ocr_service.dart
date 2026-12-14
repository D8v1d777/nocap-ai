/// OCR Service for Flutter Android
/// Uses platform channels to communicate with Tesseract OCR on Android

import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/services.dart';

class OcrService {
  static const MethodChannel _channel = MethodChannel('indian_scam_detector/ocr');

  bool _isInitialized = false;
  String? _tessDataPath;
  List<String> _loadedLanguages = [];

  /// Initialize Tesseract OCR
  Future<OcrInitResult> initialize({
    String? tessDataPath,
    List<String> languages = const ['eng', 'hin', 'tel'],
  }) async {
    try {
      _tessDataPath = tessDataPath ?? 'tessdata';
      _loadedLanguages = languages;

      final result = await _channel.invokeMethod('initialize', {
        'tessDataPath': _tessDataPath,
        'languages': languages,
      });

      _isInitialized = result['success'] as bool? ?? false;

      return OcrInitResult(
        success: _isInitialized,
        loadedLanguages: (result['loadedLanguages'] as List?)?.cast<String>() ?? [],
        error: result['error'] as String?,
      );
    } on PlatformException catch (e) {
      return OcrInitResult(
        success: false,
        loadedLanguages: [],
        error: 'Platform error: ${e.message}',
      );
    } catch (e) {
      return OcrInitResult(
        success: false,
        loadedLanguages: [],
        error: e.toString(),
      );
    }
  }

  /// Recognize text from image bytes
  Future<OcrResult> recognizeFromBytes({
    required Uint8List imageBytes,
    String language = 'eng',
    int? rotationDegrees,
  }) async {
    if (!_isInitialized) {
      return OcrResult(
        success: false,
        text: '',
        error: 'OCR service not initialized',
      );
    }

    try {
      final stopwatch = Stopwatch()..start();

      final result = await _channel.invokeMethod('recognize', {
        'imageBytes': imageBytes,
        'language': language,
        'rotationDegrees': rotationDegrees ?? 0,
      });

      final elapsedMs = stopwatch.elapsedMilliseconds;

      return OcrResult(
        success: result['success'] as bool? ?? false,
        text: result['text'] as String? ?? '',
        confidence: (result['confidence'] as num?)?.toDouble() ?? 0.0,
        processingTimeMs: elapsedMs,
        detectedLanguage: result['detectedLanguage'] as String?,
        error: result['error'] as String?,
      );
    } on PlatformException catch (e) {
      return OcrResult(
        success: false,
        text: '',
        processingTimeMs: stopwatch.elapsedMilliseconds,
        error: 'Platform error: ${e.message}',
      );
    } catch (e) {
      return OcrResult(
        success: false,
        text: '',
        processingTimeMs: stopwatch.elapsedMilliseconds,
        error: e.toString(),
      );
    }
  }

  /// Recognize text from file path
  Future<OcrResult> recognizeFromFile({
    required String filePath,
    String language = 'eng',
  }) async {
    if (!_isInitialized) {
      return OcrResult(
        success: false,
        text: '',
        error: 'OCR service not initialized',
      );
    }

    try {
      final stopwatch = Stopwatch()..start();

      final result = await _channel.invokeMethod('recognizeFromFile', {
        'filePath': filePath,
        'language': language,
      });

      final elapsedMs = stopwatch.elapsedMilliseconds;

      return OcrResult(
        success: result['success'] as bool? ?? false,
        text: result['text'] as String? ?? '',
        confidence: (result['confidence'] as num?)?.toDouble() ?? 0.0,
        processingTimeMs: elapsedMs,
        detectedLanguage: result['detectedLanguage'] as String?,
        error: result['error'] as String?,
      );
    } on PlatformException catch (e) {
      return OcrResult(
        success: false,
        text: '',
        processingTimeMs: stopwatch.elapsedMilliseconds,
        error: 'Platform error: ${e.message}',
      );
    } catch (e) {
      return OcrResult(
        success: false,
        text: '',
        processingTimeMs: stopwatch.elapsedMilliseconds,
        error: e.toString(),
      );
    }
  }

  /// Auto-detect language and recognize
  Future<OcrResult> recognizeAutoLanguage({
    required Uint8List imageBytes,
    List<String> candidateLanguages = const ['eng', 'hin', 'tel'],
  }) async {
    // Try each language and pick the one with highest confidence
    OcrResult? bestResult;
    double bestConfidence = 0.0;

    for (final lang in candidateLanguages) {
      final result = await recognizeFromBytes(
        imageBytes: imageBytes,
        language: lang,
      );

      if (result.success && result.confidence > bestConfidence) {
        bestConfidence = result.confidence;
        bestResult = result;
      }
    }

    return bestResult ?? OcrResult(
      success: false,
      text: '',
      error: 'Failed to recognize with any language',
    );
  }

  /// Check if service is initialized
  bool get isInitialized => _isInitialized;

  /// Get loaded languages
  List<String> get loadedLanguages => _loadedLanguages;

  /// Release resources
  Future<void> dispose() async {
    try {
      await _channel.invokeMethod('dispose');
      _isInitialized = false;
      _loadedLanguages = [];
    } catch (e) {
      // Ignore disposal errors
    }
  }
}

/// Result of OCR initialization
class OcrInitResult {
  final bool success;
  final List<String> loadedLanguages;
  final String? error;

  const OcrInitResult({
    required this.success,
    required this.loadedLanguages,
    this.error,
  });

  @override
  String toString() {
    return 'OcrInitResult(success: $success, languages: $loadedLanguages)';
  }
}

/// Result of OCR recognition
class OcrResult {
  final bool success;
  final String text;
  final double confidence;
  final int processingTimeMs;
  final String? detectedLanguage;
  final String? error;

  const OcrResult({
    required this.success,
    required this.text,
    required this.confidence,
    required this.processingTimeMs,
    this.detectedLanguage,
    this.error,
  });

  @override
  String toString() {
    return 'OcrResult(success: $success, text: "${text.substring(0, text.length.clamp(0, 50))}...", confidence: ${(confidence * 100).toStringAsFixed(1)}%, time: ${processingTimeMs}ms)';
  }
}