/// Coalesce display requests only. A change during a read schedules one more
/// pass, and callers see only the latest result (or its failure).
class ScreenRefresh<T> {
  Future<T>? _running;
  Future<T> Function()? _next;

  Future<T> request(Future<T> Function() read) {
    _next = read;
    return _running ??= Future.microtask(_drain);
  }

  Future<T> _drain() async {
    try {
      while (true) {
        final read = _next!;
        _next = null;
        try {
          final result = await read();
          if (_next == null) return result;
        } catch (_) {
          if (_next == null) rethrow;
        }
      }
    } finally {
      _running = null;
    }
  }
}
