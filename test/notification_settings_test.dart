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
      // Set up default behaviors - but streams must be configured per-test BEFORE pumpWidget
      when(mockListener.initialize()).thenAnswer((_) async {});
      when(mockListener.openNotificationSettings()).thenAnswer((_) async {});
      when(mockListener.enablePackage(any)).thenAnswer((_) async {});
      when(mockListener.disablePackage(any)).thenAnswer((_) async {});
      when(mockListener.dispose()).thenAnswer((_) => Future.value());
    });

    // Helper to create a test app with pre-configured streams
    Future<void> _pumpTestWidget(
      WidgetTester tester, {
      required Stream<NotificationAccessStatus> statusStream,
      required Stream<List<SourceApp>> appsStream,
    }) async {
      when(mockListener.statusStream).thenAnswer((_) => statusStream);
      when(mockListener.appsStream).thenAnswer((_) => appsStream);

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );
    }

    testWidgets('renders loading state initially', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows disabled status card when access is disabled', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([
        SourceApp(packageName: 'com.whatsapp', appName: 'WhatsApp'),
      ]);
      await tester.pumpAndSettle();

      // Scroll to make SwitchListTile visible
      await tester.dragUntilVisible(
        find.byType(SwitchListTile).first,
        find.byType(SingleChildScrollView),
        const Offset(0, -300),
      );

      // Toggle switch on
      await tester.tap(find.byType(SwitchListTile).first, warnIfMissed: false);
      await tester.pumpAndSettle();

      verify(mockListener.enablePackage('com.whatsapp')).called(1);
    });

    testWidgets('disables package when switch toggled off', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([
        SourceApp(packageName: 'com.whatsapp', appName: 'WhatsApp', isEnabled: true),
      ]);
      await tester.pumpAndSettle();

      // Scroll to make SwitchListTile visible
      await tester.dragUntilVisible(
        find.byType(SwitchListTile).first,
        find.byType(SingleChildScrollView),
        const Offset(0, -300),
      );

      // Toggle switch off
      await tester.tap(find.byType(SwitchListTile).first, warnIfMissed: false);
      await tester.pumpAndSettle();

      verify(mockListener.disablePackage('com.whatsapp')).called(1);
    });

    testWidgets('disposes listener when widget disposed', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
      );

      statusController.add(NotificationAccessStatus.enabled);
      appsController.add([]);
      await tester.pumpAndSettle();

      // Close streams FIRST to avoid any pending emissions during disposal
      await statusController.close();
      await appsController.close();

      // Remove widget - this triggers dispose()
      await tester.pumpWidget(Container());

      verify(mockListener.dispose()).called(1);
    });

    testWidgets('disposes correctly while initialization is pending', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();
      final initCompleter = Completer<void>();

      when(mockListener.initialize()).thenAnswer((_) => initCompleter.future);
      when(mockListener.dispose()).thenAnswer((_) {});

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
      );

      // Dispose widget before initialization completes
      await tester.pumpWidget(Container());

      // Complete initialization after disposal
      initCompleter.complete();
      await tester.pump();

      // Should not crash - verify dispose was called
      verify(mockListener.dispose()).called(1);
    });

    testWidgets('handles initialization failure gracefully', (WidgetTester tester) async {
      final statusController = StreamController<NotificationAccessStatus>();
      final appsController = StreamController<List<SourceApp>>();

      when(mockListener.initialize()).thenThrow(Exception('Init failed'));
      when(mockListener.dispose()).thenAnswer((_) {});

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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

      await _pumpTestWidget(
        tester,
        statusStream: statusController.stream,
        appsStream: appsController.stream,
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
      when(mockListener.openNotificationSettings()).thenAnswer((_) async {});
      when(mockListener.enablePackage(any)).thenAnswer((_) async {});
      when(mockListener.disablePackage(any)).thenAnswer((_) async {});
      when(mockListener.dispose()).thenAnswer((_) {});

      // Pump widget directly to avoid _pumpTestWidget overwriting stream mocks
      await tester.pumpWidget(
        MaterialApp(
          home: NotificationSettingsPage(listener: mockListener),
        ),
      );

      // Complete initialization
      initCompleter.complete();
      await tester.pumpAndSettle();

      // Clean up to avoid guarded function conflicts with subsequent tests
      await statusController.close();
      await appsController.close();
      await tester.pump();

      // Verify subscriptions were established before init completed
      expect(statusSubscribedBeforeInit, isTrue);
      expect(appsSubscribedBeforeInit, isTrue);
    });
  });
}