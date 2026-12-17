import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_location_coordinator.dart';

void main() {
  group('EpubReaderLocationCoordinator', () {
    late bool mounted;
    late int generation;
    late String? displayedCfi;
    late Map<String, dynamic>? remotePosition;
    late EpubReaderLocationCoordinator coordinator;

    setUp(() {
      mounted = true;
      generation = 1;
      displayedCfi = null;
      remotePosition = null;
      coordinator = EpubReaderLocationCoordinator(
        isMounted: () => mounted,
        viewerGeneration: () => generation,
        getCurrentLocation: () => Future<EpubLocation>.error(
          StateError('Não deve ser chamado neste teste'),
        ),
        reconcilePosition: () async => remotePosition,
        displayCfi: (cfi) => displayedCfi = cfi,
        onRelocated: (_) {},
        onLocationReady: () {},
        initialCfi: 'epubcfi(/6/2)',
      );
    });

    test('aplica posição remota diferente da posição inicial', () async {
      remotePosition = {'cfi': 'epubcfi(/6/8)'};

      await coordinator.reconcileRemotePosition();

      expect(displayedCfi, 'epubcfi(/6/8)');
    });

    test('não reposiciona quando o CFI remoto já é o inicial', () async {
      remotePosition = {'cfi': 'epubcfi(/6/2)'};

      await coordinator.reconcileRemotePosition();

      expect(displayedCfi, isNull);
    });

    test('ignora posição remota quando o widget já foi desmontado', () async {
      remotePosition = {'cfi': 'epubcfi(/6/8)'};
      mounted = false;

      await coordinator.reconcileRemotePosition();

      expect(displayedCfi, isNull);
    });

    test(
      'não inicia reconciliação remota após navegação local já observada',
      () async {
        var reconciliationCalls = 0;
        coordinator = EpubReaderLocationCoordinator(
          isMounted: () => mounted,
          viewerGeneration: () => generation,
          getCurrentLocation: () => Future<EpubLocation>.error(
            StateError('Não deve ser chamado neste teste'),
          ),
          reconcilePosition: () async {
            reconciliationCalls++;
            return {'cfi': 'epubcfi(/6/8)'};
          },
          displayCfi: (cfi) => displayedCfi = cfi,
          onRelocated: (_) {},
          onLocationReady: () {},
          initialCfi: null,
        );

        coordinator.registerLocalNavigation();
        await coordinator.reconcileRemotePosition();

        expect(reconciliationCalls, 0);
        expect(displayedCfi, isNull);
      },
    );

    test('ignora resposta remota após a primeira navegação local', () async {
      final response = Completer<Map<String, dynamic>?>();
      coordinator = EpubReaderLocationCoordinator(
        isMounted: () => mounted,
        viewerGeneration: () => generation,
        getCurrentLocation: () => Future<EpubLocation>.error(
          StateError('Não deve ser chamado neste teste'),
        ),
        reconcilePosition: () => response.future,
        displayCfi: (cfi) => displayedCfi = cfi,
        onRelocated: (_) {},
        onLocationReady: () {},
        initialCfi: null,
      );

      final reconciliation = coordinator.reconcileRemotePosition();
      // Simula a primeira relocation emitida pela engine enquanto o pedido
      // remoto ainda está em andamento.
      coordinator.registerLocalNavigation();
      response.complete({'cfi': 'epubcfi(/6/8)'});

      await reconciliation;

      expect(displayedCfi, isNull);
    });

    test('ignora resposta remota de uma geração antiga do viewer', () async {
      final response = Completer<Map<String, dynamic>?>();
      coordinator = EpubReaderLocationCoordinator(
        isMounted: () => mounted,
        viewerGeneration: () => generation,
        getCurrentLocation: () => Future<EpubLocation>.error(
          StateError('Não deve ser chamado neste teste'),
        ),
        reconcilePosition: () => response.future,
        displayCfi: (cfi) => displayedCfi = cfi,
        onRelocated: (_) {},
        onLocationReady: () {},
        initialCfi: null,
      );

      final reconciliation = coordinator.reconcileRemotePosition();
      generation++;
      response.complete({'cfi': 'epubcfi(/6/8)'});

      await reconciliation;

      expect(displayedCfi, isNull);
    });

    test(
      'não falha a sessão quando a reconciliação remota lança erro',
      () async {
        coordinator = EpubReaderLocationCoordinator(
          isMounted: () => mounted,
          viewerGeneration: () => generation,
          getCurrentLocation: () => Future<EpubLocation>.error(
            StateError('Não deve ser chamado neste teste'),
          ),
          reconcilePosition: () async => throw StateError('offline'),
          displayCfi: (cfi) => displayedCfi = cfi,
          onRelocated: (_) {},
          onLocationReady: () {},
          initialCfi: null,
        );

        await expectLater(coordinator.reconcileRemotePosition(), completes);
        expect(displayedCfi, isNull);
      },
    );
  });
}
