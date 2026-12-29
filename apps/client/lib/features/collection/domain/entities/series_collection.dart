import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/shared/domain/library_grouping.dart';

/// Read-only logical view of a work inside one collection.
/// It never merges editions or physical copies.
class SeriesCollection {
  const SeriesCollection({
    required this.workId,
    required this.title,
    required this.copies,
    required this.editions,
    required this.coveredOriginalVolumes,
    required this.gaps,
    required this.specialFormatCopies,
    required this.unclassifiedCopies,
  });

  final String workId;
  final String title;
  final List<Copy> copies;
  final List<Edition> editions;
  final Set<int> coveredOriginalVolumes;
  final List<int> gaps;
  final int specialFormatCopies;
  final int unclassifiedCopies;

  int get physicalCopyCount => copies.length;
  int get editionCount => editions.length;

  static List<SeriesCollection> fromCopies(Iterable<Copy> source) {
    final grouped = LibraryGrouping.groupBy(
      source,
      (copy) => LibraryGrouping.key(
        workId: copy.edition.workId,
        series: copy.series,
        // Without a canonical work ID or a manual series label, keep
        // distinct catalog editions separate. A title/author fallback is
        // suitable for edition lookup, but must never imply work identity.
        editionId: copy.edition.id,
      ),
    );

    final result = <SeriesCollection>[];
    for (final entry in grouped.entries) {
      final copies = List<Copy>.unmodifiable(entry.value);
      final editionsById = <String, Edition>{
        for (final copy in copies) copy.edition.id: copy.edition,
      };
      final covered = <int>{};
      var special = 0;
      var unclassified = 0;

      for (final copy in copies) {
        final edition = copy.edition;
        final format = edition.editorialFormat ?? EditorialFormat.standard;
        if (format == EditorialFormat.remix ||
            format == EditorialFormat.special ||
            format == EditorialFormat.box ||
            format == EditorialFormat.other) {
          special++;
          continue;
        }

        final start = edition.originalVolumeStart;
        final end = edition.originalVolumeEnd;
        if (start == null && end == null) {
          final singleVolume = format == EditorialFormat.standard
              ? int.tryParse(edition.volumeNumber?.trim() ?? '')
              : null;
          if (singleVolume != null && singleVolume > 0) {
            covered.add(singleVolume);
          } else {
            unclassified++;
          }
          continue;
        }
        if (start == null || end == null || start < 1 || end < start) {
          unclassified++;
          continue;
        }
        for (var volume = start; volume <= end; volume++) {
          covered.add(volume);
        }
      }

      final gaps = <int>[];
      if (covered.isNotEmpty) {
        for (
          var volume = covered.reduce((a, b) => a < b ? a : b);
          volume <= covered.reduce((a, b) => a > b ? a : b);
          volume++
        ) {
          if (!covered.contains(volume)) gaps.add(volume);
        }
      }

      final editions = editionsById.values.toList(growable: false);
      result.add(
        SeriesCollection(
          workId: entry.value.first.edition.workId.trim().isNotEmpty
              ? entry.value.first.edition.workId
              : entry.key,
          title: editions.first.title,
          copies: copies,
          editions: List<Edition>.unmodifiable(editions),
          coveredOriginalVolumes: Set<int>.unmodifiable(covered),
          gaps: List<int>.unmodifiable(gaps),
          specialFormatCopies: special,
          unclassifiedCopies: unclassified,
        ),
      );
    }
    result.sort(
      (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
    return List<SeriesCollection>.unmodifiable(result);
  }
}
