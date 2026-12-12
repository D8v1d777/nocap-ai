import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:nocap_ai/classifier_service.dart';
import 'package:nocap_ai/tokenizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('WordPiece tokenizer', () {
    final vocab = <String, int>{
      '[PAD]': 0,
      '[UNK]': 1,
      '[CLS]': 2,
      '[SEP]': 3,
      '[MASK]': 4,
      'Hello': 5,
      'world': 6,
      '!': 7,
      'un': 8,
      '##aff': 9,
      '##able': 10,
      'नमस्ते': 11,
      'తెలుగు': 12,
      'বাংলা': 13,
      'hello': 14,
    };

    test('adds special tokens and constructs the attention mask', () {
      final tokenizer = BPETokenizer.fromMaps(vocab: vocab, maxLength: 8);
      final result = tokenizer.tokenize('Hello world!');

      expect(result.inputIds, [2, 5, 6, 7, 3, 0, 0, 0]);
      expect(result.attentionMask, [1, 1, 1, 1, 1, 0, 0, 0]);
      expect(result.tokens, ['[CLS]', 'Hello', 'world', '!', '[SEP]']);
    });

    test('uses greedy longest-match-first continuation pieces', () {
      final tokenizer = BPETokenizer.fromMaps(vocab: vocab, maxLength: 8);
      final result = tokenizer.tokenize('unaffable');
      expect(result.inputIds, [2, 8, 9, 10, 3, 0, 0, 0]);
    });

    test('returns one UNK when any continuation cannot be represented', () {
      final tokenizer = BPETokenizer.fromMaps(vocab: vocab, maxLength: 8);
      final result = tokenizer.tokenize('unavailable');
      expect(result.inputIds, [2, 1, 3, 0, 0, 0, 0, 0]);
    });

    test('preserves case for the multilingual cased model', () {
      final tokenizer = BPETokenizer.fromMaps(vocab: vocab, maxLength: 8);
      final result = tokenizer.tokenize('Hello hello');
      expect(result.inputIds, [2, 5, 14, 3, 0, 0, 0, 0]);
    });

    test('handles Hindi, Telugu and Bengali tokens', () {
      final tokenizer = BPETokenizer.fromMaps(vocab: vocab, maxLength: 8);
      final result = tokenizer.tokenize('नमस्ते తెలుగు বাংলা');
      expect(result.inputIds, [2, 11, 12, 13, 3, 0, 0, 0]);
    });

    test('truncates content while reserving CLS and SEP', () {
      final tokenizer = BPETokenizer.fromMaps(vocab: vocab, maxLength: 5);
      final result = tokenizer.tokenize('Hello world Hello world Hello');
      expect(result.inputIds.length, 5);
      expect(result.sequenceLength, 5);
      expect(result.inputIds.last, 3);
    });

    test(
      'matches Hugging Face-generated multilingual reference fixtures',
      () async {
      final fixtureText = await rootBundle.loadString(
        'assets/tokenizer/tokenizer_parity_fixtures.json',
      );
      final fixtures = jsonDecode(fixtureText) as Map<String, dynamic>;
      final tokenizer = await BPETokenizer.fromAssets();

      expect(tokenizer.vocabSize, fixtures['vocab_size']);
      for (final value in fixtures['cases'] as List) {
        final item = value as Map<String, dynamic>;
        final text = item['text'] as String;
        final result = tokenizer.tokenize(text);

        expect(
          result.inputIds,
          (item['input_ids'] as List).cast<int>(),
          reason: 'Token IDs differ from Hugging Face reference for: $text',
        );
        expect(
          result.attentionMask,
          (item['attention_mask'] as List).cast<int>(),
          reason: 'Attention mask differs from Hugging Face reference for: $text',
        );
      }
      },
      skip: !File('assets/tokenizer/tokenizer_parity_fixtures.json').existsSync()
          ? 'Run scripts/make_model.py to generate the pinned tokenizer parity fixture.'
          : false,
    );
  });

  group('Classifier model contract', () {
    Map<String, dynamic> validMetadata() => {
          'task': 'text-classification',
          'classification_head': true,
          'labels': ['safe', 'spam', 'scam'],
          'input_names': ['input_ids', 'attention_mask'],
          'output_names': ['logits'],
          'output_shape': [1, 3],
          'tokenizer_type': 'bert-wordpiece',
          'tokenizer_do_lower_case': false,
          'max_length': 512,
          'sha256': List.filled(64, 'a').join(),
          'tokenizer_vocab_sha256': List.filled(64, 'b').join(),
        };

    test('accepts a complete compatible classifier contract', () {
      ClassifierService.validateMetadata(validMetadata(), maxLength: 512);
    });

    test('rejects the feature-extraction benchmark artifact', () {
      final metadata = validMetadata()
        ..['task'] = 'feature-extraction'
        ..['classification_head'] = false;
      expect(
        () => ClassifierService.validateMetadata(metadata, maxLength: 512),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects embedding-shaped output rather than three class logits', () {
      final metadata = validMetadata()..['output_shape'] = [1, 768];
      expect(
        () => ClassifierService.validateMetadata(metadata, maxLength: 512),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects labels in a different order', () {
      final metadata = validMetadata()..['labels'] = ['scam', 'spam', 'safe'];
      expect(
        () => ClassifierService.validateMetadata(metadata, maxLength: 512),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects a classifier with invalid digest metadata', () {
      final metadata = validMetadata()..['sha256'] = 'not-a-digest';
      expect(
        () => ClassifierService.validateMetadata(metadata, maxLength: 512),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects a logits count that does not match the labels', () {
      expect(
        () => ClassificationResult.fromLogits(
          [1.0, 2.0],
          ['safe', 'spam', 'scam'],
        ),
        throwsArgumentError,
      );
    });
  });
}
