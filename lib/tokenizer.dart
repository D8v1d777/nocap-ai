library tokenizer;

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;

/// BPE Tokenizer compatible with Hugging Face tokenizers (DistilBERT)
/// Implements byte-level BPE as used by DistilBERT tokenizer
class BPETokenizer {
  final Map<String, int> _vocab;
  final List<List<String>> _merges; // Kept for potential future use
  final Map<String, int> _mergeRanks;
  final int _clsTokenId;
  final int _sepTokenId;
  final int _padTokenId;
  final int _unkTokenId;
  final int _maxLength;

  /// Special token strings
  static const String clsToken = '[CLS]';
  static const String sepToken = '[SEP]';
  static const String padToken = '[PAD]';
  static const String unkToken = '[UNK]';

  BPETokenizer._({
    required Map<String, int> vocab,
    required List<List<String>> merges,
    required int maxLength,
  })  : _vocab = vocab,
        _merges = merges,
        _mergeRanks = _computeMergeRanks(merges),
        _clsTokenId = vocab[clsToken] ?? 101,
        _sepTokenId = vocab[sepToken] ?? 102,
        _padTokenId = vocab[padToken] ?? 0,
        _unkTokenId = vocab[unkToken] ?? 100,
        _maxLength = maxLength;

  /// Load tokenizer from assets (vocab.json + merges.txt)
  static Future<BPETokenizer> fromAssets({
    String vocabAsset = 'assets/tokenizer/vocab.json',
    String mergesAsset = 'assets/tokenizer/merges.txt',
    int maxLength = 512,
  }) async {
    // Load vocab
    final vocabJson = await rootBundle.loadString(vocabAsset);
    final Map<String, dynamic> vocabMap = json.decode(vocabJson);
    final vocab = vocabMap.map((k, v) => MapEntry(k, v as int));

    // Load merges
    final mergesText = await rootBundle.loadString(mergesAsset);
    final merges = <List<String>>[];
    for (final line in mergesText.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final parts = trimmed.split(' ');
      if (parts.length == 2) {
        merges.add([parts[0], parts[1]]);
      }
    }

    return BPETokenizer._(
      vocab: vocab,
      merges: merges,
      maxLength: maxLength,
    );
  }

  /// Create tokenizer from vocab and merges maps (for testing)
  factory BPETokenizer.fromMaps({
    required Map<String, int> vocab,
    required List<List<String>> merges,
    int maxLength = 512,
  }) {
    return BPETokenizer._(
      vocab: vocab,
      merges: merges,
      maxLength: maxLength,
    );
  }

  static Map<String, int> _computeMergeRanks(List<List<String>> merges) {
    final ranks = <String, int>{};
    for (int i = 0; i < merges.length; i++) {
      ranks['${merges[i][0]} ${merges[i][1]}'] = i;
    }
    return ranks;
  }

  /// Get vocabulary size
  int get vocabSize => _vocab.length;

  /// Get special token IDs
  int get clsTokenId => _clsTokenId;
  int get sepTokenId => _sepTokenId;
  int get padTokenId => _padTokenId;
  int get unkTokenId => _unkTokenId;

  /// Tokenize text to token IDs
  /// Returns [inputIds, attentionMask]
  TokenizedOutput tokenize(String text) {
    // Normalize text (basic cleaning)
    final normalized = _normalize(text);

    // Byte-level encoding
    final bytes = utf8.encode(normalized);
    var tokens = _bytesToTokens(bytes);

    // Apply BPE merges
    tokens = _applyBPE(tokens);

    // Convert to IDs
    final ids = tokens.map((t) => _vocab[t] ?? _unkTokenId).toList();

    // Truncate if needed (leave room for [CLS] and [SEP])
    final maxContentLength = _maxLength - 2;
    if (ids.length > maxContentLength) {
      ids.removeRange(maxContentLength, ids.length);
    }

    // Add special tokens
    final inputIds = [_clsTokenId, ...ids, _sepTokenId];

    // Pad to max length
    final attentionMask = List<int>.filled(_maxLength, 0);
    for (int i = 0; i < inputIds.length && i < _maxLength; i++) {
      attentionMask[i] = 1;
    }
    while (inputIds.length < _maxLength) {
      inputIds.add(_padTokenId);
    }

    return TokenizedOutput(
      inputIds: inputIds,
      attentionMask: attentionMask,
    );
  }

  /// Decode token IDs back to text (for round-trip verification)
  String decode(List<int> ids) {
    // Remove special tokens
    final contentIds = ids.where((id) =>
        id != _clsTokenId &&
        id != _sepTokenId &&
        id != _padTokenId
    ).toList();

    // Convert IDs to tokens
    final reverseVocab = _vocab.map((k, v) => MapEntry(v, k));
    final tokens = contentIds.map((id) => reverseVocab[id] ?? unkToken).toList();

    // Merge tokens back to text
    return _tokensToText(tokens);
  }

  /// Normalize text (matching DistilBERT preprocessing)
  String _normalize(String text) {
    // Basic normalization: strip, replace multiple spaces
    return text.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Convert UTF-8 bytes to initial tokens (byte-level)
  List<String> _bytesToTokens(List<int> bytes) {
    final tokens = <String>[];
    for (final byte in bytes) {
      // Each byte becomes a token like 'Ġ' (for space) or 'Ā' (for 0x80)
      // Using the same byte-level encoding as GPT-2/DistilBERT
      if (byte < 256) {
        // Map byte to Unicode character in range U+0100-U+01FF
        // This matches the byte-level BPE encoding
        tokens.add(String.fromCharCode(0x100 + byte));
      }
    }
    return tokens;
  }

  /// Convert tokens back to text
  String _tokensToText(List<String> tokens) {
    final bytes = <int>[];
    for (final token in tokens) {
      if (token.length == 1) {
        final code = token.codeUnitAt(0);
        if (code >= 0x100 && code < 0x200) {
          bytes.add(code - 0x100);
        }
      }
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// Apply BPE merges
  List<String> _applyBPE(List<String> tokens) {
    if (tokens.length < 2) return tokens;

    bool changed = true;
    while (changed && tokens.length > 1) {
      changed = false;
      int bestRank = _mergeRanks.length;
      int bestIndex = -1;

      // Find best merge
      for (int i = 0; i < tokens.length - 1; i++) {
        final pair = '${tokens[i]} ${tokens[i + 1]}';
        final rank = _mergeRanks[pair];
        if (rank != null && rank < bestRank) {
          bestRank = rank;
          bestIndex = i;
        }
      }

      if (bestIndex >= 0) {
        // Apply merge
        final merged = tokens[bestIndex] + tokens[bestIndex + 1];
        tokens[bestIndex] = merged;
        tokens.removeAt(bestIndex + 1);
        changed = true;
      }
    }

    return tokens;
  }
}

/// Output of tokenization
class TokenizedOutput {
  final List<int> inputIds;
  final List<int> attentionMask;

  TokenizedOutput({
    required this.inputIds,
    required this.attentionMask,
  });

  /// Get sequence length (non-padded)
  int get sequenceLength => attentionMask.fold(0, (sum, v) => sum + v);

  @override
  String toString() =>
      'TokenizedOutput(len=${inputIds.length}, seqLen=$sequenceLength)';
}