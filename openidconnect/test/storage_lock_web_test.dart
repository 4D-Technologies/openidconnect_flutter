@TestOn('browser')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:openidconnect/src/storage_lock/storage_lock.dart';

void main() {
  test('runs one holder of a lock at a time', () async {
    final events = <String>[];
    final release = Completer<void>();
    final first = withStorageLock('openidconnect-storage-test', () async {
      events.add('first in');
      await release.future;
      events.add('first out');
      return 1;
    });
    final second = withStorageLock('openidconnect-storage-test', () async {
      events.add('second in');
      return 2;
    });
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(events, ['first in']);

    release.complete();
    expect(await Future.wait([first, second]), [1, 2]);
    expect(events, ['first in', 'first out', 'second in']);
  });

  test('passes on a failure and releases the lock', () async {
    await expectLater(
      withStorageLock(
        'openidconnect-storage-test',
        () async => throw StateError('failed'),
      ),
      throwsStateError,
    );
    expect(
      await withStorageLock('openidconnect-storage-test', () async => 'ran'),
      'ran',
    );
  });
}
