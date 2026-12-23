import 'package:material_ui/material_ui.dart';

import '../../../catalog/data/book_lookup.dart';
import '../../../catalog/presentation/pages/scan_page.dart';

class BookIdentityFields extends StatelessWidget {
  const BookIdentityFields({
    super.key,
    required this.title,
    required this.author,
    required this.code,
    required this.readOnly,
    required this.originalIsbn,
    required this.loading,
    required this.hint,
    required this.search,
  });
  final TextEditingController title, author, code;
  final bool readOnly, loading;
  final String? originalIsbn, hint;
  final Future<void> Function() search;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 10),
      TextFormField(
        controller: code,
        readOnly: readOnly,
        decoration: InputDecoration(
          labelText: 'ISBN (opcional)',
          suffixIcon: readOnly
              ? null
              : IconButton(
                  tooltip: 'Ler ISBN com a câmera',
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: loading
                      ? null
                      : () async {
                          final codes = await scanBooks(context);
                          if (context.mounted &&
                              codes != null &&
                              codes.isNotEmpty) {
                            code.text = codes.first;
                            await search();
                          }
                        },
                ),
        ),
        validator: (v) =>
            code.text.trim().isNotEmpty &&
                validIsbn(code.text) == null &&
                code.text != originalIsbn
            ? 'Confira o ISBN.'
            : null,
      ),
      if (!readOnly) ...[
        TextButton(
          onPressed: loading ? null : search,
          child: Text(loading ? 'Buscando…' : 'Buscar autor, título e capa'),
        ),
        if (hint != null) Semantics(liveRegion: true, child: Text(hint!)),
      ],
      const SizedBox(height: 10),
      TextFormField(
        controller: title,
        readOnly: readOnly,
        decoration: const InputDecoration(labelText: 'Título'),
        maxLength: 200,
        validator: (value) =>
            value == null || value.trim().isEmpty ? 'Informe o título.' : null,
      ),
      const SizedBox(height: 10),
      TextFormField(
        controller: author,
        readOnly: readOnly,
        maxLength: 200,
        decoration: const InputDecoration(labelText: 'Autor'),
      ),
    ],
  );
}
