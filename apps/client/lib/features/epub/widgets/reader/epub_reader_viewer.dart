import 'package:material_ui/material_ui.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

/// Adaptador visual da engine EPUB para a página de leitura.
///
/// Não contém regras de sessão: apenas encaminha configuração e eventos
/// da engine para os callbacks pertencentes à camada de composição.
class EpubReaderViewer extends StatelessWidget {
  const EpubReaderViewer({
    super.key,
    required this.controller,
    required this.source,
    required this.initialCfi,
    required this.initialLocations,
    required this.displaySettings,
    required this.onEpubLoaded,
    required this.onLocationLoaded,
    required this.onLocationsGenerated,
    required this.onChaptersLoaded,
    required this.onTextSelected,
    required this.onDeselection,
    required this.onFootnoteTapped,
    required this.onRelocated,
    required this.onTouchDown,
    required this.onTouchUp,
    required this.onLoadError,
  });

  final EpubController controller;
  final EpubSource source;
  final String? initialCfi;
  final String? initialLocations;
  final EpubDisplaySettings displaySettings;
  final VoidCallback onEpubLoaded;
  final VoidCallback onLocationLoaded;
  final ValueChanged<String> onLocationsGenerated;
  final ValueChanged<List<EpubChapter>> onChaptersLoaded;
  final ValueChanged<EpubTextSelection> onTextSelected;
  final VoidCallback onDeselection;
  final ValueChanged<EpubFootnote> onFootnoteTapped;
  final ValueChanged<EpubLocation> onRelocated;
  final void Function(double x, double y) onTouchDown;
  final void Function(double x, double y) onTouchUp;
  final ValueChanged<dynamic> onLoadError;

  @override
  Widget build(BuildContext context) {
    return EpubViewer(
      epubController: controller,
      epubSource: source,
      initialCfi: initialCfi,
      initialLocations: initialLocations,
      displaySettings: displaySettings,
      onEpubLoaded: onEpubLoaded,
      onLocationLoaded: onLocationLoaded,
      onLocationsGenerated: onLocationsGenerated,
      onChaptersLoaded: onChaptersLoaded,
      onTextSelected: onTextSelected,
      onDeselection: onDeselection,
      onFootnoteTapped: onFootnoteTapped,
      onRelocated: onRelocated,
      onTouchDown: onTouchDown,
      onTouchUp: onTouchUp,
      onLoadError: onLoadError,
    );
  }
}
