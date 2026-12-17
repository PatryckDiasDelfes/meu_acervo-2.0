import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_system_controller.dart';

void main() {
  group('EpubReaderSystemController', () {
    test(
      'ignora teclas de volume quando a preferência está desativada',
      () async {
        var nextCalls = 0;
        final controller = EpubReaderSystemController(
          isWeb: false,
          supportsImmersiveMode: true,
          volumePageTurningEnabled: () => false,
          isPaginated: () => true,
          readerFailed: () => false,
          onNextPage: () => nextCalls++,
          onPreviousPage: () {},
        );

        await controller.handlePlatformCall(
          const MethodCall('volumeKey', 'next'),
        );

        expect(nextCalls, 0);
      },
    );

    test(
      'encaminha teclas de volume somente no modo paginado e ativo',
      () async {
        var nextCalls = 0;
        var previousCalls = 0;
        var paginated = true;
        var failed = false;
        final controller = EpubReaderSystemController(
          isWeb: false,
          supportsImmersiveMode: true,
          volumePageTurningEnabled: () => true,
          isPaginated: () => paginated,
          readerFailed: () => failed,
          onNextPage: () => nextCalls++,
          onPreviousPage: () => previousCalls++,
        );

        await controller.handlePlatformCall(
          const MethodCall('volumeKey', 'next'),
        );
        await controller.handlePlatformCall(
          const MethodCall('volumeKey', 'previous'),
        );
        paginated = false;
        await controller.handlePlatformCall(
          const MethodCall('volumeKey', 'next'),
        );
        paginated = true;
        failed = true;
        await controller.handlePlatformCall(
          const MethodCall('volumeKey', 'next'),
        );

        expect(nextCalls, 1);
        expect(previousCalls, 1);
      },
    );

    test(
      'restaura orientações do sistema quando o bloqueio é system',
      () async {
        List<DeviceOrientation>? applied;
        final controller = EpubReaderSystemController(
          isWeb: false,
          supportsImmersiveMode: false,
          volumePageTurningEnabled: () => false,
          isPaginated: () => false,
          readerFailed: () => false,
          onNextPage: () {},
          onPreviousPage: () {},
          setPreferredOrientations: (value) async {
            applied = value;
          },
        );

        await controller.applyOrientation(
          lock: EpubReaderOrientationLock.system,
          currentOrientation: Orientation.portrait,
        );

        expect(applied, DeviceOrientation.values);
      },
    );

    test('não tenta controlar orientação na Web', () async {
      var calls = 0;
      final controller = EpubReaderSystemController(
        isWeb: true,
        supportsImmersiveMode: false,
        volumePageTurningEnabled: () => false,
        isPaginated: () => false,
        readerFailed: () => false,
        onNextPage: () {},
        onPreviousPage: () {},
        setPreferredOrientations: (_) async {
          calls++;
        },
      );

      await controller.restoreOrientation();

      expect(calls, 0);
    });
  });
}
