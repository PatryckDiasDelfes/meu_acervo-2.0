import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

/// Orquestra eventos de posição e carregamento de locations da engine EPUB.
///
/// A Page fornece os efeitos visuais e de domínio por callbacks; este
/// coordenador protege operações assíncronas contra eventos obsoletos.
class EpubReaderLocationCoordinator {
  EpubReaderLocationCoordinator({
    required this.isMounted,
    required this.viewerGeneration,
    required this.getCurrentLocation,
    required this.reconcilePosition,
    required this.displayCfi,
    required this.onRelocated,
    required this.onLocationReady,
    required this.initialCfi,
    this.onError,
  });

  final bool Function() isMounted;
  final int Function() viewerGeneration;
  final Future<EpubLocation> Function() getCurrentLocation;
  final Future<Map<String, dynamic>?> Function() reconcilePosition;
  final void Function(String cfi) displayCfi;
  final void Function(EpubLocation location) onRelocated;
  final void Function() onLocationReady;
  final String? initialCfi;
  final void Function(String message)? onError;

  bool isReady = false;
  bool _hasLocalNavigation = false;
  int _revision = 0;

  /// Registra uma navegação local e invalida reconciliações remotas pendentes.
  ///
  /// Deve ser chamado para toda relocação da engine, inclusive a primeira:
  /// a primeira posição observada também é uma decisão local do leitor e
  /// precisa prevalecer sobre uma resposta remota iniciada anteriormente.
  void registerLocalNavigation() {
    _hasLocalNavigation = true;
    _revision++;
  }

  void handleRelocated(EpubLocation location) {
    if (!isMounted()) return;
    registerLocalNavigation();
    onRelocated(location);
  }

  Future<void> reconcileRemotePosition() async {
    if (_hasLocalNavigation) return;
    final revision = _revision;
    final generation = viewerGeneration();
    try {
      final resolved = await reconcilePosition();
      if (!isMounted() ||
          resolved == null ||
          revision != _revision ||
          generation != viewerGeneration()) {
        return;
      }

      final remoteCfi = resolved['cfi'];
      if (remoteCfi is String &&
          remoteCfi.isNotEmpty &&
          remoteCfi != initialCfi) {
        displayCfi(remoteCfi);
      }
    } catch (error) {
      if (isMounted() &&
          revision == _revision &&
          generation == viewerGeneration()) {
        onError?.call('Não foi possível reconciliar a posição EPUB: $error');
      }
    }
  }

  Future<void> handleLocationsLoaded() async {
    if (!isMounted()) return;
    if (!isReady) {
      isReady = true;
      onLocationReady();
    }

    final generation = viewerGeneration();
    final revision = _revision;
    try {
      final location = await getCurrentLocation();
      if (!isMounted() ||
          generation != viewerGeneration() ||
          revision != _revision) {
        return;
      }
      handleRelocated(location);
    } catch (error) {
      if (isMounted() &&
          generation == viewerGeneration() &&
          revision == _revision) {
        onError?.call('Não foi possível atualizar a posição EPUB: $error');
      }
    }
  }
}
