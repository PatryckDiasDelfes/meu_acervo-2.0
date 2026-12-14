import 'package:meu_acervo/shared/widgets/shelf_selector.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;

import '../../data/cover_text.dart';

import 'dart:async';
import 'dart:convert';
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
  late List<String> _names = widget.locations;
  bool _loadingShelves = false;
  int _shelfRequest = 0;
  Future<void> _loadShelves(String target, {String previous = ''}) async {
    final request = ++_shelfRequest;
    setState(() {
      _destination = target;
      _names = [];
      _loadingShelves = true;
      _location.clear();
    });
    try {
      final names = target == widget.selected.id
          ? widget.locations
          : await widget.library.shelves(target);
      if (!mounted || request != _shelfRequest) return;
      setState(() {
        _names = names;
        if (names.contains(previous)) _location.text = previous;
      });
    } catch (_) {
      if (mounted && request == _shelfRequest) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível consultar as estantes.'),
          ),
        );
      }
    } finally {
      if (mounted && request == _shelfRequest) {
        setState(() => _loadingShelves = false);
      }
    }
  }

  Timer? timer;
  AppLifecycleListener? _lifecycle;
  bool recovered = false;
  void flushDraft() {
    if (timer?.isActive == true) {
      timer?.cancel();
      saveDraft();
    }
  }

  bool get draft => widget.original == null && widget.scan == null;
  Future<void> recover() async {
    try {
      final raw = await widget.library.preference(
        'draft:${widget.selected.id}',
      );
      if (!mounted ||
          timer != null ||
          raw == null ||
          raw.isEmpty ||
          _title.text.isNotEmpty ||
          _author.text.isNotEmpty ||
          code.text.isNotEmpty) {
        return;
      }
      final data = jsonDecode(raw);
      _condition = data['condition'] ?? '';
      _quantity = data['quantity'] ?? 1;
      if (widget.collections.any((c) => c.id == data['destination'])) {
        _destination = data['destination'];
      }
      meta = InventoryEditor(Inventory.fromJson(data['inventory'] ?? {}));
      recovered = true;
      _title.text = data['title'];
      _author.text = data['author'];
      code.text = data['isbn'];
      await _loadShelves(_destination, previous: data['location'] ?? '');
      if (!mounted) return;
      setState(() => hint = 'Rascunho recuperado neste aparelho.');
    } catch (_) {}
  }

  void changed() {
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 500), saveDraft);
  }

  void saveDraft() {
    final data = jsonEncode({
      'condition': _condition,
      'quantity': _quantity,
      'destination': _destination,
      'inventory': meta.result.toJson(),
      'title': _title.text,
      'author': _author.text,
      'location': _location.text,
      'isbn': code.text,
    });
    widget.library
        .setPreference('draft:${widget.selected.id}', data)
        .catchError((Object _) {
          if (mounted) {
            setState(() => hint = 'Não foi possível salvar o rascunho.');
          }
        });
  }

  final _form = GlobalKey<FormState>();
  late String _destination = widget.selected.id;
  late final code = TextEditingController(
    text: widget.scan ?? widget.original?.isbn,
  );
  late InventoryEditor meta = InventoryEditor(
    widget.copy?.inventory ?? const Inventory(),
  );
  final lookup = BookLookup(http.Client());
  bool loading = false;
  String? hint;
  @override
  void initState() {
    super.initState();
    if (draft) {
      _lifecycle = AppLifecycleListener(
        onInactive: flushDraft,
        onPause: flushDraft,
      );
      for (final field in [_title, _author, code, _location]) {
        field.addListener(changed);
      }
      recover();
    }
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
    _lifecycle?.dispose();
    flushDraft();
    lookup.close();
    code.dispose();
    _title.dispose();
    _author.dispose();
    _location.dispose();
    super.dispose();
  }

  Uint8List? _cover;
  Future<void> photograph() async {
    if (loading) return;
    setState(() => loading = true);
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1200,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (image == null || !mounted) return;
      final lines = await readCover(image.path);
      if (!mounted) return;
      final bytes = await image.length() <= 2000000
          ? await image.readAsBytes()
          : null;
      if (!mounted) return;
      final choice = await showModalBottomSheet<String>(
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
              for (final line in lines)
                ListTile(
                  title: Text(line),
                  subtitle: Text(
                    printedCode(line) == null
                        ? 'Usar como título'
                        : 'Consultar ISBN',
                  ),
                  onTap: () => Navigator.pop(ctx, line),
                ),
              if (bytes != null)
                TextButton(
                  onPressed: () => Navigator.pop(ctx, ''),
                  child: const Text('Usar apenas a fotografia'),
                ),
            ],
          ),
        ),
      );
      if (choice == null || !mounted) return;
      final isbn = printedCode(choice);
      if (bytes != null) _cover = bytes;
      if (isbn != null) {
        code.text = isbn;
        loading = false;
        await search();
      } else if (choice.isNotEmpty) {
        _title.text = choice;
      }
    } catch (_) {
      if (mounted) {
        hint =
            'Não foi possível ler a foto. Digite o título ou escaneie o ISBN.';
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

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
        onChanged: draft ? changed : null,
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
              if (!kIsWeb &&
                  widget.original == null &&
                  [
                    TargetPlatform.android,
                    TargetPlatform.iOS,
                  ].contains(defaultTargetPlatform))
                TextButton.icon(
                  onPressed: loading ? null : photograph,
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Ler texto da capa'),
                ),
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
                  key: ValueKey('quantity-$recovered'),
                  initialValue: _quantity.toString(),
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
                  key: ValueKey('destination-$recovered'),
                  initialValue: _destination,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Acervo'),
                  items: [
                    for (final item in widget.collections)
                      DropdownMenuItem(value: item.id, child: Text(item.name)),
                  ],
                  onChanged: (v) {
                    if (v != null && v != _destination) {
                      _loadShelves(v);
                    }
                  },
                ),
              const SizedBox(height: 10),
              TextFormField(
                key: ValueKey('condition-$recovered'),
                initialValue: _condition,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Estado de conservação',
                ),
                onChanged: (v) => _condition = v,
              ),
              const SizedBox(height: 10),
              ShelfSelector(
                options: {for (final name in _names) name: name},
                value: _location.text,
                loading: _loadingShelves,
                onChanged: (value) => setState(() => _location.text = value),
              ),
              InventoryFields(meta, key: ValueKey('inventory-$recovered')),
              if (widget.copy != null)
                const Text(
                  'A localização e a conservação valem apenas para este exemplar. A capa é compartilhada pela edição.',
                ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  if (_loadingShelves || !_form.currentState!.validate()) {
                    return;
                  }
                  final warning = meta.validate();
                  if (warning != null) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(warning)));
                    return;
                  }
                  if (draft) {
                    timer?.cancel();
                    saveDraft();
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
