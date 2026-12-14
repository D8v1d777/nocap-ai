/// App-wide constants for Indian Scam Detector

class AppConstants {
  // Model configuration
  static const String modelFileName = 'distilbert_int8.onnx';
  static const int maxSequenceLength = 128;
  static const int modelInputSize = 128;

  // Performance targets (from ARCHITECTURE_PLAN.md)
  static const int targetModelSizeMB = 150;
  static const int targetRamMB = 600;
  static const int targetLatencyMs = 2000;
  static const int targetInferenceMs = 800;

  // OCR configuration
  static const String tessDataPath = 'tessdata';
  static const List<String> ocrLanguages = ['eng', 'hin', 'tel'];

  // Scam detection thresholds
  static const double scamThreshold = 0.75;
  static const double suspiciousThreshold = 0.45;
  static const double safeThreshold = 0.30;

  // Rule engine patterns (English)
  static const Map<String, List<String>> scamPatternsEn = {
    'upi_fraud': [
      r'upi.*credited',
      r'account.*credited.*transfer',
      r'otp.*share',
      r'upi.*pin.*enter',
      r'collect.*request',
      r'money.*request',
    ],
    'fake_kyc': [
      r'kyc.*update',
      r'kyc.*verify',
      r'kyc.*expire',
      r'kyc.*suspend',
      r'aadhaar.*link',
      r'pan.*link',
      r'document.*verify',
    ],
    'digital_arrest': [
      r'digital.*arrest',
      r'cbi.*case',
      r'income.*tax.*notice',
      r'section.*132',
      r'sim.*deactivat',
      r'bank.*merger',
      r'police.*case',
      r'court.*notice',
      r'legal.*action',
      r'warrant',
    ],
    'phishing_link': [
      r'bit\.ly',
      r'tinyurl',
      r'shorturl',
      r'click.*here.*verify',
      r'verify.*account.*link',
      r'update.*details.*link',
      r'secure.*link',
    ],
    'loan_scam': [
      r'instant.*loan',
      r'loan.*approved',
      r'no.*documents.*loan',
      r'low.*interest.*loan',
      r'pre.*approved.*loan',
    ],
    'job_scam': [
      r'work.*from.*home',
      r'earn.*daily',
      r'part.*time.*job',
      r'data.*entry.*job',
      r'government.*job.*click',
    ],
    'prize_scam': [
      r'congratulations.*winner',
      r'you.*won',
      r'prize.*claim',
      r'lottery.*winner',
      r'gift.*card.*won',
    ],
  };

  // Rule engine patterns (Hindi - Devanagari)
  static const Map<String, List<String>> scamPatternsHi = {
    'upi_fraud': [
      r'यूपीआई.*क्रेडिट',
      r'खाता.*जमा.*ट्रांसफर',
      r'ओटीपी.*साझा',
      r'पिन.*दर्ज',
      r'पैसे.*मांग',
    ],
    'fake_kyc': [
      r'केवाईसी.*अपडेट',
      r'केवाईसी.*सत्यापित',
      r'आधार.*लिंक',
      r'पैन.*लिंक',
      r'दस्तावेज.*सत्यापन',
    ],
    'digital_arrest': [
      r'डिजिटल.*गिरफ्तार',
      r'सीबीआई.*मामला',
      r'आयकर.*नोटिस',
      r'सिम.*बंद',
      r'बैंक.*विलय',
      r'पुलिस.*केस',
      r'अदालत.*नोटिस',
      r'कानूनी.*कार्रवाई',
    ],
    'phishing_link': [
      r'बिट\.ली',
      r'क्लिक.*करें.*सत्यापित',
      r'खाता.*सत्यापित.*लिंक',
    ],
    'loan_scam': [
      r'तत्काल.*ऋण',
      r'ऋण.*स्वीकृत',
      r'कम.*ब्याज.*ऋण',
    ],
    'job_scam': [
      r'घर.*से.*काम',
      r'रोज.*कमाई',
      r'सरकारी.*नौकरी',
    ],
    'prize_scam': [
      r'बधाई.*विजेता',
      r'आप.*जीते',
      r'पुरस्कार.*दावा',
    ],
  };

  // Rule engine patterns (Telugu)
  static const Map<String, List<String>> scamPatternsTe = {
    'upi_fraud': [
      r'యూపੀਆఐ.*క్రెడిట్',
      r'ఖాతా.*జమా.*ట్రాన్స్ఫర్',
      r'ఓటీపి.*షేర్',
      r'పిన్.*ఎంటర్',
    ],
    'fake_kyc': [
      r'కెవైసీ.*అప్‌డేట్',
      r'కెవైసీ.*వెరిఫై',
      r'ఆధార్.*లింక్',
      r'ప్యాన్.*లింక్',
    ],
    'digital_arrest': [
      r'డిజిటల్.*అరెస్ట్',
      r'సీబిఐ.*కేసు',
      r'ఆదాయ.Interfaces.*నోటిస్',
      r'సిమ్.*డిఎక్టివేట్',
    ],
    'phishing_link': [
      r'బిట్\.లై',
      r'క్లిక్.*చేయి.*వెరిఫై',
    ],
    'loan_scam': [
      r'తత్యకాలిక.*క 관심ా',
      r'క관심ా.*అనుమోదన',
    ],
    'job_scam': [
      r'ఇల్లు.*నుండి.*పని',
      r'రోజు.*ఆదాయం',
      r'સરકાર్.*ఉద్యోగం',
    ],
    'prize_scam': [
      r'అభినందనలు.*విజేత',
      r'మీరు.*గెలుపు',
      r'పురస్కారం.*దావా',
    ],
  };

  // Whitelist patterns (legitimate messages that should NOT be flagged)
  static const List<String> whitelistPatterns = [
    r'your.*otp.*is',
    r'otp.*for.*transaction',
    r'dear.*customer',
    r'thank.*you.*for.*using',
    r'transaction.*successful',
    r'balance.*is',
    r'available.*balance',
    r'credited.*to.*your.*account',
    r'debited.*from.*your.*account',
    r'your.*aadhaar.*is.*linked',
    r'your.*pan.*is.*linked',
    r'welcome.*to',
    r'thank.*you.*for.*choosing',
  ];

  // UI constants
  static const double defaultPadding = 16.0;
  static const double largePadding = 24.0;
  static const double cardRadius = 16.0;
  static const double buttonRadius = 12.0;
  static const Duration animationDuration = Duration(milliseconds: 300);

  // Text sizes for accessibility (senior-friendly)
  static const double textSizeSmall = 14.0;
  static const double textSizeMedium = 16.0;
  static const double textSizeLarge = 18.0;
  static const double textSizeXLarge = 22.0;
  static const double textSizeXXLarge = 28.0;

  // Colors for verdicts
  static const int safeColor = 0xFF10B981;
  static const int suspiciousColor = 0xFFF59E0B;
  static const int scamColor = 0xFFEF4444;
  static const int backgroundColor = 0xFFF9FAFB;
  static const int surfaceColor = 0xFFFFFFFF;
  static const int primaryColor = 0xFF1E3A8A;
  static const int onPrimaryColor = 0xFFFFFFFF;
}