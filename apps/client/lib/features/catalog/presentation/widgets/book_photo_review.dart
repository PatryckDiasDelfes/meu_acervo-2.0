import 'package:material_ui/material_ui.dart';

import '../../data/book_cover_picker.dart';
import '../../data/cover_text.dart' as cover_text;

String? printedCode(String line) => cover_text.printedCode(line);

Future<String?> reviewBookPhoto(BuildContext context, BookCoverPhoto photo) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          const ListTile(
            title: Text('Revisar fotografia'),
            subtitle: Text(
              'Escolha a linha do título ou um ISBN para consultar. A foto será usada como capa se tiver até 2 MB.',
            ),
          ),
          for (final line in photo.lines)
            ListTile(
              title: Text(line),
              subtitle: Text(
                printedCode(line) == null
                    ? 'Usar como título'
                    : 'Consultar ISBN',
              ),
              onTap: () => Navigator.pop(ctx, line),
            ),
          if (photo.bytes != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: const Text('Usar apenas a fotografia'),
            ),
        ],
      ),
    ),
  );
}
