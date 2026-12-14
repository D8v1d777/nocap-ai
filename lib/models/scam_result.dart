/// Scam detection verdict types
enum VerdictType {
  safe('Safe', '🟢', Color(0xFF10B981)),
  suspicious('Suspicious', '🟡', Color(0xFFF59E0B)),
  scam('Scam', '🔴', Color(0xFFEF4444'));

  const VerdictType(this.label, this.emoji, this.color);
  final String label;
  final String emoji;
  final Color color;
}

/// Language support
enum SupportedLanguage {
  english('English', 'en', 'English'),
  hindi('हिन्दी', 'hi', 'Hindi'),
  telugu('తెలుగు', 'te', 'Telugu');

  const SupportedLanguage(this.nativeName, this.code, this.englishName);
  final String nativeName;
  final String code;
  final String englishName;
}

/// Result of scam detection
class ScamResult {
  final VerdictType verdict;
  final double confidence;
  final String explanation;
  final String language;
  final List<String> matchedRules;
  final Duration processingTime;
  final bool fromOCR;
  final String? originalText;

  const ScamResult({
    required this.verdict,
    required this.confidence,
    required this.explanation,
    required this.language,
    required this.matchedRules,
    required this.processingTime,
    this.fromOCR = false,
    this.originalText,
  });

  /// Create a safe result
  factory ScamResult.safe({
    required String explanation,
    required String language,
    required Duration processingTime,
    List<String> matchedRules = const [],
    bool fromOCR = false,
    String? originalText,
  }) {
    return ScamResult(
      verdict: VerdictType.safe,
      confidence: 0.95,
      explanation: explanation,
      language: language,
      matchedRules: matchedRules,
      processingTime: processingTime,
      fromOCR: fromOCR,
      originalText: originalText,
    );
  }

  /// Create a suspicious result
  factory ScamResult.suspicious({
    required String explanation,
    required String language,
    required Duration processingTime,
    required List<String> matchedRules,
    bool fromOCR = false,
    String? originalText,
  }) {
    return ScamResult(
      verdict: VerdictType.suspicious,
      confidence: 0.75,
      explanation: explanation,
      language: language,
      matchedRules: matchedRules,
      processingTime: processingTime,
      fromOCR: fromOCR,
      originalText: originalText,
    );
  }

  /// Create a scam result
  factory ScamResult.scam({
    required String explanation,
    required String language,
    required Duration processingTime,
    required List<String> matchedRules,
    bool fromOCR = false,
    String? originalText,
  }) {
    return ScamResult(
      verdict: VerdictType.scam,
      confidence: 0.92,
      explanation: explanation,
      language: language,
      matchedRules: matchedRules,
      processingTime: processingTime,
      fromOCR: fromOCR,
      originalText: originalText,
    );
  }

  /// Create an error result
  factory ScamResult.error(String message, String language) {
    return ScamResult(
      verdict: VerdictType.safe, // Default to safe on error
      confidence: 0.0,
      explanation: message,
      language: language,
      matchedRules: const [],
      processingTime: Duration.zero,
    );
  }

  /// Get localized verdict label
  String getLocalizedVerdict(SupportedLanguage lang) {
    switch (lang) {
      case SupportedLanguage.hindi:
        switch (verdict) {
          case VerdictType.safe:
            return 'सुरक्षित';
          case VerdictType.suspicious:
            return 'संदिग्ध';
          case VerdictType.scam:
            return 'घोटाला';
        }
      case SupportedLanguage.telugu:
        switch (verdict) {
          case VerdictType.safe:
            return 'భద్రత';
          case VerdictType.suspicious:
            return 'సందేహాస్పదం';
          case VerdictType.scam:
            return 'మోసం';
        }
      default:
        return verdict.label;
    }
  }

  /// Get localized explanation (simplified - in production use proper i18n)
  String getLocalizedExplanation(SupportedLanguage lang) {
    // In production, use proper translation files
    // For now, return English with language indicator
    if (lang == SupportedLanguage.english) return explanation;
    return '[$lang.englishName] $explanation';
  }

  Map<String, dynamic> toJson() {
    return {
      'verdict': verdict.name,
      'confidence': confidence,
      'explanation': explanation,
      'language': language,
      'matchedRules': matchedRules,
      'processingTimeMs': processingTime.inMilliseconds,
      'fromOCR': fromOCR,
      'originalText': originalText,
    };
  }

  @override
  String toString() {
    return 'ScamResult(verdict: ${verdict.label}, confidence: ${(confidence * 100).toStringAsFixed(1)}%, lang: $language)';
  }
}