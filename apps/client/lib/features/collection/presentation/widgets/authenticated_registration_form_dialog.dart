import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/features/catalog/domain/entities/book_registration_draft.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/data/isbn.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/book_identity_fields.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_options.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/manual_cover_actions.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/book_registration_form_layout.dart';
import 'package:meu_acervo/shared/widgets/collection_selector.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/authenticated_book_registration_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/shared/widgets/shelf_selector.dart';

class AuthenticatedRegistrationDialogResult {
  const AuthenticatedRegistrationDialogResult({required this.queued});

  final bool queued;
}

/// Authenticated counterpart of the visitor registration form.
///
/// The form returns the neutral draft; it never accesses visitor persistence.
class AuthenticatedRegistrationFormDialog extends StatefulWidget {
  const AuthenticatedRegistrationFormDialog({
    super.key,
    required this.edition,
    required this.library,
    required this.registration,
    required this.resolveEdition,
    this.initialInventory,
    this.editingCopyId,
  });

  final Edition edition;
  final LibraryController library;
  final AuthenticatedBookRegistrationController registration;
  final Future<Edition?> Function(
    String isbn, {
    required String title,
    required String author,
    required bool manual,
  }) resolveEdition;
  final Map<String, dynamic>? initialInventory;
  final String? editingCopyId;

  bool get isEditing => editingCopyId != null;

  @override
  State<AuthenticatedRegistrationFormDialog> createState() =>
      _AuthenticatedRegistrationFormDialogState();
}

class _AuthenticatedRegistrationFormDialogState
    extends State<AuthenticatedRegistrationFormDialog> {
  final _form = GlobalKey<FormState>();
  late Edition _edition = widget.edition;
  bool _lookupLoading = false;
  bool _manualEntryAvailable = false;
  String? _identityHint;
  late final _title = TextEditingController(text: _edition.title);
  late final _author = TextEditingController(text: _edition.author ?? '');
  late final _isbn = TextEditingController(text: _edition.isbn ?? '');
  late final _source = TextEditingController();
  late final _series = TextEditingController();
  late final _volume = TextEditingController();
  late final _total = TextEditingController();
  late final _paid = TextEditingController();
  late final _value = TextEditingController();
  late final _history = TextEditingController();
  late String _condition;
  late String _shelf;
  late String _date;
  int _quantity = 1;
  late String _destinationId;
  Uint8List? _cover;
  bool _saving = false;
  bool _checkingDestination = false;
  bool _loadingShelves = false;
  Map<String, String> _shelves = const {};
  int _shelfLoadVersion = 0;
  final String _operationId = const Uuid().v4();
  String? _attemptFingerprint;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialInventory ?? const <String, dynamic>{};
    _condition = initial['condition'] as String? ?? '';
    _shelf = '';
    _date = initial['date'] as String? ?? '';
    _destinationId = widget.library.selected?.id ?? '';
    _source.text = initial['source'] as String? ?? '';
    _series.text = initial['series'] as String? ?? '';
    _volume.text = (initial['volume'] as num?)?.toInt().toString() ?? '';
    _total.text = (initial['total'] as num?)?.toInt().toString() ?? '';
    _paid.text = _moneyText((initial['paid'] as num?)?.toInt() ?? 0);
    _value.text = _moneyText((initial['value'] as num?)?.toInt() ?? 0);
    _history.text = ((initial['history'] as List?) ?? const [])
        .whereType<String>()
        .join(String.fromCharCode(10));
    if (!widget.isEditing) _loadShelves(_destinationId);
  }

  String _moneyText(int cents) => cents <= 0
      ? ''
      : '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';

  Future<void> _loadShelves(String collectionId) async {
    final version = ++_shelfLoadVersion;
    if (collectionId.isEmpty) return;
    setState(() => _loadingShelves = true);
    try {
      final rows = await widget.registration.loadShelves(collectionId);
      if (!mounted ||
          version != _shelfLoadVersion ||
          _destinationId != collectionId) {
        return;
      }
      setState(() {
        _shelves = rows;
        if (_shelf.isNotEmpty && !rows.values.contains(_shelf)) _shelf = '';
      });
    } catch (_) {
      if (mounted && version == _shelfLoadVersion) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível carregar as estantes.'),
          ),
        );
      }
    } finally {
      if (mounted && version == _shelfLoadVersion) {
        setState(() => _loadingShelves = false);
      }
    }
  }

  Future<void> _searchIsbn() async {
    final isbn = validIsbn(_isbn.text);
    if (isbn == null) {
      setState(() => _identityHint = 'Confira o ISBN informado.');
      return;
    }
    if (_lookupLoading || _saving) return;
    setState(() {
      _lookupLoading = true;
      _identityHint = null;
      _manualEntryAvailable = false;
    });
    try {
      final edition = await widget.resolveEdition(
        isbn,
        title: _title.text,
        author: _author.text,
        manual: false,
      );
      if (!mounted) return;
      if (edition == null) {
        setState(() {
          _identityHint =
              'ISBN não encontrado. Você pode preencher os dados manualmente.';
          _manualEntryAvailable = true;
        });
      } else {
        _applyEdition(edition);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _identityHint =
              'Não foi possível consultar o ISBN. Você ainda pode preencher manualmente.';
          _manualEntryAvailable = true;
        });
      }
    } finally {
      if (mounted) setState(() => _lookupLoading = false);
    }
  }

  Future<void> _manualEntry() async {
    if (_lookupLoading || _saving) return;
    setState(() => _lookupLoading = true);
    try {
      final edition = await widget.resolveEdition(
        validIsbn(_isbn.text) ?? _isbn.text.trim(),
        title: _title.text,
        author: _author.text,
        manual: true,
      );
      if (mounted && edition != null) _applyEdition(edition);
    } catch (_) {
      if (mounted) {
        setState(() => _identityHint = 'Não foi possível abrir o cadastro manual.');
      }
    } finally {
      if (mounted) setState(() => _lookupLoading = false);
    }
  }

  void _applyEdition(Edition edition) {
    setState(() {
      _edition = edition;
      _title.text = edition.title;
      _author.text = edition.author ?? '';
      _isbn.text = edition.isbn ?? '';
      _identityHint = 'Edição identificada. Confira os dados antes de salvar.';
      _manualEntryAvailable = false;
      _cover = null;
    });
  }

  bool _different(String entered, String catalog) =>
      entered.trim().isNotEmpty &&
      entered.trim().toLowerCase() != catalog.trim().toLowerCase();

  int? _money(String value) {
    final raw = value.trim();
    if (raw.isEmpty) return 0;
    if (!RegExp(r'^\d{1,8}([,.]\d{1,2})?$').hasMatch(raw)) return null;
    final parts = raw.replaceAll(',', '.').split('.');
    return int.parse(parts.first) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
  }

  int? _integer(String value) {
    if (value.trim().isEmpty) return 0;
    return int.tryParse(value);
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(1800),
      lastDate: now,
      initialDate: _date.isEmpty ? now : DateTime.tryParse(_date) ?? now,
    );
    if (picked != null && mounted) {
      setState(() => _date = picked.toIso8601String().split('T').first);
    }
  }

  String? _validateMoney(String? value) => _money(value ?? '') == null
      ? 'Informe um valor válido, por exemplo 29,90.'
      : null;

  String? _validateInteger(String? value) {
    final number = _integer(value ?? '');
    if (number == null) return 'Use um número inteiro.';
    if (number < 0 || number > 10000) {
      return 'Informe um número entre 0 e 10.000.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving ||
        _lookupLoading ||
        _checkingDestination ||
        _loadingShelves ||
        !_form.currentState!.validate()) {
      return;
    }
    final volume = _integer(_volume.text)!;
    final total = _integer(_total.text)!;
    if ((_series.text.trim().isNotEmpty &&
            (volume < 1 ||
                volume > 10000 ||
                total < 0 ||
                total > 10000 ||
                (total > 0 && volume > total))) ||
        (_series.text.trim().isEmpty && (volume > 0 || total > 0))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Confira série, volume e total.')),
      );
      return;
    }

    final history = _history.text
        .split(String.fromCharCode(10))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
    if (history.length > 100 || history.any((entry) => entry.length > 500)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'O histórico aceita até 100 entradas de 500 caracteres cada.',
          ),
        ),
      );
      return;
    }
    final selected = widget.library.acervos
        .where((acervo) => acervo.id == _destinationId)
        .firstOrNull;
    if (selected == null) return;
    if (!widget.isEditing) {
      setState(() => _checkingDestination = true);
      try {
        final existing = await widget.library.editionCopies(
          selected,
          widget.edition,
          firstOnly: true,
        );
        if (!mounted || _destinationId != selected.id) return;
        if (existing.isNotEmpty) {
          final proceed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Edição já cadastrada'),
              content: Text(
                'Já existem exemplares de ${_edition.title} em ${selected.name}. Deseja adicionar mais?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Adicionar exemplar'),
                ),
              ],
            ),
          );
          if (!mounted || proceed != true) return;
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Não foi possível verificar os exemplares existentes. Tente novamente.',
              ),
            ),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _checkingDestination = false);
      }
    }
    var reviewApproved = false;
    final changedBibliography =
        _different(_title.text, _edition.title) ||
        _different(_author.text, _edition.author ?? '') ||
        _different(_isbn.text, _edition.isbn ?? '');
    if (changedBibliography) {
      final approved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirmar divergência bibliográfica'),
          content: const Text(
            'Os dados digitados diferem da edição selecionada. O cadastro continuará vinculado à edição do catálogo; estes valores não substituirão os metadados compartilhados. Para corrigir a edição, use o fluxo de correção do catálogo. Deseja continuar?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Revisar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirmar dados'),
            ),
          ],
        ),
      );
      if (!mounted || approved != true) return;
      reviewApproved = true;
    }
    final fingerprint = jsonEncode([
      selected.id,
      _edition.id,
      _title.text.trim(),
      _author.text.trim(),
      _isbn.text.trim(),
      widget.isEditing ? 1 : _quantity,
      _condition.trim(),
      _shelf,
      _series.text.trim(),
      volume,
      total,
      _money(_paid.text),
      _money(_value.text),
      _date,
      _source.text.trim(),
      history,
      _cover?.toList(),
      widget.editingCopyId,
    ]);
    if (_attemptFingerprint != null && _attemptFingerprint != fingerprint) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Este cadastro já iniciou uma operação. Para evitar duplicação, restaure os mesmos dados e tente novamente.',
          ),
        ),
      );
      return;
    }
    _attemptFingerprint ??= fingerprint;
    setState(() => _saving = true);
    try {
      final draft = BookRegistrationDraft(
        title: _title.text.trim(),
        author: _author.text.trim(),
        isbn: _isbn.text.trim(),
        destinationId: selected.id,
        shelf: _shelf,
        quantity: widget.isEditing ? 1 : _quantity,
        condition: _condition.trim(),
        inventory: RegistrationInventory(
          series: _series.text.trim(),
          volume: volume,
          total: total,
          paid: _money(_paid.text)!,
          value: _money(_value.text)!,
          date: _date,
          source: _source.text.trim(),
          history: history,
        ),
        coverBytes: _cover,
        operationId: _operationId,
        metadataOrigin: 'authenticated-form',
        bibliographicReviewApproved: reviewApproved,
        editingCopyId: widget.editingCopyId,
      );
      final result = await widget.registration.save(
        draft: draft,
        edition: _edition,
        registrationId: _operationId,
      );
      if (mounted) {
        Navigator.of(context)
            .pop(AuthenticatedRegistrationDialogResult(queued: result.queued));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.registration.error ?? 'Falha ao salvar: $error',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    for (final field in [
      _title,
      _author,
      _isbn,
      _source,
      _series,
      _volume,
      _total,
      _paid,
      _value,
      _history,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BookRegistrationFormLayout(
      title: widget.isEditing ? 'Editar exemplar' : 'Adicionar livro',
      body: SafeArea(
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Capa da edição'),
                ManualCoverActions(
                  maxBytes: 2000000,
                  enabled: !_saving,
                  select: (bytes) => setState(() => _cover = bytes),
                  identity: () => (
                    isbn: _isbn.text,
                    title: _title.text,
                    author: _author.text,
                    publisher: '',
                  ),
                ),
                ListenableBuilder(
                  listenable: Listenable.merge([_title, _author, _isbn]),
                  builder: (context, _) {
                    final (isbn, title, author) = (
                      _isbn.text,
                      _title.text,
                      _author.text,
                    );
                    return CoverOptions(
                      key: ValueKey((isbn, title, author)),
                      isbn: isbn,
                      title: title,
                      author: author,
                      selectManual: (bytes) => setState(() => _cover = bytes),
                      select: (bytes) {
                        if ((isbn, title, author) ==
                            (_isbn.text, _title.text, _author.text)) {
                          setState(() => _cover = bytes);
                        }
                      },
                    );
                  },
                ),
                if (_cover != null)
                  const Text('Capa personalizada selecionada.'),
                BookIdentityFields(
                  title: _title,
                  author: _author,
                  code: _isbn,
                  readOnly: widget.isEditing,
                  originalIsbn: _edition.isbn,
                  loading: _lookupLoading || _saving,
                  hint: _identityHint,
                  search: _searchIsbn,
                ),
                if (_manualEntryAvailable && !widget.isEditing)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _lookupLoading ? null : _manualEntry,
                      icon: const Icon(Icons.edit_note),
                      label: const Text('Preencher dados manualmente'),
                    ),
                  ),
                if (!widget.isEditing)
                  TextFormField(
                    initialValue: '1',
                    decoration: const InputDecoration(labelText: 'Quantidade'),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return n == null || n < 1 || n > 1000
                          ? 'Informe uma quantidade entre 1 e 1000.'
                          : null;
                    },
                    onChanged: (v) => _quantity = int.tryParse(v) ?? 0,
                  ),
                CollectionSelector(
                  options: {
                    for (final acervo in widget.library.acervos)
                      acervo.id: acervo.name,
                  },
                  value: _destinationId,
                  label: 'Acervo de destino',
                  busy: _saving || _checkingDestination || widget.isEditing,
                  onChanged: (value) {
                    setState(() {
                      _destinationId = value;
                      _shelf = '';
                      _shelves = const {};
                    });
                    _loadShelves(value);
                  },
                ),
                TextFormField(
                  initialValue: _condition,
                  decoration: const InputDecoration(
                    labelText: 'Estado de conservação',
                  ),
                  maxLength: 80,
                  onChanged: (v) => _condition = v,
                ),
                if (!widget.isEditing)
                  ShelfSelector(
                    options: _shelves,
                    value: _shelf,
                    loading: _loadingShelves,
                    onChanged: (value) => setState(() => _shelf = value),
                  ),
                const Divider(),
                const Text('Aquisição, valor e série'),
                TextFormField(
                  controller: _source,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Origem da aquisição',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event),
                  title: Text(_date.isEmpty ? 'Data da aquisição' : _date),
                  onTap: _saving ? null : _chooseDate,
                ),
                TextFormField(
                  controller: _paid,
                  decoration: const InputDecoration(
                    labelText: 'Preço pago por exemplar (R\$)',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: _validateMoney,
                ),
                TextFormField(
                  controller: _value,
                  decoration: const InputDecoration(
                    labelText: 'Avaliação por exemplar (R\$)',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: _validateMoney,
                ),
                TextFormField(
                  controller: _series,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Série'),
                ),
                TextFormField(
                  controller: _volume,
                  decoration: const InputDecoration(labelText: 'Volume'),
                  keyboardType: TextInputType.number,
                  validator: _validateInteger,
                ),
                TextFormField(
                  controller: _total,
                  decoration: const InputDecoration(
                    labelText: 'Total de volumes (opcional)',
                  ),
                  keyboardType: TextInputType.number,
                  validator: _validateInteger,
                ),
                TextFormField(
                  controller: _history,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Histórico de aquisição (uma entrada por linha)',
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _saving ||
                              _checkingDestination ||
                              _loadingShelves
                          ? null
                          : _save,
                      child: Text(
                        _saving
                            ? 'Salvando...'
                            : widget.isEditing
                            ? 'Salvar alterações'
                            : 'Salvar livro',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
