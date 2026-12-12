import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

import '../../../catalog/data/book_lookup.dart';
import '../../../catalog/presentation/pages/scan_page.dart';
import '../../data/inventory.dart';
import '../controllers/inventory_controller.dart';
import '../widgets/inventory_fields.dart';

import '../../data/guest_library.dart';
import '../widgets/book_cover.dart';

class BookFormPage extends StatefulWidget {
  const BookFormPage({
    super.key,
    this.copy,
    this.scan,
    this.position,
    this.seed,
    required this.library,
    required this.selected,
    required this.locations,
    required this.collections,
  });
  final GuestCollection selected;
  final List<String> locations;
  final List<GuestCollection> collections;

  final String? scan, position;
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
  late final code = TextEditingController(
    text: widget.scan ?? widget.original?.isbn,
  );
  late final meta = InventoryEditor(
    widget.copy?.inventory ?? const Inventory(),
  );
  final lookup = BookLookup(http.Client());
  bool loading = false;
  String? hint;
  @override
  void initState() {
    super.initState();
    if (widget.scan != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) search();
      });
    }
  }

  Future<void> search() async {
    final isbn = validIsbn(code.text);
    if (isbn == null) {
      setState(() => hint = 'Confira o ISBN.');
      return;
    }
    if (loading) return;
    setState(() {
      loading = true;
      hint = null;
    });
    final found = await lookup.lookup(isbn);
    if (!mounted) return;
    setState(() {
      loading = false;
      if (isbn != validIsbn(code.text)) return;
      if (found == null) {
        hint = 'Sem resultado ou conexão. Preencha manualmente.';
        return;
      }
      if (_title.text.isEmpty) _title.text = found.title;
      if (_author.text.isEmpty) _author.text = found.author;
      _cover ??= found.cover;
      hint = 'Confira os dados antes de salvar.';
    });
  }

  late String _condition = widget.copy?.condition ?? '';
  int _quantity = 1;
  late final _title = TextEditingController(text: widget.original?.title);
  late final _author = TextEditingController(text: widget.original?.author);
  late final _location = TextEditingController(text: widget.copy?.location);

  @override
  void dispose() {
    lookup.close();
    code.dispose();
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
              if (widget.position != null) Text(widget.position!),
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
                controller: code,
                readOnly: widget.seed != null,
                decoration: InputDecoration(
                  labelText: 'ISBN (opcional)',
                  suffixIcon: widget.seed != null
                      ? null
                      : IconButton(
                          tooltip: 'Ler ISBN',
                          icon: const Icon(Icons.qr_code_scanner),
                          onPressed: loading
                              ? null
                              : () async {
                                  final codes = await scanBooks(context);
                                  if (mounted &&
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
                        code.text != widget.copy?.isbn
                    ? 'Confira o ISBN.'
                    : null,
              ),
              if (widget.seed == null) ...[
                TextButton(
                  onPressed: loading ? null : search,
                  child: Text(
                    loading ? 'Buscando…' : 'Buscar autor, título e capa',
                  ),
                ),
                if (hint != null) Text(hint!),
              ],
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
              InventoryFields(meta),
              if (widget.copy != null)
                const Text(
                  'A localização e a conservação valem apenas para este exemplar. A capa é compartilhada pela edição.',
                ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  if (!_form.currentState!.validate()) return;
                  final warning = meta.validate();
                  if (warning != null) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(warning)));
                    return;
                  }
                  Navigator.pop(context, (
                    cover: _cover,
                    destination: _destination,
                    quantity: _quantity,
                    book: GuestCopy(
                      id: widget.copy?.id ?? '',
                      isbn: validIsbn(code.text) ?? code.text.trim(),
                      inventory: meta.result,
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
