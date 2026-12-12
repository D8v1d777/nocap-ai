library input_pipeline_test;

import 'package:flutter_test/flutter_test.dart';
import 'package:nocap_ai/input_pipeline.dart';

void main() {
  group('ProcessedInput', () {
    test('toString includes source, language, and length', () {
      final input = ProcessedInput(
        text: 'Test message',
        source: InputSource.paste,
        detectedLanguage: 'en',
        originalText: 'Original',
      );
      expect(input.toString(), contains('paste'));
      expect(input.toString(), contains('en'));
      expect(input.toString(), contains('12'));
    });

    test('equality works correctly', () {
      final input1 = ProcessedInput(
        text: 'Test',
        source: InputSource.share,
        detectedLanguage: 'hi',
      );
      final input2 = ProcessedInput(
        text: 'Test',
        source: InputSource.share,
        detectedLanguage: 'hi',
      );
      expect(input1, equals(input2));
    });
  });

  group('InputPipeline._normalizeText', () {
    test('trims whitespace', () {
      expect(InputPipeline._normalizeText('  hello  '), equals('hello'));
    });

    test('collapses multiple whitespace', () {
      expect(InputPipeline._normalizeText('hello   world'), equals('hello world'));
      expect(InputPipeline._normalizeText('hello\n\tworld'), equals('hello world'));
    });

    test('removes control characters', () {
      expect(InputPipeline._normalizeText('hello\u0000world'), equals('helloworld'));
      expect(InputPipeline._normalizeText('test\u007Fstring'), equals('teststring'));
    });

    test('handles empty string', () {
      expect(InputPipeline._normalizeText(''), equals(''));
    });

    test('preserves normal text', () {
      expect(InputPipeline._normalizeText('Hello world!'), equals('Hello world!'));
    });
  });

  group('InputPipeline._detectLanguage', () {
    test('returns en for empty text', () {
      expect(InputPipeline._detectLanguage(''), equals('en'));
    });

    test('detects English (Latin script)', () {
      expect(InputPipeline._detectLanguage('Hello world'), equals('en'));
      expect(InputPipeline._detectLanguage('This is a test message'), equals('en'));
    });

    test('detects Hindi (Devanagari script)', () {
      expect(InputPipeline._detectLanguage('नमस्ते दुनिया'), equals('hi'));
      expect(InputPipeline._detectLanguage('यह एक परीक्षण है'), equals('hi'));
    });

    test('detects Telugu script', () {
      expect(InputPipeline._detectLanguage('హలో వర్లు'), equals('te'));
    });

    test('detects Bengali script', () {
      expect(InputPipeline._detectLanguage('হ্যালো ওয়ার্ল্ড'), equals('bn'));
    });

    test('handles mixed scripts - prefers dominant', () {
      // Mostly English with some Hindi
      expect(InputPipeline._detectLanguage('Hello नमस्ते world'), equals('en'));
      // Mostly Hindi with some English
      expect(InputPipeline._detectLanguage('नमस्ते hello दुनिया'), equals('hi'));
    });

    test('handles code-mixed text', () {
      // Hinglish - mostly Latin script
      expect(InputPipeline._detectLanguage('Aap kaise ho?'), equals('en'));
      // Benglish - mostly Latin script
      expect(InputPipeline._detectLanguage('Ami valo achi'), equals('en'));
    });
  });

  group('InputSource enum', () {
    test('has all three values', () {
      expect(InputSource.values, containsAll([InputSource.paste, InputSource.share, InputSource.screenshot]));
      expect(InputSource.values.length, equals(3));
    });
  });
}