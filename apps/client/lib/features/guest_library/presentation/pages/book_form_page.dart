import 'dart:async';
import 'dart:typed_data';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/book_list_controller.dart' show BookEdit;
import '../widgets/book_editor_section.dart';
import '../widgets/book_form_cover_section.dart';
import '../controllers/form_cover.dart';
import '../controllers/book_form_controller.dart';
import '../widgets/book_identity_fields.dart';
import '../../data/cover_text.dart';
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
    this.saveConnected,
    this.editMetadata,
    this.currentCover,
    this.removePersonalCover,
    this.locationLocked = false,
  });
  final GuestCollection selected;
  final List<String> locations;
  final Future<List<String>> Function(String)? shelvesFor;
  final List<GuestCollection> collections;
  final Future<void> Function(BookEdit)? saveConnected;
  final VoidCallback? editMetadata;
  final Widget? currentCover;
  final Future<void> Function()? removePersonalCover;
  final bool locationLocked;
  final String? scan, position;
  final GuestCopy? copy, seed;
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
    final original = (_destination, _names, _location.text);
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
        setState(() {
          _destination = original.$1;
          _names = original.$2;
          _location.text = original.$3;
        });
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

  bool _saving = false;
  bool get _editing => widget.copy != null;
  bool get _catalogEdition => widget.saveConnected != null;

  Future<void> _submit() async {
    if (_saving || loading || _loadingShelves) return;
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
    final result = (
      cover: _cover.selection,
      destination: _destination,
      quantity: _quantity,
      book: GuestCopy(
        id: widget.copy?.id ?? '',
        workId: widget.original?.workId,
        isbn: validIsbn(code.text) ?? code.text.trim(),
        inventory: meta.result,
        condition: _condition.trim(),
        title: _title.text.trim(),
        author: _author.text.trim(),
        publisher: _publisher.text.trim(),
        editionLabel: _editionLabel.text.trim(),
        location: _location.text,
      ),
    );
    if (widget.saveConnected case final save?) {
      setState(() => _saving = true);
      try {
        await save(result);
      } catch (error) {
        if (mounted) {
          final message = error is LibraryFailure
              ? error.message
              : 'Não foi possível concluir o salvamento. Tente novamente.';
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        }
        return;
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
    if (mounted) Navigator.pop(context, result);
  }

  Widget _organization() => BookOrganizationFields(
    collections: {for (final item in widget.collections) item.id: item.name},
    destination: _destination,
    locations: _names,
    location: _location.text,
    condition: _condition,
    recovering: recovered,
    loading: _loadingShelves,
    locked: widget.locationLocked,
    onDestination: _loadShelves,
    onLocation: (value) => setState(() => _location.text = value),
    onCondition: (value) => _condition = value,
  );

  Widget _identity() => BookIdentityFields(
    title: _title,
    author: _author,
    publisher: _publisher,
    editionLabel: _editionLabel,
    review: _hasReview,
    code: code,
    readOnly: widget.seed != null || _catalogEdition,
    originalIsbn: widget.copy?.isbn,
    loading: loading,
    hint: hint,
    search: search,
  );

  Widget _coverSection() => BookFormCoverSection(
    library: widget.library,
    original: widget.original,
    cover: _cover,
    expanded: false,
    loading: loading,
    code: code,
    title: _title,
    author: _author,
    publisher: _publisher,
    pick: _pick,
    choose: _choose,
    photograph: photograph,
    editor: _editing,
    currentCover: widget.currentCover,
    removePersonalCover: widget.removePersonalCover == null
        ? null
        : () async {
            await widget.removePersonalCover!();
            if (mounted) setState(_cover.clear);
          },
  );

  Widget _editorial() => BookEditorialFields(
    editionLabel: _editionLabel,
    publisher: _publisher,
    readOnly: _catalogEdition,
  );

  Widget _inventory({bool expanded = false}) => InventoryFields(
    meta,
    key: ValueKey('inventory-$recovered'),
    defaultPaid: !_editing && !recovered,
    defaultValue: !_editing && !recovered,
    expanded: expanded,
  );

  @override
  Widget build(BuildContext context) => BookFormLayout(
    editing: _editing,
    saving: _saving,
    submit: _loadingShelves || loading || _saving ? null : _submit,
    content: Form(
      key: _form,
      onChanged: draft ? changed : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.position != null) Text(widget.position!),
          if (_editing)
            BookEditorSections(
              identity: _identity(),
              cover: _coverSection(),
              organization: _organization(),
              inventory: _inventory(expanded: true),
              locationLocked: widget.locationLocked,
              editMetadata: widget.editMetadata,
              editorial: !_hasReview || _catalogEdition ? _editorial() : null,
            )
          else
            BookCreationSections(
              identity: _identity(),
              cover: _coverSection(),
              quantity: _quantity,
              recovering: recovered,
              onQuantity: (value) => _quantity = int.tryParse(value) ?? 0,
              organization: _organization(),
              editorial: widget.seed == null && !_hasReview
                  ? _editorial()
                  : null,
              inventory: _inventory(),
            ),
          const SizedBox(height: 14),
        ],
      ),
    ),
  );
}
