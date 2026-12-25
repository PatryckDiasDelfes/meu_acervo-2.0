import 'package:flutter/foundation.dart';

import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/features/reading/domain/entities/reading.dart';
import 'package:meu_acervo/features/reading/domain/repositories/reading_repository.dart';
import 'package:meu_acervo/features/reading/domain/usecases/mark_chapters_usecase.dart';
import 'package:meu_acervo/features/reading/domain/usecases/mark_volume_usecase.dart';
import 'package:meu_acervo/features/reading/domain/usecases/register_manual_pages_usecase.dart';
import 'package:meu_acervo/shared/widgets/page_meter.dart';

class ReadingController extends ChangeNotifier {
  ReadingController(this._repository);
  final ReadingRepository _repository;

  late final _markChapters = MarkChaptersUseCase(_repository);
  late final _markVolume = MarkVolumeUseCase(_repository);
  late final _registerManualPages = RegisterManualPagesUseCase(_repository);

  Map<String, String> works = {};
  ReadingProgress? progress;
  ReadingPages? pages;
  String? workId;
  String? workTitle;
  bool isPremium = false;
  bool busy = false;
  String? error;
  DateTime? selectedDate;
  DateTime? historyStart;
  DateTime? historyEnd;
  bool disposed = false;

  String get day =>
      selectedDate?.toIso8601String().substring(0, 10) ?? pageMeterDay();

  Future<void> initialize({
    bool meterOnly = false,
    String? initialWork,
    String? initialTitle,
  }) async {
    workId = initialWork;
    workTitle = initialTitle;
    await _run(() async {
      if (meterOnly) _setHistoryMonth(DateTime.now());
      await _loadPages();
      if (meterOnly) return;
      isPremium = await _repository.checkPremium();
      if (workId == null) {
        await _loadWorks();
      } else {
        await _loadProgress();
      }
    });
  }

  Future<void> searchWorks(String query) async {
    await _run(() async {
      works = await _repository.searchWorks(query);
    });
  }

  Future<void> selectWork(String id, String title) async {
    await _run(() async {
      workId = id;
      workTitle = title;
      progress = null;
      works = {};
      await _loadProgress();
    });
  }

  Future<void> loadProgress() async {
    if (workId == null) return;
    await _run(() => _loadProgress());
  }

  Future<void> reloadPages() async {
    await _run(_loadPages);
  }

  Future<void> changeDay(DateTime date) async {
    await _run(() async {
      selectedDate = DateTime(date.year, date.month, date.day);
      pages = null;
      await _loadPages();
    });
  }

  Future<void> changeMonth(DateTime month) async {
    await _run(() async {
      final first = DateTime(month.year, month.month);
      _setHistoryMonth(first);
      final current = selectedDate;
      selectedDate =
          current != null &&
              current.year == first.year &&
              current.month == first.month
          ? current
          : first;
      pages = null;
      await _loadPages();
    });
  }

  void _setHistoryMonth(DateTime month) {
    historyStart = DateTime(month.year, month.month, 1);
    historyEnd = DateTime(month.year, month.month + 1, 0);
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> markChapters(List<String> ids, bool read) async {
    if (workId == null) return;
    await _run(() async {
      final result = await _markChapters(
        workId: workId!,
        chapterIds: ids,
        read: read,
        day: day,
      );
      progress = result.progress;
      pages = result.pages;
    });
  }

  Future<void> markVolume(String volumeId, bool read) async {
    if (workId == null) return;
    await _run(() async {
      final result = await _markVolume(
        workId: workId!,
        volumeId: volumeId,
        read: read,
        day: day,
      );
      progress = result.progress;
      pages = result.pages;
    });
  }

  Future<void> markRange(
    String firstChapterId,
    String lastChapterId,
    bool read,
  ) async {
    if (workId == null) return;
    await _run(() async {
      await _repository.markRange(
        workId!,
        firstChapterId,
        lastChapterId,
        read,
        day,
      );
      await _loadProgress();
      await _loadPages();
    });
  }

  Future<void> registerManualPages(int pageCount, bool dailyTotal) async {
    await _run(() async {
      await _registerManualPages(day, pageCount, dailyTotal);
      await _loadPages();
    });
  }

  Future<void> setDailyGoal(int pageCount) async {
    await _run(() async {
      await _repository.setDailyGoal(pageCount);
      await _loadPages();
    });
  }

  Future<void> registerReread(String chapterId, bool recorded) async {
    await _run(() async {
      await _repository.registerReread(chapterId, day, recorded);
      await _loadPages();
    });
  }

  Future<void> _loadWorks() async {
    works = await _repository.searchWorks('');
  }

  Future<void> _loadProgress() async {
    progress = await _repository.loadProgress(workId!);
  }

  Future<void> _loadPages() async {
    pages = await _repository.loadPages(
      day,
      from: historyStart == null ? null : _dateKey(historyStart!),
      to: historyEnd == null ? null : _dateKey(historyEnd!),
    );
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (busy) return;
    busy = true;
    error = null;
    _notify();
    try {
      await operation();
    } on AppFailure catch (f) {
      error = f.message;
    } finally {
      busy = false;
      _notify();
    }
  }

  void _notify() {
    if (!disposed) notifyListeners();
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
