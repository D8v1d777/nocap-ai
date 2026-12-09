library classifier_service;

import 'dart:async';
import 'dart:math' show exp;
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';
import 'tokenizer.dart';

/// Classification result with calibrated probabilities
class ClassificationResult {
  final String label; // 'safe', 'spam', 'scam'
  final double confidence;
  final Map<String, double> probabilities; // label -> probability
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
    // Softmax
    final maxLogit = logits.reduce((a, b) => a > b ? a : b);
    final expLogits = logits.map((l) => exp(l - maxLogit)).toList();
    final sumExp = expLogits.reduce((a, b) => a + b);
    final probs = expLogits.map((e) => e / sumExp).toList();

    final maxProb = probs.reduce((a, b) => a > b ? a : b);
    final maxIndex = probs.indexOf(maxProb);

    final probabilities = <String, double>{};
    for (int i = 0; i < labels.length; i++) {
      probabilities[labels[i]] = probs[i];
    }

    return ClassificationResult(
      label: labels[maxIndex],
      confidence: maxProb,
      probabilities: probabilities,
      isUncertain: maxProb < uncertaintyThreshold,
    );
  }

  @override
  String toString() =>
      'ClassificationResult(label=$label, conf=${confidence.toStringAsFixed(3)}, uncertain=$isUncertain)';
}

/// ONNX Runtime classifier service
class ClassifierService {
  static const List<String> _labels = ['safe', 'spam', 'scam'];
  static const String _modelAsset = 'assets/models/model.onnx';
  static const int _defaultMaxLength = 512;

  OrtSession? _session;
  OrtSessionOptions? _sessionOptions;
  OrtRunOptions? _runOptions;
  BPETokenizer? _tokenizer;
  bool _initialized = false;
  String? _error;

  /// Initialize the classifier (load model + tokenizer)
  Future<bool> initialize({
    String modelAsset = _modelAsset,
    String vocabAsset = 'assets/tokenizer/vocab.json',
    String mergesAsset = 'assets/tokenizer/merges.txt',
    int maxLength = _defaultMaxLength,
  }) async {
    if (_initialized) return true;

    try {
      // Load tokenizer
      _tokenizer = await BPETokenizer.fromAssets(
        vocabAsset: vocabAsset,
        mergesAsset: mergesAsset,
        maxLength: maxLength,
      );

      // Load model
      final modelBytes = await rootBundle.load(modelAsset);
      final modelData = modelBytes.buffer.asUint8List(
        modelBytes.offsetInBytes,
        modelBytes.lengthInBytes,
      );

      OrtEnv.instance.init();
      _sessionOptions = OrtSessionOptions();
      // Use CPU execution provider - disable model bytes config for compatibility
      // _sessionOptions?.addConfigEntry('session.use_ort_model_bytes', '1');

      _session = OrtSession.fromBuffer(modelData, _sessionOptions!);
      _runOptions = OrtRunOptions();

      _initialized = true;
      _error = null;
      return true;
    } catch (e) {
      _error = e.toString();
      _initialized = false;
      return false;
    }
  }

  /// Classify a text message
  Future<ClassificationResult> classify(String text) async {
    if (!_initialized || _session == null || _tokenizer == null) {
      throw StateError('Classifier not initialized: $_error');
    }

    try {
      // Tokenize
      final tokenized = _tokenizer!.tokenize(text);

      // Create input tensors
      final inputIdsTensor = OrtValueTensor.createTensorWithDataList(
        tokenized.inputIds,
        [1, tokenized.inputIds.length],
      );
      final attentionMaskTensor = OrtValueTensor.createTensorWithDataList(
        tokenized.attentionMask,
        [1, tokenized.attentionMask.length],
      );

      final inputs = {
        'input_ids': inputIdsTensor,
        'attention_mask': attentionMaskTensor,
      };

      // Run inference
      final outputs = await _session!.runAsync(_runOptions!, inputs);

      // Extract logits
      List<double> logits = [];
      if (outputs != null && outputs.isNotEmpty) {
        final output = outputs.first;
        if (output != null) {
          final outputValue = output.value;
          // output.value returns the tensor data directly (List<double>, Float32List, etc.)
          if (outputValue is Float32List) {
            logits = outputValue.cast<double>().toList();
          } else if (outputValue is List) {
            logits = outputValue.cast<double>().toList();
          } else if (outputValue is OrtValueTensor) {
            // Fallback: OrtValueTensor may have data accessible via toList or similar
            // Try to access as list
            try {
              final data = outputValue.toList();
              if (data is List) {
                logits = data.cast<double>().toList();
              }
            } catch (_) {
              // Ignore and try other approaches
            }
          }
        }
      }

      // Release output tensors
      if (outputs != null) {
        for (final output in outputs) {
          output?.release();
        }
      }
      inputIdsTensor.release();
      attentionMaskTensor.release();

      // Apply calibration and get result
      return ClassificationResult.fromLogits(logits, _labels);
    } catch (e) {
      throw StateError('Classification failed: $e');
    }
  }

  /// Classify multiple texts in batch
  Future<List<ClassificationResult>> classifyBatch(List<String> texts) async {
    if (!_initialized || _session == null || _tokenizer == null) {
      throw StateError('Classifier not initialized: $_error');
    }

    final results = <ClassificationResult>[];
    for (final text in texts) {
      results.add(await classify(text));
    }
    return results;
  }

  /// Get initialization status
  bool get isInitialized => _initialized;
  String? get initializationError => _error;

  /// Release resources
  Future<void> dispose() async {
    _runOptions?.release();
    _session?.release();
    _sessionOptions?.release();
    // OrtEnv.instance.release(); // Don't release env as it may be used elsewhere
    _initialized = false;
  }
}