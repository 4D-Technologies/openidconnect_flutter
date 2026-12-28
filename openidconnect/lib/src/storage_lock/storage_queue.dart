import 'dart:async';

/// The last caller to ask for each lock.
final _queues = <String, Future<void>>{};

/// Runs [action] after those asked for earlier under [name] have finished.
Future<T> inCallOrder<T>(String name, Future<T> Function() action) async {
  final previous = _queues[name];
  final gate = Completer<void>();
  _queues[name] = gate.future;
  try {
    if (previous != null) await previous;
    return await action();
  } finally {
    if (identical(_queues[name], gate.future)) _queues.remove(name);
    gate.complete();
  }
}
