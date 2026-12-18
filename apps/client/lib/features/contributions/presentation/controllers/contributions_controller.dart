import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';

class ContributionsController extends ChangeNotifier {
  ContributionsController(this._repository);
  final ContributionsRepository _repository;

  bool busy = false;
  String? error;
  bool _disposed = false;

  Future<Edition?> submitEdition({
    required String workId,
    required String editionId,
    required String title,
    String subtitle = '',
    String author = '',
    bool externalCover = false,
    required Category category,
    required String label,
    required String publisher,
    required String isbn,
    EditorialFormat? editorialFormat,
    String editorialFormatLabel = '',
    String volumeNumber = '',
    int? originalVolumeStart,
    int? originalVolumeEnd,
  }) async {
    Edition? result;
    await _run(() async {
      result = await _repository.submitEdition(
        workId: workId,
        editionId: editionId,
        title: title,
        subtitle: subtitle,
        author: author,
        externalCover: externalCover,
        category: category,
        label: label,
        publisher: publisher,
        isbn: isbn,
        editorialFormat: editorialFormat,
        editorialFormatLabel: editorialFormatLabel,
        volumeNumber: volumeNumber,
        originalVolumeStart: originalVolumeStart,
        originalVolumeEnd: originalVolumeEnd,
      );
    });
    return result;
  }

  Future<bool> submitCorrection({
    required String workId,
    required String editionId,
    required String title,
    required Category category,
    required String label,
    required String publisher,
    required String isbn,
  }) async {
    bool ok = false;
    await _run(() async {
      await _repository.submitCorrection(
        workId: workId,
        editionId: editionId,
        title: title,
        category: category,
        label: label,
        publisher: publisher,
        isbn: isbn,
      );
      ok = true;
    });
    return ok;
  }

  Future<void> _run(Future<void> Function() fn) async {
    if (busy) return;
    busy = true;
    error = null;
    _safeNotify();
    try {
      await fn();
    } on AppFailure catch (f) {
      error = f.message;
    } finally {
      busy = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
