library explanations;

/// Explanation generator for scam verdicts
/// Provides plain-language reasons in multiple languages
class ExplanationGenerator {
  // Language codes (kept for reference)
  // static const String _en = 'en';
  static const String _hi = 'hi';
  static const String _te = 'te';
  static const String _bn = 'bn';

  /// Generate explanation for a verdict
  static List<String> generate({
    required String verdict, // 'scam', 'suspicious', 'safe'
    required Map<String, double> probabilities,
    required String language,
    required List<String> signals, // Detected risk signals
  }) {
    switch (language) {
      case _hi:
        return _generateHindi(verdict, probabilities, signals);
      case _te:
        return _generateTelugu(verdict, probabilities, signals);
      case _bn:
        return _generateBengali(verdict, probabilities, signals);
      default:
        return _generateEnglish(verdict, probabilities, signals);
    }
  }

  static List<String> _generateEnglish(
    String verdict,
    Map<String, double> probs,
    List<String> signals,
  ) {
    final explanations = <String>[];

    switch (verdict) {
      case 'scam':
        explanations.add(
          'This message shows strong indicators of a scam attempt.',
        );
        break;
      case 'suspicious':
        explanations.add(
          'This message has some concerning patterns but isn\'t clearly a scam.',
        );
        break;
      case 'safe':
        explanations.add(
          'No strong risk indicators found. This appears to be a legitimate message.',
        );
        break;
    }

    // Add signal-specific explanations
    for (final signal in signals) {
      explanations.add(_explainSignal(signal));
    }

    // Add probability breakdown
    final sortedProbs = probs.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    explanations.add(
      'Confidence: ${(sortedProbs.first.value * 100).toStringAsFixed(0)}% '
      '${sortedProbs.first.key}',
    );

    // Safety disclaimer
    if (verdict != 'safe') {
      explanations.add(
        '⚠️ Never share OTPs, PINs, or passwords. Verify independently with your bank.',
      );
    }

    return explanations;
  }

  static List<String> _generateHindi(
    String verdict,
    Map<String, double> probs,
    List<String> signals,
  ) {
    final explanations = <String>[];

    switch (verdict) {
      case 'scam':
        explanations.add('यह संदेश धोखाधड़ी के स्पष्ट संकेत दिखाता है।');
        break;
      case 'suspicious':
        explanations.add('इस संदेश में कुछ चिंताजनक पैटर्न हैं लेकिन यह स्पष्ट रूप से घोटाला नहीं है।');
        break;
      case 'safe':
        explanations.add('कोई मजबूत जोखिम संकेत नहीं मिले। यह एक वैध संदेश प्रतीत होता है।');
        break;
    }

    for (final signal in signals) {
      explanations.add(_explainSignalHindi(signal));
    }

    final sortedProbs = probs.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    explanations.add(
      'विश्वास: ${(sortedProbs.first.value * 100).toStringAsFixed(0)}% '
      '${_translateLabel(sortedProbs.first.key, _hi)}',
    );

    if (verdict != 'safe') {
      explanations.add(
        '⚠️ कभी भी OTP, PIN या पासवर्ड साझा न करें। अपने बैंक से स्वतंत्र रूप से सत्यापित करें।',
      );
    }

    return explanations;
  }

  static List<String> _generateTelugu(
    String verdict,
    Map<String, double> probs,
    List<String> signals,
  ) {
    final explanations = <String>[];

    switch (verdict) {
      case 'scam':
        explanations.add('ఈ సందేశం దోషకరమైన సూచనలను చూపిస్తుంది.');
        break;
      case 'suspicious':
        explanations.add('ఈ సందేశంలో కొన్ని ఆందోలనకరమైన పద్ధతులు ఉన్నాయి కానీ అది స్పష్టంగా మోసం కాదు.');
        break;
      case 'safe':
        explanations.add('ఈ సందేశం చోటు లేనిదని సూచిస్తుంది. ఇది చట్టబద్ధ సందేశంగా కనిపిస్తుంది.');
        break;
    }

    for (final signal in signals) {
      explanations.add(_explainSignalTelugu(signal));
    }

    final sortedProbs = probs.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    explanations.add(
      'విశ్వాసం: ${(sortedProbs.first.value * 100).toStringAsFixed(0)}% '
      '${_translateLabel(sortedProbs.first.key, _te)}',
    );

    if (verdict != 'safe') {
      explanations.add(
        '⚠️ ఎప్పుడూ OTP, PIN లేదా పాస్‌వర్డ్‌లను పంచుకోకండి. మీ బ్యాంకుతో స్వతంత్రంగా ధృవీకరించండి.',
      );
    }

    return explanations;
  }

  static List<String> _generateBengali(
    String verdict,
    Map<String, double> probs,
    List<String> signals,
  ) {
    final explanations = <String>[];

    switch (verdict) {
      case 'scam':
        explanations.add('এই বার্তাটি প্রতারনার স্পষ্ট লক্ষণ দেখাচ্ছে।');
        break;
      case 'suspicious':
        explanations.add('এই বার্তাটিতে কিছু চিন্তাজনক প্যাটার্ন আছে কিন্তু এটি স্পষ্টভাবে প্রতারণা নয়।');
        break;
      case 'safe':
        explanations.add('কোনো শক্তিশালী ঝুঁকি সংকেত পাওয়া যায়নি। এটি একটি বৈধ বার্তা মনে হচ্ছে।');
        break;
    }

    for (final signal in signals) {
      explanations.add(_explainSignalBengali(signal));
    }

    final sortedProbs = probs.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    explanations.add(
      'আত্মবিশ্বাস: ${(sortedProbs.first.value * 100).toStringAsFixed(0)}% '
      '${_translateLabel(sortedProbs.first.key, _bn)}',
    );

    if (verdict != 'safe') {
      explanations.add(
        '⚠️ কখনও OTP, PIN বা পাসওয়ার্ড শেয়ার করবেন না। আপনার ব্যাংকের সাথে স্বতন্ত্রভাবে যাচাই করুন।',
      );
    }

    return explanations;
  }

  static String _explainSignal(String signal) {
    switch (signal) {
      case 'upi_request':
        return '• Requests money via UPI or asks you to approve a payment';
      case 'otp_request':
        return '• Asks for OTP, PIN, or password — legitimate organizations never ask for these';
      case 'kyc_threat':
        return '• Threatens account closure/KYC expiry — banks don\'t threaten via SMS';
      case 'suspicious_url':
        return '• Contains a suspicious or shortened link — could lead to phishing site';
      case 'impersonation':
        return '• Pretends to be from a bank, government, or delivery service';
      case 'job_offer':
        return '• Unsolicited job offer with high pay for little work — likely fake';
      case 'loan_offer':
        return '• Instant loan offer with no credit check — often a debt trap';
      case 'lottery_prize':
        return '• Claims you won a lottery/prize you never entered';
      case 'courier_delivery':
        return '• Fake delivery notification asking for payment or personal info';
      case 'digital_arrest':
        return '• Threatens legal action/digital arrest — police don\'t operate this way';
      case 'investment_crypto':
        return '• Promises guaranteed high returns on crypto/investment — too good to be true';
      case 'refund_offer':
        return '• Offers refund/tax return asking for bank details';
      default:
        return '• Suspicious pattern detected: $signal';
    }
  }

  static String _explainSignalHindi(String signal) {
    switch (signal) {
      case 'upi_request':
        return '• UPI के जरिए पैसे मांगता है या भुगतान approve करने को कहता है';
      case 'otp_request':
        return '• OTP, PIN या पासवर्ड मांगता है — वैध संस्थाएं कभी नहीं मांगतीं';
      case 'kyc_threat':
        return '• खाता बंद करने/KYC समाप्ति की धमकी — बैंक SMS से धमकी नहीं देते';
      case 'suspicious_url':
        return '• संदिग्ध या छोटा लिंक है — फिशिंग साइट पर ले जा सकता है';
      case 'impersonation':
        return '• बैंक, सरकार या डिलीवरी सेवा होने का दिखावा करता है';
      case 'job_offer':
        return '• बिना मांगी नौकरी का प्रस्ताव जिसमें कम काम के लिए ज्यादा वेतन — नकली';
      case 'loan_offer':
        return '• बिना क्रेडिट चेक के तुरंत लोन — अक्सर कर्ज का जाल';
      case 'lottery_prize':
        return '• दावा करता है कि आपने लॉटरी/ईनाम जीता जो आपने कभी नहीं खेला';
      case 'courier_delivery':
        return '• नकली डिलीवरी सूचना जो भुगतान या निजी जानकारी मांगती है';
      case 'digital_arrest':
        return '• कानूनी कार्रवाई/डिजिटल गिरफ्तारी की धमकी — पुलिस ऐसे काम नहीं करती';
      case 'investment_crypto':
        return '• क्रिप्टो/निवेश पर गारंटीड उच्च रिटर्न का वादा — सच होने के लिए बहुत अच्छा';
      case 'refund_offer':
        return '• रिफंड/टैक्स रिटर्न का प्रस्ताव देकर बैंक विवरण मांगता है';
      default:
        return '• संदिग्ध पैटर्न देखा गया: $signal';
    }
  }

  static String _explainSignalTelugu(String signal) {
    switch (signal) {
      case 'upi_request':
        return '• UPI ద్వారా డబ్బు అడిగుతుంది లేదా చెల్లింపు అనుమోదించడానికి అడిగుతుంది';
      case 'otp_request':
        return '• OTP, PIN లేదా పాస్‌వర్డ్ అడిగుతుంది — చట్టబద్ధ సంస్థలు ఎప్పుడూ అడగవు';
      case 'kyc_threat':
        return '• ఖాతా మూచడం/KYC ముగింపు — బి juxt SMS ద్వారా భయపడ左传ు';
      case 'suspicious_url':
        return '• సందేహాస్పద లేదా చిన్న లింక్ ఉంది — ఫిషింగ్ సైట్కు తీసుకెళ్లవచ్చు';
      case 'impersonation':
        return '• ಬ್ಯಾಂಕ್, ਸਰਕਾਰ లేదా డెలివరీ సేవలencji ప్రతిరూపిస్తుందు';
      case 'job_offer':
        return '• అడిగని ఉద్యోగ కోరిక, ఎక్కువ బందోబస్తు తక్కువ పని — నకలి';
      case 'loan_offer':
        return '• క్రెడిట్ చెక్ లేకుండా తొల bağlantılar — సాధారణంగా கடవలें వొంగాలు';
      case 'lottery_prize':
        return '• మీరు ఎప్పుడూ ఆడలేని లాటరీ/ఇనాము గెలిపటన్నడुगానీ';
      case 'courier_delivery':
        return '• నకలి డెలివరీ సూచన, చెల్లింపు లేదా వ్యక్తిగత సమాచారం అడిగుతుంది';
      case 'digital_arrest':
        return '• డిజిటల్ అరెస్ట్/చట్ట നടపడి భయపెట్టడం — పోలీస్ ఇలా పని చేయదు';
      case 'investment_crypto':
        return '• క్రిప్టో/నివేశంలో గారంటీ పెట్టిన ఫలితాలు — నిజం అవ్వడానికి చాలా మంచిది';
      case 'refund_offer':
        return '• రిఫండ్/టాక్స్ రిటర్న్ కోరిక, బ్యాంక్ వివరాలు అడిగుతుంది';
      default:
        return '• సందేహాస్పద ప్యాటర్న్ కనుగొనబడింది: $signal';
    }
  }

  static String _explainSignalBengali(String signal) {
    switch (signal) {
      case 'upi_request':
        return '• UPI-এর মাধ্যমে টাকা চায় বা পেমেন্ট অনুমোদন করতে বলে';
      case 'otp_request':
        return '• OTP, PIN বা পাসওয়ার্ড চায় — বৈধ সংস্থা কখনওই এই চেয়ে না';
      case 'kyc_threat':
        return '• অ্যাকাউন্ট বন্ধ/ KYC মেয়াদোত্তীর্ণের হুমকি — ব্যাংক SMS-এ হুমকি দেয় না';
      case 'suspicious_url':
        return '• সন্দেহজনক বা ছোট লিংক আছে — ফিশিং সাইটে নিয়ে যেতে পারে';
      case 'impersonation':
        return '• ব্যাংক, সরকার বা ডেলিভারি সেবা হোনোর ভান করে';
      case 'job_offer':
        return '• অনামন্ত্রিত চাকরির প্রস্তাব বেশি বেতনে কম কাজের — নকল';
      case 'loan_offer':
        return '• ক্রেডিট চেক ছাড়া তাৎক্ষণিক লোণ — প্রায়শই ঋণের ফাঁদ';
      case 'lottery_prize':
        return '• দাবি করে আপনি লটারি/পুরস্কার জিতেেছেন যা আপনি কখনো খেলেননি';
      case 'courier_delivery':
        return '• নকল ডেলিভারি বিজ্ঞপ্তি যা পেমেন্ট বা ব্যক্তিগত তথ্য চায়';
      case 'digital_arrest':
        return '• আইনি কার্বাই/ডিজিটাল গ্রেফতারের হুমকি — পুলিশ এইভাবে কাজ করে না';
      case 'investment_crypto':
        return '• ক্রিপ্টো/বিনিয়োগে গারান্টিড উচ্চ রিটার্নের আশ্বাস — সত্য হওয়ার জন্য খুব ভালো';
      case 'refund_offer':
        return '• রিফান্ড/ট্যাক্স রিটার্নের প্রস্তাব দিয়ে ব্যাংক বিবরণ চায়';
      default:
        return '• সন্দেহজনক প্যাটার্ন পাওয়া গেছে: $signal';
    }
  }

  static String _translateLabel(String label, String lang) {
    const translations = {
      'safe': {'en': 'Safe', 'hi': 'सुरक्षित', 'te': 'సురక్షిత', 'bn': 'নিরাপদ'},
      'spam': {'en': 'Spam', 'hi': 'स्पैम', 'te': 'స్పామ్', 'bn': 'স্প্যাম'},
      'scam': {'en': 'Scam', 'hi': 'घोटाला', 'te': 'మోసం', 'bn': 'প্রতারণা'},
    };
    return translations[label]?[lang] ?? label;
  }
}

/// Risk signal detector - identifies specific scam patterns in text
class SignalDetector {
  static List<String> detectSignals(String text) {
    final signals = <String>[];
    final lower = text.toLowerCase();

    // UPI patterns
    if (_hasUPIPattern(lower)) signals.add('upi_request');

    // OTP/PIN patterns
    if (_hasOTPPattern(lower)) signals.add('otp_request');

    // KYC/account threat
    if (_hasKYCThreat(lower)) signals.add('kyc_threat');

    // Suspicious URLs
    if (_hasSuspiciousURL(lower)) signals.add('suspicious_url');

    // Impersonation
    if (_hasImpersonation(lower)) signals.add('impersonation');

    // Job offer
    if (_hasJobOffer(lower)) signals.add('job_offer');

    // Loan offer
    if (_hasLoanOffer(lower)) signals.add('loan_offer');

    // Lottery/prize
    if (_hasLottery(lower)) signals.add('lottery_prize');

    // Courier/delivery
    if (_hasCourier(lower)) signals.add('courier_delivery');

    // Digital arrest
    if (_hasDigitalArrest(lower)) signals.add('digital_arrest');

    // Investment/crypto
    if (_hasInvestment(lower)) signals.add('investment_crypto');

    // Refund/tax
    if (_hasRefund(lower)) signals.add('refund_offer');

    return signals;
  }

  static bool _hasUPIPattern(String text) {
    final patterns = [
      RegExp(r'upi\s*[:\-]?\s*\w+@\w+'),
      RegExp(r'approve\s+.*payment'),
      RegExp(r'collect\s+money'),
      RegExp(r'pay\s+now'),
      RegExp(r'send\s+money'),
      RegExp(r'upi\s+id'),
      RegExp(r'vpa\s*[:\-]?\s*\w+'),
      RegExp(r'upi\s+payment'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasOTPPattern(String text) {
    final patterns = [
      RegExp(r'\botp\b'),
      RegExp(r'one.?time.?password'),
      RegExp(r'\bpin\b'),
      RegExp(r'password'),
      RegExp(r'verification.?code'),
      RegExp(r'share.?otp'),
      RegExp(r'send.?otp'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasKYCThreat(String text) {
    final patterns = [
      RegExp(r'kyc'),
      RegExp(r'account.?clos'),
      RegExp(r'block.?account'),
      RegExp(r'freeze.?account'),
      RegExp(r'verify.?account'),
      RegExp(r'update.?kyc'),
      RegExp(r'expired.?kyc'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasSuspiciousURL(String text) {
    final patterns = [
      RegExp(r'bit\.ly'),
      RegExp(r'tinyurl'),
      RegExp(r'short\.io'),
      RegExp(r'click\s+here'),
      RegExp(r'http[s]?://[^\s]+\.(tk|ml|ga|cf|xyz|top|buzz)'),
      RegExp(r'http[s]?://\d+\.\d+\.\d+\.\d+'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasImpersonation(String text) {
    final patterns = [
      RegExp(r'\bbank\b'),
      RegExp(r'\brbi\b'),
      RegExp(r'\bgov\b'),
      RegExp(r'\bgovernment\b'),
      RegExp(r'\bpolice\b'),
      RegExp(r'\bdelivery\b'),
      RegExp(r'\bcourier\b'),
      RegExp(r'\bpostal\b'),
      RegExp(r'\bcustoms\b'),
      RegExp(r'\btax\b'),
      RegExp(r'\bincome.?tax\b'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasJobOffer(String text) {
    final patterns = [
      RegExp(r'job.?offer'),
      RegExp(r'work.?from.?home'),
      RegExp(r'part.?time'),
      RegExp(r'earn.?\d+'),
      RegExp(r'daily.?income'),
      RegExp(r'no.?experience'),
      RegExp(r'immediate.?joining'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasLoanOffer(String text) {
    final patterns = [
      RegExp(r'instant.?loan'),
      RegExp(r'personal.?loan'),
      RegExp(r'no.?credit.?check'),
      RegExp(r'low.?interest'),
      RegExp(r'approved.?loan'),
      RegExp(r'loan.?offer'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasLottery(String text) {
    final patterns = [
      RegExp(r'lottery'),
      RegExp(r'won.?prize'),
      RegExp(r'congratulations'),
      RegExp(r'lucky.?winner'),
      RegExp(r'claim.?prize'),
      RegExp(r'jackpot'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasCourier(String text) {
    final patterns = [
      RegExp(r'delivery'),
      RegExp(r'courier'),
      RegExp(r'parcel'),
      RegExp(r'shipment'),
      RegExp(r'customs.?duty'),
      RegExp(r'pay.?to.?receive'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasDigitalArrest(String text) {
    final patterns = [
      RegExp(r'digital.?arrest'),
      RegExp(r'legal.?action'),
      RegExp(r'police.?case'),
      RegExp(r'court.?notice'),
      RegExp(r'arrest.?warrant'),
      RegExp(r'cyber.?crime'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasInvestment(String text) {
    final patterns = [
      RegExp(r'investment'),
      RegExp(r'crypto'),
      RegExp(r'bitcoin'),
      RegExp(r'guaranteed.?return'),
      RegExp(r'high.?return'),
      RegExp(r'double.?money'),
      RegExp(r'trading.?bot'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }

  static bool _hasRefund(String text) {
    final patterns = [
      RegExp(r'refund'),
      RegExp(r'tax.?return'),
      RegExp(r'cashback'),
      RegExp(r'claim.?refund'),
      RegExp(r'it.?refund'),
    ];
    return patterns.any((p) => p.hasMatch(text));
  }
}