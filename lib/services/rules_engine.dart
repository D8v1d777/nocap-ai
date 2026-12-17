/// Rules Engine for fast scam pattern matching
/// Provides instant detection of obvious scams before ML inference

import 'dart:async';
import '../models/scam_result.dart';
import '../utils/constants.dart';

class RulesEngine {
  RulesEngine._();
  static final RulesEngine _instance = RulesEngine._();
  factory RulesEngine() => _instance;

  final Map<String, List<RegExp>> _compiledPatterns = {};
  bool _initialized = false;

  /// Initialize and compile all regex patterns
  void initialize() {
    if (_initialized) return;

    // Compile English patterns
    for (final entry in AppConstants.scamPatternsEn.entries) {
      _compiledPatterns['en_${entry.key}'] = entry.value
          .map((pattern) => RegExp(pattern, caseSensitive: false))
          .toList();
    }

    // Compile Hindi patterns
    for (final entry in AppConstants.scamPatternsHi.entries) {
      _compiledPatterns['hi_${entry.key}'] = entry.value
          .map((pattern) => RegExp(pattern, caseSensitive: false))
          .toList();
    }

    // Compile Telugu patterns
    for (final entry in AppConstants.scamPatternsTe.entries) {
      _compiledPatterns['te_${entry.key}'] = entry.value
          .map((pattern) => RegExp(pattern, caseSensitive: false))
          .toList();
    }

    // Compile whitelist patterns
    _compiledPatterns['whitelist'] = AppConstants.whitelistPatterns
        .map((pattern) => RegExp(pattern, caseSensitive: false))
        .toList();

    _initialized = true;
  }

  /// Check if text matches any whitelist pattern (legitimate message)
  bool _isWhitelisted(String text) {
    final whitelistPatterns = _compiledPatterns['whitelist'] ?? [];
    for (final pattern in whitelistPatterns) {
      if (pattern.hasMatch(text)) {
        return true;
      }
    }
    return false;
  }

  /// Detect language from text (simple script detection)
  String _detectLanguage(String text) {
    // Check for Devanagari script (Hindi)
    if (RegExp(r'[ऀ-ॿ]').hasMatch(text)) {
      return 'hi';
    }
    // Check for Telugu script
    if (RegExp(r'[ఀ-౿]').hasMatch(text)) {
      return 'te';
    }
    // Default to English
    return 'en';
  }

  /// Get patterns for a specific language
  List<String> _getPatternKeysForLanguage(String lang) {
    const categories = [
      'upi_fraud',
      'fake_kyc',
      'digital_arrest',
      'phishing_link',
      'loan_scam',
      'job_scam',
      'prize_scam',
    ];
    return categories.map((cat) => '${lang}_$cat').toList();
  }

  /// Run rules check on text
  /// Returns (isScam, matchedRules, verdict) where verdict is 'scam' | 'suspicious' | 'safe' | null
  RulesCheckResult check(String text) {
    if (!_initialized) initialize();

    final lowerText = text.toLowerCase().trim();

    // Quick whitelist check - if whitelisted, return safe immediately
    if (_isWhitelisted(lowerText)) {
      return RulesCheckResult(
        isMatch: false,
        verdict: 'safe',
        matchedRules: ['whitelist_match'],
        confidence: 0.95,
      );
    }

    final language = _detectLanguage(text);
    final patternKeys = _getPatternKeysForLanguage(language);

    final matchedRules = <String>[];
    int scamMatches = 0;
    int suspiciousMatches = 0;

    // High-confidence scam patterns (immediate scam verdict)
    const highConfidenceCategories = [
      'upi_fraud',
      'fake_kyc',
      'digital_arrest',
      'phishing_link',
    ];

    // Medium-confidence patterns (suspicious)
    const mediumConfidenceCategories = [
      'loan_scam',
      'job_scam',
      'prize_scam',
    ];

    for (final key in patternKeys) {
      final patterns = _compiledPatterns[key] ?? [];
      for (final pattern in patterns) {
        if (pattern.hasMatch(lowerText)) {
          matchedRules.add(key);
          // Keep compound categories such as fake_kyc and upi_fraud intact.
          final category = key.substring(key.indexOf('_') + 1);
          if (highConfidenceCategories.contains(category)) {
            scamMatches++;
          } else if (mediumConfidenceCategories.contains(category)) {
            suspiciousMatches++;
          }
        }
      }
    }

    // Determine verdict based on matches
    String verdict;
    double confidence;

    if (scamMatches > 0) {
      verdict = 'scam';
      confidence = 0.92 + (scamMatches * 0.02).clamp(0.0, 0.06);
    } else if (suspiciousMatches > 0) {
      verdict = 'suspicious';
      confidence = 0.65 + (suspiciousMatches * 0.05).clamp(0.0, 0.20);
    } else {
      verdict = 'safe';
      confidence = 0.55; // Low confidence safe - needs ML verification
    }

    return RulesCheckResult(
      isMatch: verdict != 'safe',
      verdict: verdict,
      matchedRules: matchedRules,
      confidence: confidence.clamp(0.0, 1.0),
      language: language,
    );
  }

  /// Get explanation for matched rules in specified language
  String getExplanation(RulesCheckResult result, String language) {
    if (result.verdict == 'safe') {
      return _getSafeExplanation(language);
    }

    final explanations = <String>[];

    for (final rule in result.matchedRules) {
      final separator = rule.indexOf('_');
      final category = separator == -1 ? rule : rule.substring(separator + 1);

      final explanation = _getCategoryExplanation(category, language);
      if (explanation.isNotEmpty) {
        explanations.add(explanation);
      }
    }

    if (explanations.isEmpty) {
      return _getGenericExplanation(result.verdict, language);
    }

    return explanations.join(' ');
  }

  String _getCategoryExplanation(String category, String language) {
    final explanations = {
      'en': {
        'upi_fraud': 'This looks like a UPI transfer scam. Never share OTP or PIN for "receiving" money.',
        'fake_kyc': 'Banks never ask for KYC updates via SMS links. Visit your branch directly.',
        'digital_arrest': 'Government agencies never threaten arrest via WhatsApp/SMS. This is a fake "digital arrest" scam.',
        'phishing_link': 'Suspicious short link detected. Official banks never use bit.ly or similar shorteners.',
        'loan_scam': 'Legitimate lenders never approve loans instantly without documents. This is a loan scam.',
        'job_scam': 'Real employers never ask for money upfront. "Work from home" offers with high daily pay are fake.',
        'prize_scam': 'You cannot win a lottery you never entered. Never pay to claim a "prize".',
      },
      'hi': {
        'upi_fraud': 'यह UPI ट्रांसफर घोटाला लगता है। पैसे "प्राप्त" करने के लिए कभी OTP या PIN साझा न करें।',
        'fake_kyc': 'बैंक कभी SMS लिंक के जरिए KYC अपडेट नहीं मांगते। सीधे अपनी शाखा जाएं।',
        'digital_arrest': 'सरकारी एजेंसियां WhatsApp/SMS के जरिए गिरफ्तारी की धमकी नहीं देतीं। यह नकली "डिजिटल गिरफ्तारी" घोटाला है।',
        'phishing_link': 'संदिग्ध छोटा लिंक मिला। आधिकारिक बैंक कभी bit.ly जैसे शॉर्टनर का उपयोग नहीं करते।',
        'loan_scam': 'वैध ऋणदाता बिना दस्तावेजों के तत्काल ऋण स्वीकृत नहीं करते। यह ऋण घोटाला है।',
        'job_scam': 'असली नियोक्ता कभी अग्रिम पैसा नहीं मांगते। अधिक दैनिक वेतन वाले "घर से काम" प्रस्ताव नकली हैं।',
        'prize_scam': 'आप वह लॉटरी नहीं जीत सकते जिसमें आपने कभी भाग नहीं लिया। "पुरस्कार" पाने के लिए कभी भुगतान न करें।',
      },
      'te': {
        'upi_fraud': 'ఇది UPI ట్రాన్స్‌ఫర్ మోసం కనిపిస్తుంది। "పప్తో" కావడానికి OTP లేదా PIN chịeilt అవకల الإمارات。',
        'fake_kyc': 'బ్యాంక్స్ SMS లింక్స్ ద్వారా KYC అప్‌డేట్‌ను కోరవు। నేరుగా మీ శాఖకు వెళ్ళండి।',
        'digital_arrest': 'సరకార ഏజెన్సీలు WhatsApp/SMS ద్వారా అరెస్ట్ సకటు వేయవు। ఇది నకలి "డిజిటల్ అరెస్ట్" మోసం।',
        'phishing_link': 'అమెరికా చిన్న లింక్ కనుగొనబడింది। అధికారిక బ్యాంక్స్ bit.ly వంటి شور్టెనర్లు ఉపయోగించవు।',
        'loan_scam': 'చట్టపరమైన రుణదాతలు докуменట్లు లేకుండా తత్కాలిక రుణాన్ని అనుమోదించవు। ఇది రుణ మోసం।',
        'job_scam': 'వాస్తవ నియోజకులు ముందు பணాన్ని కోరవు। ఎక్కువ రోజు వెతనముతో "ఇల్లు నుండి పని" ఆఫర్లు నకలి।',
        'prize_scam': 'మీరు ఎప్పుడూ పాల్గొనని లಾಟరీని మీరు గెలుపుకోలేరు। "పురస్కారం" కోసం ఎప్పుడూ చెల్లించకూడదు।',
      },
    };

    return explanations[language]?[category] ?? '';
  }

  String _getSafeExplanation(String language) {
    switch (language) {
      case 'hi':
        return 'यह संदेश सुरक्षित लगता है। कोई संदिग्ध पैटर्न नहीं मिला।';
      case 'te':
        return 'ఈ సందేశం సురక్షితంగా కనిపిస్తుంది। ఆసక్తికరమైన ప్యాటర్న్‌లు కనుగొనబడలేదు।';
      default:
        return 'This message appears safe. No suspicious patterns detected.';
    }
  }

  String _getGenericExplanation(String verdict, String language) {
    switch (language) {
      case 'hi':
        return verdict == 'scam'
            ? 'यह संदेश घोटाले के पैटर्न से मेल खाता है। सावधान रहें।'
            : 'यह संदेश संदिग्ध लगता है। सत्यापित करने के बाद ही कार्रवाई करें।';
      case 'te':
        return verdict == 'scam'
            ? 'ఈ సందేశం మోసం ప్యాటర్న్‌తో మేల్ అవుతుంది。 జాగ్రత్తا వkanı।'
            : 'ఈ సందేశం సందేహాస్పదంగా కనిపిస్తుంది। ధృవీకరించి తర్వాత చర్య చేయండి।';
      default:
        return verdict == 'scam'
            ? 'This message matches known scam patterns. Be cautious.'
            : 'This message looks suspicious. Verify before taking action.';
    }
  }
}

/// Result of rules engine check
class RulesCheckResult {
  final bool isMatch;
  final String verdict; // 'scam', 'suspicious', 'safe'
  final List<String> matchedRules;
  final double confidence;
  final String language;

  const RulesCheckResult({
    required this.isMatch,
    required this.verdict,
    required this.matchedRules,
    required this.confidence,
    this.language = 'en',
  });

  @override
  String toString() {
    return 'RulesCheckResult(verdict: $verdict, confidence: ${(confidence * 100).toStringAsFixed(1)}%, rules: $matchedRules, lang: $language)';
  }
}
