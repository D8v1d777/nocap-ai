library classifier_service;

import 'dart:async';
import 'dart:convert';
import 'dart:math' show exp;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';

import 'tokenizer.dart';

/// Classification result with probabilities in the explicitly declared label order.
class ClassificationResult {
  final String label;
  final double confidence;
  final Map<String, double> probabilities;
  final bool isUncertain;

  ClassificationResult({
    required this.label,
    required this.confidence,
    required this.probabilities,
    required this.isUncertain,
  });

  factory ClassificationResult.fromLogits(
    List<double> logits,
    List<String> labels, {
    double uncertaintyThreshold = 0.6,
  }) {
    if (logits.length != labels.length || labels.length < 2) {
      throw ArgumentError('Logit count must match the non-empty class label list.');
    }
    if (labels.toSet().length != labels.length) {
      throw ArgumentError('Class labels must be unique.');
    }
    if (!uncertaintyThreshold.isFinite ||
        uncertaintyThreshold < 0 ||
        uncertaintyThreshold > 1) {
      throw ArgumentError.value(
        uncertaintyThreshold,
        'uncertaintyThreshold',
        'Must be finite and between 0 and 1.',
      );
    }
    if (logits.any((value) => !value.isFinite)) {
      throw ArgumentError('Logits must all be finite numbers.');
    }

    final maxLogit = logits.reduce((a, b) => a > b ? a : b);
    final expLogits = logits.map((value) => exp(value - maxLogit)).toList();
    final sumExp = expLogits.reduce((a, b) => a + b);
    if (!sumExp.isFinite || sumExp <= 0) {
      throw StateError('Could not normalize model logits.');
    }
    final probs = expLogits.map((value) => value / sumExp).toList();

    final maxProbability = probs.reduce((a, b) => a > b ? a : b);
    final maxIndex = probs.indexOf(maxProbability);
    final probabilities = <String, double>{};
    for (var i = 0; i < labels.length; i++) {
      probabilities[labels[i]] = probs[i];
    }

    return ClassificationResult(
      label: labels[maxIndex],
      confidence: maxProbability,
      probabilities: probabilities,
      isUncertain: maxProbability < uncertaintyThreshold,
    );
  }

  @override
  String toString() =>
      'ClassificationResult(label=' +
      label +
      ', conf=' +
      confidence.toStringAsFixed(3) +
      ', uncertain=' +
      isUncertain.toString() +
      ')';
}

/// ONNX Runtime service. It refuses benchmark/feature-extraction artifacts.
///
/// A model is accepted only when its sidecar metadata declares a real
/// three-class text-classification head and the model and WordPiece vocabulary
/// SHA-256 digests match the packaged bytes.
class ClassifierService {
  static const List<String> _labels = ['safe', 'spam', 'scam'];
  static const String _defaultModelAsset = 'assets/models/scam-classifier.onnx';
  static const String _defaultMetadataAsset =
      'assets/models/scam-classifier-metadata.json';
  static const String _defaultVocabAsset = 'assets/tokenizer/vocab.txt';
  static const int _defaultMaxLength = 512;

  OrtSession? _session;
  OrtSessionOptions? _sessionOptions;
  OrtRunOptions? _runOptions;
  BPETokenizer? _tokenizer;
  bool _initialized = false;
  String? _error;
  int _maxLength = _defaultMaxLength;

  /// Pure metadata validation exposed for regression tests.
  static void validateMetadata(
    Map<String, dynamic> metadata, {
    required int maxLength,
  }) {
    if (metadata['task'] != 'text-classification' ||
        metadata['classification_head'] != true) {
      throw StateError(
        'Unsupported ONNX artifact: a trained text-classification head is required. '
        'Feature-extraction benchmark models cannot generate scam verdicts.',
      );
    }

    final labels = (metadata['labels'] as List?)
        ?.map((value) => value.toString())
        .toList();
    if (labels == null ||
        labels.length != _labels.length ||
        !_sameStrings(labels, _labels)) {
      throw StateError('Classifier metadata must declare labels in this exact order: $_labels.');
    }

    final inputNames = (metadata['input_names'] as List?)
        ?.map((value) => value.toString())
        .toSet();
    if (inputNames == null ||
        inputNames.length != 2 ||
        !inputNames.contains('input_ids') ||
        !inputNames.contains('attention_mask')) {
      throw StateError(
        'Classifier ONNX inputs must be exactly input_ids and attention_mask.',
      );
    }

    final outputNames = (metadata['output_names'] as List?)
        ?.map((value) => value.toString())
        .toList();
    if (outputNames == null ||
        outputNames.length != 1 ||
        outputNames.single != 'logits') {
      throw StateError('Classifier ONNX must expose one output named logits.');
    }

    final outputShape = (metadata['output_shape'] as List?)
        ?.map((value) => value is num ? value.toInt() : -1)
        .toList();
    if (outputShape == null ||
        outputShape.length != 2 ||
        outputShape[0] != 1 ||
        outputShape[1] != _labels.length) {
      throw StateError('Classifier output shape must be [1, 3].');
    }

    if (metadata['tokenizer_type'] != 'bert-wordpiece' ||
        metadata['tokenizer_do_lower_case'] != false ||
        metadata['max_length'] != maxLength) {
      throw StateError(
        'Classifier metadata must match the cased WordPiece tokenizer and max length.',
      );
    }

    final modelHash = metadata['sha256'];
    final vocabHash = metadata['tokenizer_vocab_sha256'];
    if (!_isSha256(modelHash) || !_isSha256(vocabHash)) {
      throw StateError('Classifier metadata must contain valid model and vocabulary SHA-256 digests.');
    }
  }

  static bool _sameStrings(List<String> first, List<String> second) {
    if (first.length != second.length) return false;
    for (var i = 0; i < first.length; i++) {
      if (first[i] != second[i]) return false;
    }
    return true;
  }

  static bool _isSha256(dynamic value) =>
      value is String && RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(value);

  Future<bool> initialize({
    String modelAsset = _defaultModelAsset,
    String metadataAsset = _defaultMetadataAsset,
    String vocabAsset = _defaultVocabAsset,
    int maxLength = _defaultMaxLength,
  }) async {
    if (_initialized) return true;
    await _releaseResources();

    try {
      final metadataText = await rootBundle.loadString(metadataAsset);
      final decoded = jsonDecode(metadataText);
      if (decoded is! Map) {
        throw FormatException('Classifier metadata must be a JSON object.');
      }
      final metadata = Map<String, dynamic>.from(decoded);
      validateMetadata(metadata, maxLength: maxLength);

      final modelData = await rootBundle.load(modelAsset);
      final modelBytes = modelData.buffer.asUint8List(
        modelData.offsetInBytes,
        modelData.lengthInBytes,
      );
      final modelDigest = sha256.convert(modelBytes).toString();
      if (modelDigest != metadata['sha256']) {
        throw StateError('Classifier model SHA-256 does not match its metadata.');
      }

      final vocabData = await rootBundle.load(vocabAsset);
      final vocabBytes = vocabData.buffer.asUint8List(
        vocabData.offsetInBytes,
        vocabData.lengthInBytes,
      );
      final vocabDigest = sha256.convert(vocabBytes).toString();
      if (vocabDigest != metadata['tokenizer_vocab_sha256']) {
        throw StateError('Tokenizer vocabulary SHA-256 does not match classifier metadata.');
      }

      final vocabText = utf8.decode(vocabBytes);
      _tokenizer = BPETokenizer.fromVocabText(
        vocabText,
        maxLength: maxLength,
        doLowerCase: false,
      );
      if (metadata['vocab_size'] != _tokenizer!.vocabSize) {
        throw StateError(
          'Tokenizer vocabulary size does not match classifier metadata.',
        );
      }

      OrtEnv.instance.init();
      _sessionOptions = OrtSessionOptions();
      _session = OrtSession.fromBuffer(modelBytes, _sessionOptions!);
      _runOptions = OrtRunOptions();
      _maxLength = maxLength;
      _initialized = true;
      _error = null;
      return true;
    } catch (error) {
      _error = error.toString();
      _initialized = false;
      await _releaseResources();
      return false;
    }
  }

  Future<ClassificationResult> classify(String text) async {
    if (!_initialized ||
        _session == null ||
        _tokenizer == null ||
        _runOptions == null) {
      throw StateError('Classifier not initialized: $_error');
    }

    OrtValueTensor? inputIdsTensor;
    OrtValueTensor? attentionMaskTensor;
    List<dynamic>? outputs;

    try {
      final tokenized = _tokenizer!.tokenize(text);
      if (tokenized.inputIds.length != _maxLength ||
          tokenized.attentionMask.length != _maxLength) {
        throw StateError('Tokenizer output does not match the model sequence length.');
      }

      inputIdsTensor = OrtValueTensor.createTensorWithDataList(
        tokenized.inputIds,
        [1, tokenized.inputIds.length],
      );
      attentionMaskTensor = OrtValueTensor.createTensorWithDataList(
        tokenized.attentionMask,
        [1, tokenized.attentionMask.length],
      );

      outputs = await _session!.runAsync(_runOptions!, {
        'input_ids': inputIdsTensor,
        'attention_mask': attentionMaskTensor,
      });

      if (outputs == null || outputs.length != 1 || outputs.first == null) {
        throw StateError('Classifier must return exactly one logits tensor.');
      }

      final logits = _flattenNumeric(outputs.first.value);
      if (logits.length != _labels.length) {
        throw StateError(
          'Classifier returned ' +
          logits.length.toString() +
          ' values; exactly 3 logits are required.',
        );
      }
      return ClassificationResult.fromLogits(logits, _labels);
    } catch (error) {
      throw StateError('Classification failed: $error');
    } finally {
      if (outputs != null) {
        for (final output in outputs) {
          output?.release();
        }
      }
      inputIdsTensor?.release();
      attentionMaskTensor?.release();
    }
  }

  static List<double> _flattenNumeric(dynamic value) {
    if (value is Float32List || value is Float64List) {
      return (value as List)
          .map((item) => (item as num).toDouble())
          .toList();
    }
    if (value is num) return [value.toDouble()];
    if (value is List) {
      final result = <double>[];
      for (final item in value) {
        result.addAll(_flattenNumeric(item));
      }
      return result;
    }
    throw StateError('Unsupported ONNX logits tensor value type: ' + value.runtimeType.toString() + '.');
  }

  Future<List<ClassificationResult>> classifyBatch(List<String> texts) async {
    if (!_initialized) {
      throw StateError('Classifier not initialized: $_error');
    }
    final results = <ClassificationResult>[];
    for (final text in texts) {
      results.add(await classify(text));
    }
    return results;
  }

  bool get isInitialized => _initialized;
  String? get initializationError => _error;

  Future<void> _releaseResources() async {
    _runOptions?.release();
    _session?.release();
    _sessionOptions?.release();
    _runOptions = null;
    _session = null;
    _sessionOptions = null;
    _tokenizer = null;
    _initialized = false;
  }

  Future<void> dispose() async {
    await _releaseResources();
  }
}
