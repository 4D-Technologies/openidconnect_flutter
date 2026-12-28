@TestOn('vm')
library;

import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openidconnect/openidconnect.dart';
import 'package:openidconnect/src/storage_lock/storage_lock.dart';

const _name = 'openidconnect-storage-test';

/// Takes the lock in another isolate and keeps it until told to let go.
Future<void> _holdLock(SendPort toTest) async {
  final release = ReceivePort();
  await withStorageLock(_name, () async {
    toTest.send(release.sendPort);
    await release.first;
  });
}

void main() {
  test('waits for another isolate to release the lock', () async {
    final fromIsolate = ReceivePort();
    final isolate = await Isolate.spawn(_holdLock, fromIsolate.sendPort);
    addTearDown(() => isolate.kill(priority: Isolate.immediate));
    final release = await fromIsolate.first as SendPort;

    var ran = false;
    final waiting = withStorageLock(_name, () async => ran = true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(ran, isFalse);

    release.send(null);
    await waiting;
    expect(ran, isTrue);
  });

  test('takes over a lock whose holder is gone', () async {
    final gone = ReceivePort();
    IsolateNameServer.registerPortWithName(gone.sendPort, _name);
    gone.close();

    expect(await withStorageLock(_name, () async => 'ran'), 'ran');
    expect(IsolateNameServer.lookupPortByName(_name), isNull);
  });

  test('does not release a lock another holder took over', () async {
    final other = ReceivePort();
    addTearDown(() {
      IsolateNameServer.removePortNameMapping(_name);
      other.close();
    });

    await withStorageLock(_name, () async {
      IsolateNameServer.removePortNameMapping(_name);
      IsolateNameServer.registerPortWithName(other.sendPort, _name);
    });

    expect(IsolateNameServer.lookupPortByName(_name), other.sendPort);
  });

  test('releases the lock when the action throws', () async {
    await expectLater(
      withStorageLock(_name, () async => throw StateError('failed')),
      throwsStateError,
    );
    expect(await withStorageLock(_name, () async => 'ran'), 'ran');
  });

  test('public identity storage calls take the lock', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(
      'plugins.concerti.io/openidconnect_secure_storage',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    var loaded = false;
    var cleared = false;
    late Future<void> load;
    late Future<void> clear;
    await withStorageLock('openidconnect-storage-tenant', () async {
      load = OpenIdIdentity.load(tenantId: 'tenant').then((_) => loaded = true);
      clear = OpenIdIdentity.clear(
        tenantId: 'tenant',
      ).then((_) => cleared = true);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(loaded, isFalse);
      expect(cleared, isFalse);
    });
    await Future.wait([load, clear]);
  });

  test('callers in one isolate get the lock in the order they asked', () async {
    final order = <int>[];
    Future<void> take(int i) => withStorageLock(_name, () async {
      order.add(i);
      await Future<void>.delayed(const Duration(milliseconds: 1));
    });

    late Future<void> third;
    final first = take(1).then((_) => third = take(3));
    final second = take(2);
    await Future.wait([first, second]);
    await third;

    expect(order, [1, 2, 3]);
  });

  test('does not wait out a holder that let go without answering', () async {
    final holder = ReceivePort();
    addTearDown(holder.close);
    IsolateNameServer.registerPortWithName(holder.sendPort, _name);
    final pinged = holder.first;

    final waited = Stopwatch()..start();
    final waiting = withStorageLock(_name, () async {});
    await pinged;
    IsolateNameServer.removePortNameMapping(_name);
    await waiting;

    expect(waited.elapsed, lessThan(const Duration(seconds: 2)));
  });
}
