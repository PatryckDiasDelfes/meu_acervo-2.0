import 'package:flutter/foundation.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';

import '../../domain/repositories/contribution_queue_repository.dart';

class ContributionQueueController extends ChangeNotifier {
  ContributionQueueController(this._source);
  final ContributionQueueRepository _source;
  bool _disposed = false;

  List<dynamic> get rows => _rows;
  List<dynamic> get corrections => _corrections;
  String? get message => _message;
  bool get busy => _busy;
  bool get moderating => _moderating;
  List<dynamic> _rows = [];
  List<dynamic> _corrections = [];
  String? _message;
  bool _busy = false;
  bool _moderating = false;

  Future<void> load({
    String? work,
    String? correction,
    String? decision,
  }) async {
    if (_busy) return;
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      final queue = await _source.queue(
        moderating: _moderating,
        work: work,
        correction: correction,
        decision: decision,
      );
      _rows = queue.rows;
      _corrections = queue.corrections;
    } on LibraryFailure catch (failure) {
      _message = failure.message;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> selectQueue(bool value) async {
    if (_busy || value == _moderating) return;
    _moderating = value;
    _rows = [];
    _corrections = [];
    await load();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
