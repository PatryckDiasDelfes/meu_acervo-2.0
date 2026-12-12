import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';

import '../../data/guest_library.dart';
import '../widgets/book_cover.dart';

class BookFormPage extends StatefulWidget {
  const BookFormPage({
    super.key,
    this.copy,
    this.seed,
    required this.library,
    required this.selected,
    required this.locations,
    required this.collections,
  });
  final GuestCollection selected;
  final List<String> locations;
  final List<GuestCollection> collections;

  final GuestCopy? copy;
  final GuestCopy? seed;
  final GuestLibrary library;
  GuestCopy? get original => copy ?? seed;

  @override
  State<BookFormPage> createState() => _BookFormPageState();
}

class _BookFormPageState extends State<BookFormPage> {
  final _form = GlobalKey<FormState>();
  late String _destination = widget.selected.id;
  late String _isbn = widget.original?.isbn ?? '';
  late String _condition = widget.copy?.condition ?? '';
  int _quantity = 1;
  late final _title = TextEditingController(text: widget.original?.title);
  late final _author = TextEditingController(text: widget.original?.author);
  late final _location = TextEditingController(text: widget.copy?.location);

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _location.dispose();
    super.dispose();
  }

  Uint8List? _cover;
  Future<void> _pick() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 900,
        imageQuality: 85,
      );
      if (file == null) return;
      if (await file.length() > 2000000) throw const FormatException();
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => _cover = bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível abrir a capa. Escolha uma imagem de até 2 MB.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.copy == null ? 'Adicionar livro' : 'Editar exemplar'),
    ),
    body: SafeArea(
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: BookCover(
                  widget.library,
                  widget.original ??
                      const GuestCopy(
                        id: '',
                        title: '',
                        author: '',
                        location: '',
                      ),
                  width: 88,
                  preview: _cover,
                ),
              ),
              TextButton(onPressed: _pick, child: const Text('Alterar capa')),
              if (widget.copy != null) const Text('Organização deste exemplar'),
              const SizedBox(height: 10),
              TextFormField(
                controller: _title,
                readOnly: widget.seed != null,
                decoration: const InputDecoration(labelText: 'Título'),
                maxLength: 200,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Informe o título.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _author,
                readOnly: widget.seed != null,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Autor'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: _isbn,
                readOnly: widget.seed != null,
                decoration: const InputDecoration(labelText: 'ISBN (opcional)'),
                onChanged: (v) => _isbn = v.trim(),
                validator: (v) =>
                    _isbn.isNotEmpty && isbnCandidate(_isbn) == null
                    ? 'Confira o ISBN.'
                    : null,
              ),
              if (widget.copy == null)
                TextFormField(
                  initialValue: '1',
                  decoration: const InputDecoration(labelText: 'Quantidade'),
                  keyboardType: TextInputType.number,
                  onChanged: (v) => _quantity = int.tryParse(v) ?? 0,
                  validator: (_) => _quantity < 1 || _quantity > 1000
                      ? 'Use de 1 a 1.000.'
                      : null,
                ),
              const SizedBox(height: 12),
              if (widget.collections.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _destination,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Acervo'),
                  items: [
                    for (final item in widget.collections)
                      DropdownMenuItem(value: item.id, child: Text(item.name)),
                  ],
                  onChanged: (v) {
                    if (v != null && v != _destination) {
                      setState(() => _destination = v);
                      _location.clear();
                    }
                  },
                ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: _condition,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Estado de conservação',
                ),
                onChanged: (v) => _condition = v,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _location,
                maxLength: 120,
                decoration: InputDecoration(
                  labelText: 'Estante ou localização',
                  helperText: 'Digite um nome para criar uma estante.',
                  helperMaxLines: 2,
                  suffixIcon:
                      _destination == widget.selected.id &&
                          widget.locations.isNotEmpty
                      ? PopupMenuButton<String>(
                          tooltip: 'Usar estante existente',
                          onSelected: (value) => _location.text = value,
                          itemBuilder: (_) => [
                            for (final name in widget.locations)
                              PopupMenuItem(value: name, child: Text(name)),
                          ],
                        )
                      : null,
                ),
              ),
              if (widget.copy != null)
                const Text(
                  'A localização e a conservação valem apenas para este exemplar. A capa é compartilhada pela edição.',
                ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  if (!_form.currentState!.validate()) return;
                  Navigator.pop(context, (
                    cover: _cover,
                    destination: _destination,
                    quantity: _quantity,
                    book: GuestCopy(
                      id: widget.copy?.id ?? '',
                      isbn: _isbn,
                      condition: _condition,
                      title: _title.text.trim(),
                      author: _author.text.trim(),
                      location: _location.text,
                    ),
                  ));
                },
                child: Text(
                  widget.copy == null ? 'Salvar livro' : 'Salvar alterações',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
