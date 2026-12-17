import 'package:material_ui/material_ui.dart';

import 'dart:typed_data';

import '../widgets/epub_book_cover.dart';

Future<Map<String, dynamic>?> adjustCover(
  BuildContext context,
  Map current,
) async {
  var rotation = ((current['coverRotation'] as num?)?.toInt() ?? 0) % 4;
  var scale = ((current['coverScale'] as num?)?.toDouble() ?? 1.0)
      .clamp(1.0, 2.5)
      .toDouble();
  var x = ((current['coverX'] as num?)?.toDouble() ?? 0.0)
      .clamp(-1.0, 1.0)
      .toDouble();
  var y = ((current['coverY'] as num?)?.toDouble() ?? 0.0)
      .clamp(-1.0, 1.0)
      .toDouble();
  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, refresh) => AlertDialog(
        title: const Text('Ajustar capa'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 260,
                  width: 190,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: EpubBookCover(
                      bytes: current['cover'] as Uint8List?,
                      rotation: rotation,
                      scale: scale,
                      alignment: Alignment(x, y),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Text('Zoom / recorte')),
                    IconButton(
                      onPressed: () =>
                          refresh(() => rotation = (rotation + 3) % 4),
                      icon: const Icon(Icons.rotate_left),
                    ),
                    IconButton(
                      onPressed: () =>
                          refresh(() => rotation = (rotation + 1) % 4),
                      icon: const Icon(Icons.rotate_right),
                    ),
                  ],
                ),
                Slider(
                  value: scale,
                  min: 1,
                  max: 2.5,
                  onChanged: (v) => refresh(() => scale = v),
                ),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Posição horizontal'),
                ),
                Slider(
                  value: x,
                  min: -1,
                  max: 1,
                  onChanged: (v) => refresh(() => x = v),
                ),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Posição vertical'),
                ),
                Slider(
                  value: y,
                  min: -1,
                  max: 1,
                  onChanged: (v) => refresh(() => y = v),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Salvar ajuste'),
          ),
        ],
      ),
    ),
  );
  if (saved != true) return null;
  return {
    'coverRotation': rotation,
    'coverScale': scale,
    'coverX': x,
    'coverY': y,
  };
}
