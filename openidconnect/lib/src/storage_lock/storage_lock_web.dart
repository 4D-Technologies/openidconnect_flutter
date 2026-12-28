import 'dart:js_interop';

import 'storage_queue.dart';

@JS('navigator.locks')
external _LockManager? get _locks;

extension type _LockManager._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(String name, JSFunction callback);
}

/// Runs [action] while no other tab of this origin holds the lock [name].
///
/// Browsers only offer the Web Locks API in secure contexts; without it
/// [action] is only ordered among the callers in this tab.
Future<T> withStorageLock<T>(String name, Future<T> Function() action) =>
    inCallOrder(name, () => _withWebLock(name, action));

Future<T> _withWebLock<T>(String name, Future<T> Function() action) async {
  final locks = _locks;
  if (locks == null) return action();

  late T result;
  Object? failure;
  StackTrace? failureStack;

  Future<void> run() async {
    try {
      result = await action();
    } catch (e, stackTrace) {
      failure = e;
      failureStack = stackTrace;
    }
  }

  JSPromise<JSAny?> whileLocked(JSAny? lock) => run().toJS;

  await locks.request(name, whileLocked.toJS).toDart;
  if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
  return result;
}
