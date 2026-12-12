library notification_listener_models_test;

import 'package:flutter_test/flutter_test.dart';
import 'package:nocap_ai/notification_listener.dart';

void main() {
  group('NotificationEvent', () {
    test('fromMap creates event with all fields', () {
      final map = {
        'packageName': 'com.whatsapp',
        'notificationId': 123,
        'postTime': 1000000,
        'title': 'Test Title',
        'text': 'Test text',
        'bigText': 'Test big text',
        'summaryText': 'Test summary',
        'fullText': 'Test Title Test text Test big text Test summary',
        'isAssessable': true,
        'isRedacted': false,
        'isOngoing': false,
        'isGroupSummary': false,
        'category': 'msg',
      };

      final event = NotificationEvent.fromMap(map);

      expect(event.packageName, equals('com.whatsapp'));
      expect(event.notificationId, equals(123));
      expect(event.postTime, equals(1000000));
      expect(event.title, equals('Test Title'));
      expect(event.text, equals('Test text'));
      expect(event.bigText, equals('Test big text'));
      expect(event.summaryText, equals('Test summary'));
      expect(event.fullText, equals('Test Title Test text Test big text Test summary'));
      expect(event.isAssessable, isTrue);
      expect(event.isRedacted, isFalse);
      expect(event.isOngoing, isFalse);
      expect(event.isGroupSummary, isFalse);
      expect(event.category, equals('msg'));
    });

    test('fromMap handles missing fields with defaults', () {
      final map = <String, dynamic>{};

      final event = NotificationEvent.fromMap(map);

      expect(event.packageName, equals(''));
      expect(event.notificationId, equals(0));
      expect(event.postTime, equals(0));
      expect(event.title, equals(''));
      expect(event.text, equals(''));
      expect(event.bigText, equals(''));
      expect(event.summaryText, equals(''));
      expect(event.fullText, equals(''));
      expect(event.isAssessable, isFalse);
      expect(event.isRedacted, isFalse);
      expect(event.isOngoing, isFalse);
      expect(event.isGroupSummary, isFalse);
      expect(event.category, equals(''));
    });

    test('toJson serializes all fields', () {
      const event = NotificationEvent(
        packageName: 'com.whatsapp',
        notificationId: 123,
        postTime: 1000000,
        title: 'Test Title',
        text: 'Test text',
        bigText: 'Test big text',
        summaryText: 'Test summary',
        fullText: 'Test Title Test text',
        isAssessable: true,
        isRedacted: false,
        isOngoing: false,
        isGroupSummary: false,
        category: 'msg',
      );

      final json = event.toJson();

      expect(json['packageName'], equals('com.whatsapp'));
      expect(json['notificationId'], equals(123));
      expect(json['postTime'], equals(1000000));
      expect(json['title'], equals('Test Title'));
      expect(json['text'], equals('Test text'));
      expect(json['bigText'], equals('Test big text'));
      expect(json['summaryText'], equals('Test summary'));
      expect(json['fullText'], equals('Test Title Test text'));
      expect(json['isAssessable'], isTrue);
      expect(json['isRedacted'], isFalse);
      expect(json['isOngoing'], isFalse);
      expect(json['isGroupSummary'], isFalse);
      expect(json['category'], equals('msg'));
    });
  });

  group('SourceApp', () {
    test('fromMap creates app with all fields', () {
      final map = {
        'packageName': 'com.whatsapp',
        'appName': 'WhatsApp',
        'isEnabled': true,
      };

      final app = SourceApp.fromMap(map);

      expect(app.packageName, equals('com.whatsapp'));
      expect(app.appName, equals('WhatsApp'));
      expect(app.isEnabled, isTrue);
    });

    test('fromMap handles missing fields with defaults', () {
      final map = <String, dynamic>{};

      final app = SourceApp.fromMap(map);

      expect(app.packageName, equals(''));
      expect(app.appName, equals(''));
      expect(app.isEnabled, isFalse);
    });

    test('toJson serializes all fields', () {
      final app = SourceApp(
        packageName: 'com.whatsapp',
        appName: 'WhatsApp',
        isEnabled: true,
      );

      final json = app.toJson();

      expect(json['packageName'], equals('com.whatsapp'));
      expect(json['appName'], equals('WhatsApp'));
      expect(json['isEnabled'], isTrue);
    });
  });

  group('NotificationAccessStatus', () {
    test('has all expected values', () {
      expect(NotificationAccessStatus.values, containsAll([
        NotificationAccessStatus.unknown,
        NotificationAccessStatus.enabled,
        NotificationAccessStatus.disabled,
        NotificationAccessStatus.notSupported,
      ]));
    });
  });
}