import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

/// How long a holder has to answer before it is taken to be gone.
const _holderReplyTimeout = Duration(seconds: 5);

const _retryInterval = Duration(milliseconds: 10);

/// The last caller of this isolate to ask for each lock.
final _queues = <String, Future<void>>{};

/// Runs [action] while no one else in this process holds the lock [name].
/// Callers in one isolate get it in the order they asked. Not reentrant.
Future<T> withStorageLock<T>(String name, Future<T> Function() action) async {
  final previous = _queues[name];
  final gate = Completer<void>();
  _queues[name] = gate.future;
  try {
    if (previous != null) await previous;
    return await _withIsolateLock(name, action);
  } finally {
    if (identical(_queues[name], gate.future)) _queues.remove(name);
    gate.complete();
  }
}

/// Runs [action] while no other isolate of this process holds the lock [name].
///
/// The holder registers a port under [name]. It answers pings on that port, so
/// that a lock left behind by an isolate that was killed can be taken over.
Future<T> _withIsolateLock<T>(String name, Future<T> Function() action) async {
  final port = ReceivePort();
  port.listen((message) {
    if (message is SendPort) message.send(true);
  });
  try {
    while (!IsolateNameServer.registerPortWithName(port.sendPort, name)) {
      await _waitForHolder(name);
    }
    try {
      return await action();
    } finally {
      // Another isolate may have taken over if this one stopped answering.
      if (IsolateNameServer.lookupPortByName(name) == port.sendPort) {
        IsolateNameServer.removePortNameMapping(name);
      }
    }
  } finally {
    port.close();
  }
}

Future<void> _waitForHolder(String name) async {
  final holder = IsolateNameServer.lookupPortByName(name);
  if (holder == null) return;

  final reply = ReceivePort();
  final answered = Completer<void>();
  reply.listen((_) {
    if (!answered.isCompleted) answered.complete();
  });
  try {
    holder.send(reply.sendPort);
    final waited = Stopwatch()..start();
    // A holder that lets go may close its port before it sees the ping, so
    // stop waiting for an answer as soon as it no longer holds the lock.
    while (!answered.isCompleted) {
      if (IsolateNameServer.lookupPortByName(name) != holder) return;
      if (waited.elapsed >= _holderReplyTimeout) {
        IsolateNameServer.removePortNameMapping(name);
        return;
      }
      await Future.any([
        answered.future,
        Future<void>.delayed(_retryInterval),
      ]);
    }
    await Future<void>.delayed(_retryInterval);
  } finally {
    reply.close();
  }
}
