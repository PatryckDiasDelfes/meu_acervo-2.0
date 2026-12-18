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
    required this.onRelocated,
    required this.onLocationReady,
    this.onError,
  });

  final bool Function() isMounted;
  final int Function() viewerGeneration;
  final Future<EpubLocation> Function() getCurrentLocation;
  final void Function(EpubLocation location) onRelocated;
  final void Function() onLocationReady;
  final void Function(String message)? onError;

  bool isReady = false;
  int _revision = 0;

  void handleRelocated(EpubLocation location) {
    if (!isMounted()) return;
    _revision++;
    onRelocated(location);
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
