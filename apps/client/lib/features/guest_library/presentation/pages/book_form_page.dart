import '../widgets/book_form_cover_section.dart';
import '../controllers/form_cover.dart';

import 'package:meu_acervo/shared/widgets/collection_selector.dart';

import '../controllers/book_form_controller.dart';
import '../widgets/book_identity_fields.dart';

import 'package:meu_acervo/shared/widgets/shelf_selector.dart';

import '../../data/cover_text.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../widgets/book_photo_review.dart';

import '../../../catalog/data/book_lookup.dart';
import '../../data/inventory.dart';
import '../controllers/inventory_controller.dart';
import '../widgets/inventory_fields.dart';

import '../../data/guest_library.dart';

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
    this.shelvesFor,
  });
  final GuestCollection selected;
  final List<String> locations;
  final Future<List<String>> Function(String)? shelvesFor;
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
    shelvesFor: widget.shelvesFor,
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
      _publisher.text = data.publisher;
      _editionLabel.text = data.editionLabel;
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
          publisher: _publisher.text,
          editionLabel: _editionLabel.text,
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
    _cover = FormCover(code.text);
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

  late final FormCover _cover;
  void _isbnChanged() {
    if (_cover.update(code.text)) setState(() => hint = null);
  }

  void _choose(Uint8List bytes, {bool photo = true}) {
    setState(() => _cover.choose(bytes, photo: photo));
  }

  Future<void> _resolve(String isbn) async {
    if (_cover.selection != null) return;
    try {
      final bytes = await controller.resolveCover(isbn);
      if (mounted && _cover.suggest(isbn, bytes)) {
        setState(() {});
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
      if (_publisher.text.isEmpty) _publisher.text = found.publisher;
      if (_editionLabel.text.isEmpty) _editionLabel.text = found.editionLabel;
      _reviewedIsbn = isbn;

      hint = 'Confira os dados antes de salvar.';
    });
  }

  late String _condition = widget.copy?.condition ?? '';
  int _quantity = 1;
  late final _title = TextEditingController(text: widget.original?.title);
  String? _reviewedIsbn;
  bool get _hasReview =>
      _reviewedIsbn != null && _reviewedIsbn == validIsbn(code.text);
  late final _publisher = TextEditingController(
    text: widget.original?.publisher,
  );
  late final _editionLabel = TextEditingController(
    text: widget.original?.editionLabel,
  );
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
    _publisher.dispose();
    _editionLabel.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> photograph() async {
    if (loading) return;
    setState(() => loading = true);
    try {
      final photo = await controller.photograph();
      if (!mounted || photo == null) return;
      final choice = await reviewBookPhoto(context, photo);
      final bytes = photo.bytes;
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

  Future<void> _pick({bool camera = false}) async {
    try {
      final bytes = await controller.pickCover(camera: camera);
      if (mounted && bytes != null) _choose(bytes);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException && error.message.isNotEmpty
                  ? error.message
                  : 'Não foi possível abrir a capa. Tente importar o arquivo.',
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
              BookIdentityFields(
                title: _title,
                author: _author,
                publisher: _publisher,
                editionLabel: _editionLabel,
                review: _hasReview,
                code: code,
                readOnly: widget.seed != null,
                originalIsbn: widget.copy?.isbn,
                loading: loading,
                hint: hint,
                search: search,
              ),
              const SizedBox(height: 12),
              BookFormCoverSection(
                library: widget.library,
                original: widget.original,
                cover: _cover,
                expanded: widget.copy != null,
                loading: loading,
                code: code,
                title: _title,
                author: _author,
                publisher: _publisher,
                pick: _pick,
                choose: _choose,
                photograph: photograph,
              ),
              if (widget.copy != null) const Text('Organização deste exemplar'),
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
              if (widget.seed == null && !_hasReview)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Edição e editora'),
                  children: [
                    BookEditorialFields(
                      editionLabel: _editionLabel,
                      publisher: _publisher,
                    ),
                  ],
                ),
              ExpansionTile(
                title: const Text('Inventário'),
                leading: const Icon(Icons.inventory_2_outlined),
                initiallyExpanded: widget.copy != null,
                maintainState: true,
                children: [
                  InventoryFields(
                    meta,
                    key: ValueKey('inventory-$recovered'),
                    defaultPaid: widget.copy == null && !recovered,
                    defaultValue: widget.copy == null && !recovered,
                  ),
                ],
              ),
              if (widget.copy != null)
                const Text(
                  'A localização e a conservação valem apenas para este exemplar. A capa é compartilhada pela edição.',
                ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    ),
    persistentFooterButtons: [
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _loadingShelves || loading
              ? null
              : () {
                  final invalid = _form.currentState!.validateGranularly();
                  if (invalid.isNotEmpty) {
                    Scrollable.ensureVisible(invalid.first.context);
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
                    cover: _cover.selection,
                    destination: _destination,
                    quantity: _quantity,
                    book: GuestCopy(
                      id: widget.copy?.id ?? '',
                      isbn: validIsbn(code.text) ?? code.text.trim(),
                      inventory: meta.result,
                      condition: _condition,
                      title: _title.text.trim(),
                      author: _author.text.trim(),
                      publisher: _publisher.text.trim(),
                      editionLabel: _editionLabel.text.trim(),
                      location: _location.text,
                    ),
                  ));
                },
          child: Text(
            widget.copy == null ? 'Salvar livro' : 'Salvar alterações',
          ),
        ),
      ),
    ],
  );
}
