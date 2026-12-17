import 'package:meu_acervo/features/catalog/presentation/widgets/cover_options.dart';
import 'package:meu_acervo/features/catalog/data/book_cover_resolver.dart';
import 'package:meu_acervo/shared/widgets/collection_selector.dart';

import '../controllers/book_form_controller.dart';
import '../widgets/book_identity_fields.dart';

import 'package:meu_acervo/shared/widgets/shelf_selector.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;

import '../../data/cover_text.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../../catalog/data/book_lookup.dart';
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
  late final controller = BookFormController(
    widget.library,
    widget.selected.id,
    widget.locations,
  );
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
      final names = await controller.shelves(target);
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
      final data = await controller.recover();
      if (!mounted ||
          timer != null ||
          data == null ||
          _title.text.isNotEmpty ||
          _author.text.isNotEmpty ||
          code.text.isNotEmpty) {
        return;
      }
      _condition = data.condition;
      _quantity = data.quantity;
      final validDestination = widget.collections.any(
        (c) => c.id == data.destination,
      );
      if (validDestination) _destination = data.destination;
      meta = InventoryEditor(data.inventory);
      recovered = true;
      _title.text = data.title;
      _author.text = data.author;
      code.text = data.isbn;
      await _loadShelves(
        _destination,
        previous: validDestination ? data.location : '',
      );
      if (!mounted) return;
      setState(() => hint = 'Rascunho recuperado neste aparelho.');
    } catch (_) {}
  }

  void changed() {
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 500), saveDraft);
  }

  void saveDraft() {
    controller
        .save((
          condition: _condition,
          quantity: _quantity,
          destination: _destination,
          inventory: meta.result,
          title: _title.text,
          author: _author.text,
          location: _location.text,
          isbn: code.text,
        ))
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
  bool loading = false;
  String? hint;
  @override
  void initState() {
    super.initState();
    _lastCode = isbn13(code.text);
    code.addListener(_isbnChanged);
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

  String? _lastCode;
  bool _manual = false;
  void _isbnChanged() {
    final next = isbn13(code.text);
    if (next == _lastCode) return;
    setState(() {
      _lastCode = next;
      if (!_manual) _cover = null;
      hint = null;
    });
  }

  void _choose(Uint8List bytes) {
    setState(() {
      _manual = true;
      _cover = bytes;
    });
  }

  Future<void> _resolve(String isbn) async {
    if (_manual) return;
    try {
      final library = widget.library;
      final bytes = await BookCoverResolver.shared.resolve(
        isbn,
        custom: () => library.cover('isbn:$isbn'),
      );
      if (mounted && !_manual && isbn13(isbn) == _lastCode && bytes != null) {
        setState(() => _cover = bytes);
      }
    } catch (_) {
      /* A manual cover remains available offline. */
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
    unawaited(_resolve(isbn));
    final found = await controller.lookup(isbn);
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

      hint = 'Confira os dados antes de salvar.';
    });
  }

  late String _condition = widget.copy?.condition ?? '';
  int _quantity = 1;
  late final _title = TextEditingController(text: widget.original?.title);
  late final _author = TextEditingController(text: widget.original?.author);
  late final _location = TextEditingController(
    text: widget.locations.contains(widget.copy?.location)
        ? widget.copy?.location
        : '',
  );

  @override
  void dispose() {
    _lifecycle?.dispose();
    flushDraft();
    controller.dispose();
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
      if (bytes != null) _choose(bytes);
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
      if (mounted) _choose(bytes);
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
                  (_lastCode == isbn13(widget.original?.isbn ?? "")
                          ? widget.original
                          : null) ??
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
              CoverOptions(
                key: ValueKey(_lastCode),
                isbn: code.text,
                select: _choose,
              ),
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
              BookIdentityFields(
                title: _title,
                author: _author,
                code: code,
                readOnly: widget.seed != null,
                originalIsbn: widget.copy?.isbn,
                loading: loading,
                hint: hint,
                search: search,
              ),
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
                CollectionSelector(
                  options: {
                    for (final item in widget.collections) item.id: item.name,
                  },
                  value: _destination,
                  onChanged: (value) => _loadShelves(value),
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
                    cover: _manual ? _cover : null,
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
