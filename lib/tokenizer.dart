library tokenizer;

import 'package:flutter/services.dart' show rootBundle;

/// WordPiece tokenizer for the cased multilingual DistilBERT vocabulary.
/// The vocabulary is exported by Hugging Face as vocab.txt. This intentionally
/// does not implement byte-level BPE: that algorithm is incompatible with the
/// DistilBERT multilingual cased checkpoint used by this project.
class BPETokenizer {
  final Map<String, int> _vocab;
  final Map<int, String> _reverseVocab;
  final int _clsTokenId;
  final int _sepTokenId;
  final int _padTokenId;
  final int _unkTokenId;
  final int _maxLength;
  final bool _doLowerCase;

  static const String clsToken = '[CLS]';
  static const String sepToken = '[SEP]';
  static const String padToken = '[PAD]';
  static const String unkToken = '[UNK]';

  BPETokenizer._({
    required Map<String, int> vocab,
    required int maxLength,
    required bool doLowerCase,
  })  : _vocab = Map.unmodifiable(vocab),
        _reverseVocab = Map.unmodifiable({
          for (final entry in vocab.entries) entry.value: entry.key,
        }),
        _clsTokenId = _requiredTokenId(vocab, clsToken),
        _sepTokenId = _requiredTokenId(vocab, sepToken),
        _padTokenId = _requiredTokenId(vocab, padToken),
        _unkTokenId = _requiredTokenId(vocab, unkToken),
        _maxLength = maxLength,
        _doLowerCase = doLowerCase {
    if (maxLength < 2) {
      throw ArgumentError.value(maxLength, 'maxLength', 'Must be at least 2.');
    }
    if (vocab.isEmpty || vocab.values.toSet().length != vocab.length) {
      throw ArgumentError('Vocabulary must be non-empty and token IDs unique.');
    }
  }

  static int _requiredTokenId(Map<String, int> vocab, String token) {
    final id = vocab[token];
    if (id == null) {
      throw FormatException('Tokenizer vocabulary is missing $token.');
    }
    return id;
  }

  /// Load the exact vocab.txt produced by AutoTokenizer.save_pretrained().
  static Future<BPETokenizer> fromAssets({
    String vocabAsset = 'assets/tokenizer/vocab.txt',
    int maxLength = 512,
    bool doLowerCase = false,
  }) async {
    final text = await rootBundle.loadString(vocabAsset);
    return BPETokenizer.fromVocabText(
      text,
      maxLength: maxLength,
      doLowerCase: doLowerCase,
    );
  }

  /// Construct from the line-ordered WordPiece vocabulary.
  factory BPETokenizer.fromVocabText(
    String vocabText, {
    int maxLength = 512,
    bool doLowerCase = false,
  }) {
    final vocab = <String, int>{};
    final lines = vocabText.split('\n');
    for (var i = 0; i < lines.length; i++) {
      var token = lines[i];
      if (token.endsWith('\r')) token = token.substring(0, token.length - 1);
      if (token.isEmpty) continue;
      if (vocab.containsKey(token)) {
        throw FormatException('Duplicate token in vocab.txt: $token');
      }
      vocab[token] = i;
    }
    return BPETokenizer._(
      vocab: vocab,
      maxLength: maxLength,
      doLowerCase: doLowerCase,
    );
  }

  /// Construct from a token-to-ID map, primarily for deterministic tests.
  factory BPETokenizer.fromMaps({
    required Map<String, int> vocab,
    List<List<String>>? merges,
    int maxLength = 512,
    bool doLowerCase = false,
  }) {
    // The optional parameter preserves source compatibility with the former
    // byte-BPE constructor. Merge tables are intentionally not used by WordPiece.
    if (merges != null) {
      // Intentionally ignored: DistilBERT multilingual uses WordPiece.
    }
    return BPETokenizer._(
      vocab: vocab,
      maxLength: maxLength,
      doLowerCase: doLowerCase,
    );
  }

  int get vocabSize => _vocab.length;
  int get clsTokenId => _clsTokenId;
  int get sepTokenId => _sepTokenId;
  int get padTokenId => _padTokenId;
  int get unkTokenId => _unkTokenId;
  int get maxLength => _maxLength;
  bool get doLowerCase => _doLowerCase;

  TokenizedOutput tokenize(String text) {
    final basicTokens = _basicTokenize(text);
    final wordPieces = <String>[];

    for (final token in basicTokens) {
      if (_isSpecialToken(token) && _vocab.containsKey(token)) {
        wordPieces.add(token);
      } else {
        wordPieces.addAll(_wordPieceTokenize(token));
      }
    }

    final contentPieces = wordPieces.take(_maxLength - 2).toList();
    final contentIds = contentPieces
        .map((token) => _vocab[token] ?? _unkTokenId)
        .toList(growable: false);

    final inputIds = <int>[
      _clsTokenId,
      ...contentIds,
      _sepTokenId,
    ];
    final sequenceLength = inputIds.length;
    while (inputIds.length < _maxLength) {
      inputIds.add(_padTokenId);
    }

    final attentionMask = List<int>.generate(
      _maxLength,
      (index) => index < sequenceLength ? 1 : 0,
      growable: false,
    );

    return TokenizedOutput(
      inputIds: inputIds,
      attentionMask: attentionMask,
      tokens: <String>[clsToken, ...contentPieces, sepToken],
    );
  }

  /// Greedy longest-match-first WordPiece segmentation.
  /// If any part cannot be represented, the whole token becomes [UNK].
  List<String> _wordPieceTokenize(String token) {
    if (_vocab.containsKey(token)) return [token];

    final characters = token.runes.toList(growable: false);
    if (characters.isEmpty || characters.length > 100) return [unkToken];

    final pieces = <String>[];
    var start = 0;

    while (start < characters.length) {
      var end = characters.length;
      String? matched;

      while (start < end) {
        final fragment = String.fromCharCodes(characters.sublist(start, end));
        final candidate = start == 0 ? fragment : '##$fragment';
        if (_vocab.containsKey(candidate)) {
          matched = candidate;
          break;
        }
        end--;
      }

      if (matched == null) return [unkToken];
      pieces.add(matched);
      start = end;
    }

    return pieces;
  }

  List<String> _basicTokenize(String input) {
    final cleaned = _cleanText(input);
    final tokens = <String>[];
    final current = StringBuffer();

    void flush() {
      if (current.isEmpty) return;
      var token = current.toString();
      current.clear();
      if (_doLowerCase) token = token.toLowerCase();
      if (token.isNotEmpty) tokens.add(token);
    }

    for (final codePoint in cleaned.runes) {
      if (_isWhitespace(codePoint)) {
        flush();
      } else if (_isChineseCharacter(codePoint)) {
        flush();
        var token = String.fromCharCode(codePoint);
        if (_doLowerCase) token = token.toLowerCase();
        tokens.add(token);
      } else if (_isPunctuation(codePoint)) {
        flush();
        var token = String.fromCharCode(codePoint);
        if (_doLowerCase) token = token.toLowerCase();
        tokens.add(token);
      } else {
        current.writeCharCode(codePoint);
      }
    }
    flush();
    return tokens;
  }

  String _cleanText(String input) {
    final output = StringBuffer();
    for (final codePoint in input.runes) {
      if (codePoint == 0 || codePoint == 0xFFFD || _isControl(codePoint)) {
        continue;
      }
      if (_isWhitespace(codePoint)) {
        output.write(' ');
      } else {
        output.writeCharCode(codePoint);
      }
    }
    return output.toString().trim();
  }

  bool _isSpecialToken(String token) =>
      token == clsToken ||
      token == sepToken ||
      token == padToken ||
      token == unkToken ||
      token == '[MASK]';

  bool _isWhitespace(int cp) =>
      cp == 0x20 ||
      cp == 0x09 ||
      cp == 0x0A ||
      cp == 0x0B ||
      cp == 0x0C ||
      cp == 0x0D ||
      cp == 0x00A0 ||
      cp == 0x1680 ||
      (cp >= 0x2000 && cp <= 0x200A) ||
      cp == 0x202F ||
      cp == 0x205F ||
      cp == 0x3000;

  bool _isControl(int cp) {
    if (_isWhitespace(cp)) return false;
    return cp < 0x20 ||
        (cp >= 0x7F && cp <= 0x9F) ||
        cp == 0x00AD ||
        cp == 0x200B ||
        (cp >= 0x200E && cp <= 0x200F) ||
        (cp >= 0x202A && cp <= 0x202E) ||
        cp == 0x2060 ||
        (cp >= 0x2066 && cp <= 0x206F) ||
        cp == 0xFEFF;
  }

  bool _isChineseCharacter(int cp) =>
      (cp >= 0x4E00 && cp <= 0x9FFF) ||
      (cp >= 0x3400 && cp <= 0x4DBF) ||
      (cp >= 0x20000 && cp <= 0x2A6DF) ||
      (cp >= 0x2A700 && cp <= 0x2B73F) ||
      (cp >= 0x2B740 && cp <= 0x2B81F) ||
      (cp >= 0x2B820 && cp <= 0x2CEAF) ||
      (cp >= 0xF900 && cp <= 0xFAFF) ||
      (cp >= 0x2F800 && cp <= 0x2FA1F);

  bool _isPunctuation(int cp) {
    if ((cp >= 0x21 && cp <= 0x2F) ||
        (cp >= 0x3A && cp <= 0x40) ||
        (cp >= 0x5B && cp <= 0x60) ||
        (cp >= 0x7B && cp <= 0x7E)) {
      return true;
    }

    const ranges = <List<int>>[
      [0x00A1, 0x00A1], [0x00A7, 0x00A7], [0x00AB, 0x00AB],
      [0x00B6, 0x00B7], [0x00BB, 0x00BB], [0x00BF, 0x00BF],
      [0x037E, 0x037E], [0x0387, 0x0387], [0x055A, 0x055F],
      [0x0589, 0x058A], [0x05BE, 0x05BE], [0x05C0, 0x05C0],
      [0x05C3, 0x05C3], [0x05C6, 0x05C6], [0x05F3, 0x05F4],
      [0x0609, 0x060A], [0x060C, 0x060C], [0x061B, 0x061B],
      [0x061D, 0x061F], [0x066A, 0x066D], [0x06D4, 0x06D4],
      [0x0700, 0x070D], [0x0964, 0x0965], [0x0E4F, 0x0E4F],
      [0x0E5A, 0x0E5B], [0x0F04, 0x0F12], [0x104A, 0x104F],
      [0x10FB, 0x10FB], [0x1360, 0x1368], [0x166D, 0x166E],
      [0x169B, 0x169C], [0x16EB, 0x16ED], [0x1735, 0x1736],
      [0x17D4, 0x17D6], [0x17D8, 0x17DA], [0x1800, 0x180A],
      [0x1944, 0x1945], [0x1A1E, 0x1A1F], [0x1AA0, 0x1AA6],
      [0x1AA8, 0x1AAD], [0x1B5A, 0x1B60], [0x1C3B, 0x1C3F],
      [0x1C7E, 0x1C7F], [0x1CC0, 0x1CC7], [0x2010, 0x2027],
      [0x2030, 0x205E], [0x207D, 0x207E], [0x208D, 0x208E],
      [0x2E00, 0x2E2E], [0x2E30, 0x2E4F], [0x3001, 0x3003],
      [0x3008, 0x3011], [0x3014, 0x301F], [0x3030, 0x3030],
      [0x303D, 0x303D], [0x30A0, 0x30A0], [0xFE10, 0xFE19],
      [0xFE30, 0xFE52], [0xFE54, 0xFE61], [0xFE63, 0xFE63],
      [0xFE68, 0xFE68], [0xFE6A, 0xFE6B], [0xFF01, 0xFF03],
      [0xFF05, 0xFF0A], [0xFF0C, 0xFF0F], [0xFF1A, 0xFF20],
      [0xFF3B, 0xFF40], [0xFF5B, 0xFF65],
    ];
    for (final range in ranges) {
      if (cp >= range[0] && cp <= range[1]) return true;
    }
    return false;
  }

  /// Diagnostic reconstruction; whitespace around punctuation is not exact.
  String decode(List<int> ids) {
    final output = StringBuffer();
    var first = true;
    for (final id in ids) {
      if (id == _clsTokenId || id == _sepTokenId || id == _padTokenId) {
        continue;
      }
      final token = _reverseVocab[id] ?? unkToken;
      if (token.startsWith('##')) {
        output.write(token.substring(2));
      } else {
        if (!first) output.write(' ');
        output.write(token);
      }
      first = false;
    }
    return output.toString();
  }
}

/// Output of tokenization.
class TokenizedOutput {
  final List<int> inputIds;
  final List<int> attentionMask;
  final List<String> tokens;

  TokenizedOutput({
    required this.inputIds,
    required this.attentionMask,
    this.tokens = const [],
  });

  int get sequenceLength => attentionMask.fold(0, (sum, value) => sum + value);

  @override
  String toString() => 'TokenizedOutput(len=' +
      inputIds.length.toString() +
      ', seqLen=' +
      sequenceLength.toString() +
      ')';
}
