library notification_settings_test;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:nocap_ai/notification_settings_page.dart';
import 'package:nocap_ai/notification_listener.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';

@GenerateMocks([NotificationListenerService])
import 'notification_settings_test.mocks.dart';

void main() {
  group('NotificationSettingsPage', () {
    late MockNotificationListenerService mockListener;

    setUp(() {
      mockListener = MockNotificationListenerService();
      // Set up default behaviors
      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => const Stream<NotificationAccessStatus>.empty());
      when(mockListener.appsStream).thenAnswer((_) => const Stream<List<SourceApp>>.empty());
      when(mockListener.openNotificationSettings()).thenAnswer((_) async {});
      when(mockListener.enablePackage(any)).thenAnswer((_) async {});
      when(mockListener.disablePackage(any)).thenAnswer((_) async {});
      when(mockListener.dispose()).thenAnswer((_) {});
    });

    testWidgets('renders loading state initially', (WidgetTester tester) async {
      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => const Stream<NotificationAccessStatus>.empty());
      when(mockListener.appsStream).thenAnswer((_) => const Stream<List<SourceApp>>.empty());

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows disabled status card when access is disabled', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);
      when(mockListener.openNotificationSettings()).thenAnswer((_) async {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      // Emit disabled status
      statusController.add(NotificationAccessStatus.disabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      expect(find.text('Notification Access Disabled'), findsOneWidget);
      expect(find.text('Enable notification access to start monitoring.'), findsOneWidget);
      expect(find.text('Open Notification Access Settings'), findsOneWidget);
    });

    testWidgets('shows enabled status card when access is enabled', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);
      when(mockListener.openNotificationSettings()).thenAnswer((_) async {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      // Emit enabled status
      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      expect(find.text('Notification Access Enabled'), findsOneWidget);
      expect(find.text('Nocap is monitoring notifications from your selected apps.'), findsOneWidget);
      expect(find.text('Manage Notification Access'), findsOneWidget);
    });

    testWidgets('shows what we monitor card with correct content', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      expect(find.text('What Nocap Monitors'), findsOneWidget);
      expect(find.text('Notification title'), findsOneWidget);
      expect(find.text('Notification text'), findsOneWidget);
      expect(find.text('Expanded text'), findsOneWidget);
      expect(find.text('App category'), findsOneWidget);
      expect(find.text('Nocap does NOT have access to:'), findsOneWidget);
      expect(find.text('Full message history'), findsOneWidget);
      expect(find.text('Hidden/redacted content'), findsOneWidget);
      expect(find.text('Private chat databases'), findsOneWidget);
      expect(find.text('Deleted notifications'), findsOneWidget);
    });

    testWidgets('shows source app selection with available apps', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);
      when(mockListener.enablePackage(any)).thenAnswer((_) async {});
      when(mockListener.disablePackage(any)).thenAnswer((_) async {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([
        SourceApp(packageName: 'com.whatsapp', appName: 'WhatsApp'),
        SourceApp(packageName: 'com.google.android.apps.messaging', appName: 'Google Messages'),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Apps to Monitor'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('com.whatsapp'), findsOneWidget);
      expect(find.text('Google Messages'), findsOneWidget);
      expect(find.text('com.google.android.apps.messaging'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsNWidgets(2));
    });

    testWidgets('shows empty state when no apps available', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      expect(find.text('No messaging apps found'), findsOneWidget);
      expect(find.text('Enable notification access to refresh'), findsOneWidget);
    });

    testWidgets('shows disabled switches when notification access not enabled', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.disabled);
      appsController.add([
        SourceApp(packageName: 'com.whatsapp', appName: 'WhatsApp'),
      ]);
      await tester.pumpAndSettle();

      // Switches should be disabled (onChanged is null)
      final switchTile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(switchTile.onChanged, isNull);
      expect(find.text('Enable notification access first'), findsOneWidget);
    });

    testWidgets('shows privacy card with all privacy guarantees', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      expect(find.text('Privacy & Behavior'), findsOneWidget);
      expect(find.text('Observation only'), findsOneWidget);
      expect(find.text('Nocap never deletes, hides, moves, or dismisses your original notifications or messages.'), findsOneWidget);
      expect(find.text('No automatic actions'), findsOneWidget);
      expect(find.text('100% offline'), findsOneWidget);
      expect(find.text('No sensitive logging'), findsOneWidget);
      expect(find.text('Shadow quarantine'), findsOneWidget);
      expect(find.text('Protected categories preserved'), findsOneWidget);
    });

    testWidgets('shows limitations card with all limitations', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      expect(find.text('Important Limitations'), findsOneWidget);
      expect(find.text('Notification-only'), findsOneWidget);
      expect(find.text('No guaranteed coverage'), findsOneWidget);
      expect(find.text('Not a spam filter'), findsOneWidget);
      expect(find.text('Classifier not validated'), findsOneWidget);
      expect(find.text('User verification required'), findsOneWidget);
    });

    testWidgets('opens info dialog when info button pressed', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      // Tap info button
      await tester.tap(find.byIcon(Icons.info_outline));
      await tester.pumpAndSettle();

      expect(find.text('How Notification Protection Works'), findsOneWidget);
      expect(find.text('This is opt-in, observation-only, and 100% offline.'), findsOneWidget);
      expect(find.text('Got it'), findsOneWidget);
    });

    testWidgets('opens notification settings when button pressed', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);
      when(mockListener.openNotificationSettings()).thenAnswer((_) async {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.disabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      // Tap settings button
      await tester.tap(find.text('Open Notification Access Settings'));
      await tester.pumpAndSettle();

      verify(mockListener.openNotificationSettings()).called(1);
    });

    testWidgets('enables package when switch toggled on', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);
      when(mockListener.enablePackage('com.whatsapp')).thenAnswer((_) async {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([
        SourceApp(packageName: 'com.whatsapp', appName: 'WhatsApp'),
      ]);
      await tester.pumpAndSettle();

      // Toggle switch on
      await tester.tap(find.byType(SwitchListTile).first);
      await tester.pumpAndSettle();

      verify(mockListener.enablePackage('com.whatsapp')).called(1);
    });

    testWidgets('disables package when switch toggled off', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);
      when(mockListener.disablePackage('com.whatsapp')).thenAnswer((_) async {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([
        SourceApp(packageName: 'com.whatsapp', appName: 'WhatsApp', isEnabled: true),
      ]);
      await tester.pumpAndSettle();

      // Toggle switch off
      await tester.tap(find.byType(SwitchListTile).first);
      await tester.pumpAndSettle();

      verify(mockListener.disablePackage('com.whatsapp')).called(1);
    });

    testWidgets('disposes listener when widget disposed', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);
      when(mockListener.dispose()).thenAnswer((_) {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      // Remove widget
      await tester.pumpWidget(Container());

      // Close streams to prevent further emissions
      await statusController.close();
      await appsController.close();

      await tester.pumpAndSettle();

      verify(mockListener.dispose()).called(1);
    });

    testWidgets('disposes correctly while initialization is pending', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();
      final initCompleter = Completer<void>();

      when(mockListener.initialize()).thenAnswer((_) => initCompleter.future);
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);
      when(mockListener.dispose()).thenAnswer((_) {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      // Dispose widget before initialization completes
      await tester.pumpWidget(Container());

      // Complete initialization after disposal
      initCompleter.complete();
      await tester.pumpAndSettle();

      // Should not crash - verify dispose was called
      verify(mockListener.dispose()).called(1);
    });

    testWidgets('handles initialization failure gracefully', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenThrow(Exception('Init failed'));
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);
      when(mockListener.dispose()).thenAnswer((_) {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      // Wait for error handling
      await tester.pumpAndSettle();

      // Should show not supported status and not be stuck in loading
      expect(find.byType(CircularProgressIndicator), findsNothing);
      // The status should be notSupported or disabled
    });

    testWidgets('cancels subscriptions on stream closure', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.statusStream).thenAnswer((_) => statusController.stream);
      when(mockListener.appsStream).thenAnswer((_) => appsController.stream);
      when(mockListener.dispose()).thenAnswer((_) {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      // Close the streams (simulating service shutdown)
      await statusController.close();
      await appsController.close();
      await tester.pumpAndSettle();

      // Widget should still be functional
      expect(find.text('Notification Access Enabled'), findsOneWidget);
    });

    testWidgets('subscribes to streams before awaiting initialize', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();
      final initCompleter = Completer<void>();
      bool statusSubscribedBeforeInit = false;
      bool appsSubscribedBeforeInit = false;

      when(mockListener.initialize()).thenAnswer((_) async {
        // Check if subscriptions were set up before init completed
        await initCompleter.future;
      });
      when(mockListener.statusStream).thenAnswer((_) {
        statusSubscribedBeforeInit = !initCompleter.isCompleted;
        return statusController.stream;
      });
      when(mockListener.appsStream).thenAnswer((_) {
        appsSubscribedBeforeInit = !initCompleter.isCompleted;
        return appsController.stream;
      });
      when(mockListener.dispose()).thenAnswer((_) {});

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      // Complete initialization
      initCompleter.complete();
      await tester.pumpAndSettle();

      // Verify subscriptions were established before init completed
      expect(statusSubscribedBeforeInit, isTrue);
      expect(appsSubscribedBeforeInit, isTrue);
    });
  });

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