import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_location_coordinator.dart';

void main() {
  for (final replacesViewer in [true, false]) {
    test(
      'descarta consulta atrasada após ${replacesViewer ? "troca de viewer" : "nova posição"}',
      () async {
        final response = Completer<EpubLocation>();
        final applied = <EpubLocation>[];
        var generation = 0;
        final coordinator = EpubReaderLocationCoordinator(
          isMounted: () => true,
          viewerGeneration: () => generation,
          getCurrentLocation: () => response.future,
          onRelocated: applied.add,
          onLocationReady: () {},
        );
        final pending = coordinator.handleLocationsLoaded();
        final recent = EpubLocation(
          startCfi: 'epubcfi(/6/8)',
          endCfi: '',
          progress: .4,
        );
        if (replacesViewer) {
          generation++;
        } else {
          coordinator.handleRelocated(recent);
        }
        response.complete(
          EpubLocation(startCfi: 'epubcfi(/6/2)', endCfi: '', progress: .1),
        );
        await pending;
        expect(applied, replacesViewer ? isEmpty : [recent]);
      },
    );
  }
}
