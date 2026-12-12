library input_pipeline;

import 'dart:io';
import 'package:flutter/services.dart';

/// Input source type
enum InputSource {
  paste,
  share,
  screenshot,
}

/// Result of input processing
class ProcessedInput {
  final String text;
  final InputSource source;
  final String? detectedLanguage;
  final String? originalText; // For OCR: raw extracted text before normalization

  ProcessedInput({
    required this.text,
    required this.source,
    this.detectedLanguage,
    this.originalText,
  });

  @override
  String toString() =>
      'ProcessedInput(source=$source, lang=$detectedLanguage, len=${text.length})';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProcessedInput &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          source == other.source &&
          detectedLanguage == other.detectedLanguage &&
          originalText == other.originalText;

  @override
  int get hashCode =>
      text.hashCode ^
      source.hashCode ^
      detectedLanguage.hashCode ^
      originalText.hashCode;
}

/// Normalize text (trim, fix spacing, remove control chars)
String normalizeText(String text) {
  // Step 1: Remove control characters manually (avoid regex)
  // Control chars: U+0000-U+001F (0-31) and U+007F-U+009F (127-159)
  final noControl = StringBuffer();
  for (final codeUnit in text.codeUnits) {
    if (!((codeUnit >= 0x0000 && codeUnit <= 0x001F) ||
          (codeUnit >= 0x007F && codeUnit <= 0x009F))) {
      noControl.writeCharCode(codeUnit);
    }
  }
  final step1 = noControl.toString();

  // Step 2: Collapse whitespace manually (avoid regex)
  // Whitespace: U+0009-U+000D, U+0020, U+0085, U+00A0, U+1680, U+2000-U+200A, U+2028, U+2029, U+202F, U+205F, U+3000
  final buffer = StringBuffer();
  bool inWhitespace = false;

  for (final codeUnit in step1.codeUnits) {
    final isWhitespace =
        (codeUnit >= 0x0009 && codeUnit <= 0x000D) || // \t, \n, \v, \f, \r
        codeUnit == 0x0020 || // space
        codeUnit == 0x0085 || // NEL
        codeUnit == 0x00A0 || // NBSP
        codeUnit == 0x1680 || // Ogham space mark
        (codeUnit >= 0x2000 && codeUnit <= 0x200A) || // En quad ... hair space
        codeUnit == 0x2028 || // Line separator
        codeUnit == 0x2029 || // Paragraph separator
        codeUnit == 0x202F || // Narrow NBSP
        codeUnit == 0x205F || // Medium mathematical space
        codeUnit == 0x3000; // Ideographic space

    if (isWhitespace) {
      inWhitespace = true;
    } else {
      if (inWhitespace && buffer.isNotEmpty) {
        buffer.write(' ');
      }
      inWhitespace = false;
      buffer.writeCharCode(codeUnit);
    }
  }

  // Step 3: Trim (uses built-in trim which is reliable)
  return buffer.toString().trim();
}

/// Simple language detection based on script
String detectLanguage(String text) {
  if (text.isEmpty) return 'en';

  int devanagari = 0;
  int telugu = 0;
  int bengali = 0;
  int latin = 0;

  for (final codeUnit in text.codeUnits) {
    if (codeUnit >= 0x0900 && codeUnit <= 0x097F) {
      devanagari++;
    } else if (codeUnit >= 0x0C00 && codeUnit <= 0x0C7F) {
      telugu++;
    } else if (codeUnit >= 0x0980 && codeUnit <= 0x09FF) {
      bengali++;
    } else if (codeUnit >= 0x0020 && codeUnit <= 0x007E) {
      latin++;
    }
  }

  final total = devanagari + telugu + bengali + latin;
  if (total == 0) return 'en';

  // Use 40% threshold to avoid misclassifying code-mixed text
  // Default to English (Latin script) for mixed/ambiguous content
  if (devanagari > total * 0.4) return 'hi';
  if (telugu > total * 0.4) return 'te';
  if (bengali > total * 0.4) return 'bn';
  return 'en';
}

/// Input pipeline - handles text from paste, share sheet, and OCR
class InputPipeline {
  static const MethodChannel _inputChannel = MethodChannel('nocap_ai/input');
  static const MethodChannel _ocrChannel = MethodChannel('nocap_ai/ocr');

  /// Process pasted text
  static Future<ProcessedInput> processPaste(String text) async {
    final normalized = normalizeText(text);
    final language = detectLanguage(normalized);
    return ProcessedInput(
      text: normalized,
      source: InputSource.paste,
      detectedLanguage: language,
    );
  }

  /// Process text from share intent
  static Future<ProcessedInput> processShare(String text) async {
    final normalized = normalizeText(text);
    final language = detectLanguage(normalized);
    return ProcessedInput(
      text: normalized,
      source: InputSource.share,
      detectedLanguage: language,
    );
  }

  /// Process screenshot via OCR - pick image from gallery and extract text
  static Future<ProcessedInput> processScreenshot() async {
    try {
      // Pick image using native image picker
      final imagePath = await _pickImageForOcr();
      if (imagePath == null) {
        throw Exception('No image selected');
      }

      // Extract text using OCR
      final result = await _ocrChannel.invokeMethod('extractText', {
        'imagePath': imagePath,
      });

      if (result == null || result.toString().trim().isEmpty) {
        throw Exception('OCR returned empty text');
      }

      final rawText = result.toString();
      final normalized = normalizeText(rawText);
      final language = detectLanguage(normalized);

      return ProcessedInput(
        text: normalized,
        source: InputSource.screenshot,
        detectedLanguage: language,
        originalText: rawText,
      );
    } on PlatformException catch (e) {
      throw Exception('OCR failed: ${e.message}');
    }
  }

  /// Pick image for OCR using native image picker
  static Future<String?> _pickImageForOcr() async {
    try {
      final result = await _inputChannel.invokeMethod('pickImageForOcr');
      return result as String?;
    } catch (_) {
      return null;
    }
  }

  /// Check if share intent is available (Android)
  static Future<bool> hasShareIntent() async {
    try {
      final result = await _inputChannel.invokeMethod('hasShareIntent');
      return result == true;
    } catch (_) {
      return false;
    }
  }

  /// Get shared text from intent (Android)
  static Future<String?> getSharedText() async {
    try {
      final result = await _inputChannel.invokeMethod('getSharedText');
      return result as String?;
    } catch (_) {
      return null;
    }
  }
}

/// OCR Service - wraps ML Kit Text Recognition
class OCRService {
  static const MethodChannel _channel = MethodChannel('nocap_ai/ocr');

  /// Extract text from image file
  static Future<String> extractText(String imagePath) async {
    try {
      final result = await _channel.invokeMethod('extractText', {
        'imagePath': imagePath,
      });
      return result as String? ?? '';
    } on PlatformException catch (e) {
      throw Exception('OCR failed: ${e.message}');
    }
  }

  /// Check if OCR is available
  static Future<bool> isAvailable() async {
    try {
      final result = await _channel.invokeMethod('isAvailable');
      return result == true;
    } catch (_) {
      return false;
    }
  }

  /// Get supported languages
  static Future<List<String>> getSupportedLanguages() async {
    try {
      final result = await _channel.invokeMethod('getSupportedLanguages');
      return (result as List).cast<String>();
    } catch (_) {
      return ['en', 'hi', 'te', 'bn', 'bn_en'];
    }
  }
}
