library calibration;

import 'dart:math' show log, exp;

import 'classifier_service.dart';

/// Temperature scaling calibration for classifier outputs
/// Based on "On Calibration of Modern Neural Networks" (Guo et al., 2017)
class TemperatureScaling {
  final double _temperature;
  final List<double> _classBiases; // Optional per-class bias correction

  TemperatureScaling._(this._temperature, [this._classBiases = const []]);

  /// Create from validation set calibration (temperature found via optimization)
  factory TemperatureScaling.fromValidation({
    required double temperature,
    List<double> classBiases = const [],
  }) {
    return TemperatureScaling._(temperature, classBiases);
  }

  /// Create uncalibrated (identity) calibration
  factory TemperatureScaling.identity() {
    return TemperatureScaling._(1.0, []);
  }

  /// Apply temperature scaling to logits
  List<double> calibrate(List<double> logits) {
    if (_temperature == 1.0 && _classBiases.isEmpty) {
      return logits; // No calibration needed
    }

    final calibrated = <double>[];
    for (int i = 0; i < logits.length; i++) {
      double val = logits[i] / _temperature;
      if (i < _classBiases.length) {
        val += _classBiases[i];
      }
      calibrated.add(val);
    }
    return calibrated;
  }

  /// Apply calibration to probabilities (post-softmax)
  Map<String, double> calibrateProbabilities(
    Map<String, double> probs,
    List<String> labelOrder,
  ) {
    if (_temperature == 1.0 && _classBiases.isEmpty) {
      return probs;
    }

    // Convert probs back to logits, calibrate, then re-softmax
    final logits = labelOrder.map((l) => log(probs[l]! + 1e-10)).toList();
    final calibratedLogits = calibrate(logits);

    // Softmax
    final maxLogit = calibratedLogits.reduce((a, b) => a > b ? a : b);
    final expLogits = calibratedLogits.map((l) => exp(l - maxLogit)).toList();
    final sumExp = expLogits.reduce((a, b) => a + b);

    final result = <String, double>{};
    for (int i = 0; i < labelOrder.length; i++) {
      result[labelOrder[i]] = expLogits[i] / sumExp;
    }
    return result;
  }

  double get temperature => _temperature;
  List<double> get classBiases => _classBiases;

  @override
  String toString() => 'TemperatureScaling(temp=$_temperature, biases=$_classBiases)';
}

/// Isotonic regression calibration (more flexible but needs more data)
class IsotonicCalibration {
  final List<double> _boundaries;
  final List<double> _values;

  IsotonicCalibration._(this._boundaries, this._values);

  factory IsotonicCalibration.fromValidation(
    List<double> predictedProbs,
    List<int> trueLabels,
    int numClasses,
  ) {
    // Simplified: fit per-class isotonic regression
    // In practice, use a proper isotonic regression implementation
    final boundaries = <double>[];
    final values = <double>[];

    // Placeholder: identity mapping
    for (int i = 0; i <= 10; i++) {
      boundaries.add(i / 10.0);
      values.add(i / 10.0);
    }

    return IsotonicCalibration._(boundaries, values);
  }

  double calibrate(double prob) {
    // Linear interpolation between boundaries
    for (int i = 0; i < _boundaries.length - 1; i++) {
      if (prob >= _boundaries[i] && prob <= _boundaries[i + 1]) {
        final t = (prob - _boundaries[i]) / (_boundaries[i + 1] - _boundaries[i]);
        return _values[i] + t * (_values[i + 1] - _values[i]);
      }
    }
    return prob.clamp(0.0, 1.0);
  }
}

/// Calibration manager - selects and applies calibration
class CalibrationManager {
  final TemperatureScaling _tempScaling;
  // Reserved for future per-class isotonic calibration
  final Map<String, IsotonicCalibration> _isotonicCalibrators = {};

  CalibrationManager._(this._tempScaling, this._isotonicCalibrators);

  factory CalibrationManager.fromPhase2Results({
    required double temperature,
    List<double> classBiases = const [],
    Map<String, List<double>>? isotonicData,
  }) {
    final tempScaling = TemperatureScaling.fromValidation(
      temperature: temperature,
      classBiases: classBiases,
    );

    final isotonic = <String, IsotonicCalibration>{};
    if (isotonicData != null) {
      isotonicData.forEach((label, data) {
        // Would need proper isotonic fitting
        isotonic[label] = IsotonicCalibration.fromValidation([], [], 1);
      });
    }

    return CalibrationManager._(tempScaling, isotonic);
  }

  factory CalibrationManager.identity() {
    return CalibrationManager._(
      TemperatureScaling.identity(),
      {},
    );
  }

  /// Apply calibration to classification result
  ClassificationResult apply(ClassificationResult result) {
    // Apply temperature scaling to probabilities
    final calibratedProbs = _tempScaling.calibrateProbabilities(
      result.probabilities,
      ['safe', 'spam', 'scam'],
    );

    // Find new max
    final maxEntry = calibratedProbs.entries.reduce(
      (a, b) => a.value > b.value ? a : b,
    );

    return ClassificationResult(
      label: maxEntry.key,
      confidence: maxEntry.value,
      probabilities: calibratedProbs,
      isUncertain: maxEntry.value < 0.6, // Default threshold
    );
  }

  TemperatureScaling get temperatureScaling => _tempScaling;
}

/// Expected Calibration Error (ECE) computation
double computeECE(
  List<Map<String, double>> predictedProbs,
  List<String> trueLabels,
  int numBins,
) {
  final binCounts = List<int>.filled(numBins, 0);
  final binConfidences = List<double>.filled(numBins, 0.0);
  final binAccuracies = List<double>.filled(numBins, 0.0);

  for (int i = 0; i < predictedProbs.length; i++) {
    final probs = predictedProbs[i];
    final trueLabel = trueLabels[i];

    // Get predicted class and confidence
    final maxEntry = probs.entries.reduce((a, b) => a.value > b.value ? a : b);
    final confidence = maxEntry.value;
    final predictedLabel = maxEntry.key;

    // Bin index
    final binIndex = (confidence * numBins).clamp(0, numBins - 1).toInt();

    binCounts[binIndex]++;
    binConfidences[binIndex] += confidence;
    binAccuracies[binIndex] += (predictedLabel == trueLabel) ? 1.0 : 0.0;
  }

  double ece = 0.0;
  final total = predictedProbs.length;

  for (int b = 0; b < numBins; b++) {
    if (binCounts[b] > 0) {
      final avgConfidence = binConfidences[b] / binCounts[b];
      final avgAccuracy = binAccuracies[b] / binCounts[b];
      ece += (binCounts[b] / total) * (avgConfidence - avgAccuracy).abs();
    }
  }

  return ece;
}