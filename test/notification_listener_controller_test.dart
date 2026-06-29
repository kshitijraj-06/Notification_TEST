import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:notification_sync_kit/notification_sync_kit.dart';

// ── Fake notification event ───────────────────────────────────────────────────

class _FakeEvent {
  _FakeEvent({
    required this.packageName,
    this.id = '1',
    this.hasRemoved = false,
    this.title = 'Test Title',
    this.content = 'Test Body',
    this.canReply = false,
    this.haveExtraPicture = false,
  });

  final String packageName;
  final String id;
  final bool hasRemoved;
  final String title;
  final String content;
  final bool canReply;
  final bool haveExtraPicture;
}

// ── Stub InteractionDetector ──────────────────────────────────────────────────

class _StubDetector extends InteractionDetector {
  @override
  Future<InteractionType> detect({
    required String packageName,
    required bool canReply,
    required int interactionDelayMs,
  }) async =>
      InteractionType.dismissed;
}

// ── Helpers ───────────────────────────────────────────────────────────────────

/// Posts a notification and immediately removes it through [sink].
/// Returns all records emitted on [events] during that time.
Future<List<NotificationRecord>> _postAndRemove({
  required StreamSink<dynamic> sink,
  required Stream<NotificationRecord> events,
  required String packageName,
}) async {
  final emitted = <NotificationRecord>[];
  final sub = events.listen(emitted.add);

  sink.add(_FakeEvent(packageName: packageName, id: '42', hasRemoved: false));
  await Future<void>.delayed(Duration.zero); // let the post be processed

  sink.add(_FakeEvent(packageName: packageName, id: '42', hasRemoved: true));
  await Future<void>.delayed(Duration.zero); // let the removal be processed

  await sub.cancel();
  return emitted;
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  group('watchedPackages allowlist', () {
    test('contains exactly the four monitored apps', () {
      expect(watchedPackages, containsAll([
        'com.ubercab.driver',
        'com.olacabs.captain',
        'com.rapido.captain',
        'com.sinet.indriver',
      ]));
      expect(watchedPackages.length, 4);
    });
  });

  group('NotificationListenerController package filter', () {
    late StreamController<dynamic> streamController;
    late NotificationListenerController controller;

    setUp(() {
      streamController = StreamController<dynamic>();
      controller = NotificationListenerController(
        interactionDetector: _StubDetector(),
        notificationStream: streamController.stream,
      );
      controller.startForTesting();
    });

    tearDown(() {
      controller.dispose();
      streamController.close();
    });

    for (final pkg in [
      'com.ubercab.driver',
      'com.olacabs.captain',
      'com.rapido.captain',
      'com.sinet.indriver',
    ]) {
      test('emits a record for allowed package: $pkg', () async {
        final records = await _postAndRemove(
          sink: streamController.sink,
          events: controller.events,
          packageName: pkg,
        );
        expect(records, hasLength(1));
        expect(records.first.packageName, pkg);
        expect(records.first.hasRemoved, isTrue);
        expect(records.first.interactionType, InteractionType.dismissed);
      });
    }

    for (final pkg in [
      'com.whatsapp',
      'com.instagram',
      'com.google.android.gm',
      '',
    ]) {
      test('drops notification from blocked package: "$pkg"', () async {
        final records = await _postAndRemove(
          sink: streamController.sink,
          events: controller.events,
          packageName: pkg,
        );
        expect(records, isEmpty);
      });
    }

    test('handles mixed allowed and blocked events in sequence', () async {
      final emitted = <NotificationRecord>[];
      final sub = controller.events.listen(emitted.add);

      // Blocked — should be dropped
      streamController.add(_FakeEvent(packageName: 'com.whatsapp', id: '1', hasRemoved: false));
      streamController.add(_FakeEvent(packageName: 'com.whatsapp', id: '1', hasRemoved: true));
      await Future<void>.delayed(Duration.zero);

      // Allowed — should emit
      streamController.add(_FakeEvent(packageName: 'com.ubercab.driver', id: '2', hasRemoved: false));
      streamController.add(_FakeEvent(packageName: 'com.ubercab.driver', id: '2', hasRemoved: true));
      await Future<void>.delayed(Duration.zero);

      // Blocked — should be dropped
      streamController.add(_FakeEvent(packageName: 'com.spotify', id: '3', hasRemoved: false));
      streamController.add(_FakeEvent(packageName: 'com.spotify', id: '3', hasRemoved: true));
      await Future<void>.delayed(Duration.zero);

      await sub.cancel();

      expect(emitted, hasLength(1));
      expect(emitted.first.packageName, 'com.ubercab.driver');
    });
  });
}
