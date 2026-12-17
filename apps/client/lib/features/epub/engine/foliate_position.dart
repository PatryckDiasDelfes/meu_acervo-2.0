import 'dart:async';

typedef ReaderPosition = ({String cfi, double progress});

ReaderPosition? parsePosition(Map data) {
  final cfi = data['cfi'];
  final fraction = data['progress'];
  if (cfi is! String ||
      cfi.length > 4096 ||
      !cfi.startsWith('epubcfi(') ||
      !cfi.endsWith(')') ||
      fraction is! num ||
      !fraction.isFinite) {
    return null;
  }
  return (cfi: cfi, progress: fraction.toDouble().clamp(0, 1));
}

/// Keeps the newest location across failed writes and serializes lifecycle flushes.
class FoliatePosition {
  FoliatePosition(this.save, this.onFailure);
  final Future<void> Function(String, double) save;
  final void Function() onFailure;
  ReaderPosition? _pending;
  Timer? _timer;
  Future<void>? _writing;
  bool schedule(ReaderPosition value) {
    if (_pending == value && (_timer?.isActive ?? false)) return false;
    _pending = value;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 350), flush);
    return true;
  }

  Future<void> flush() async {
    _timer?.cancel();
    while (_writing != null) {
      await _writing;
    }
    final value = _pending;
    if (value == null) return;
    _pending = null;
    _writing = _write(value);
    try {
      await _writing;
    } finally {
      _writing = null;
    }
  }

  Future<void> _write(ReaderPosition value) async {
    try {
      await save(value.cfi, value.progress);
    } catch (_) {
      _pending ??= value;
      onFailure();
    }
  }
}
