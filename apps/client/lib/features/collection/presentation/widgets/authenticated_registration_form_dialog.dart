import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/features/catalog/domain/entities/book_registration_draft.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/manual_cover_actions.dart';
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
    this.initialInventory,
    this.editingCopyId,
  });

  final Edition edition;
  final LibraryController library;
  final AuthenticatedBookRegistrationController registration;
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
  late final _title = TextEditingController(text: widget.edition.title);
  late final _author = TextEditingController(text: widget.edition.author ?? '');
  late final _isbn = TextEditingController(text: widget.edition.isbn ?? '');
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
                'Já existem exemplares de ${widget.edition.title} em ${selected.name}. Deseja adicionar mais?',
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
        _different(_title.text, widget.edition.title) ||
        _different(_author.text, widget.edition.author ?? '') ||
        _different(_isbn.text, widget.edition.isbn ?? '');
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
      widget.edition.id,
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
        edition: widget.edition,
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
    return AlertDialog(
      title: Text(
        widget.isEditing ? 'Editar exemplar' : 'Adicionar exemplar ao acervo',
      ),
      content: SizedBox(
        width: 560,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey(_destinationId),
                  initialValue: _destinationId.isEmpty ? null : _destinationId,
                  decoration: const InputDecoration(
                    labelText: 'Acervo de destino',
                  ),
                  items: [
                    for (final acervo in widget.library.acervos)
                      DropdownMenuItem(
                        value: acervo.id,
                        child: Text(acervo.name),
                      ),
                  ],
                  onChanged: _saving || widget.isEditing
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() {
                            _destinationId = value;
                            _shelf = '';
                            _shelves = const {};
                          });
                          _loadShelves(value);
                        },
                  validator: (value) => value == null || value.isEmpty
                      ? 'Escolha o acervo de destino.'
                      : null,
                ),
                TextFormField(
                  controller: _title,
                  readOnly: widget.isEditing,
                  decoration: const InputDecoration(labelText: 'Título'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Informe o título.'
                      : null,
                ),
                TextFormField(
                  controller: _author,
                  readOnly: widget.isEditing,
                  decoration: const InputDecoration(labelText: 'Autor'),
                ),
                TextFormField(
                  controller: _isbn,
                  readOnly: widget.isEditing,
                  decoration: const InputDecoration(labelText: 'ISBN'),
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
                TextFormField(
                  initialValue: _condition,
                  decoration: const InputDecoration(
                    labelText: 'Estado de conservação',
                  ),
                  maxLength: 80,
                  onChanged: (v) => _condition = v,
                ),
                if (!widget.isEditing) ...[
                  const SizedBox(height: 8),
                  ShelfSelector(
                    options: _shelves,
                    value: _shelf,
                    loading: _loadingShelves,
                    onChanged: (value) => setState(() => _shelf = value),
                  ),
                ],
                const SizedBox(height: 8),
                if (!widget.isEditing) const Text('Capa da edição'),
                if (!widget.isEditing)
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
                if (_cover != null)
                  const Text('Capa personalizada selecionada.'),
                const Divider(),
                const Text('Aquisição, valores e série'),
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
                  onTap: _chooseDate,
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
                  controller: _history,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Histórico de aquisição (uma entrada por linha)',
                  ),
                ),
                TextFormField(
                  controller: _total,
                  decoration: const InputDecoration(
                    labelText: 'Total de volumes (opcional)',
                  ),
                  keyboardType: TextInputType.number,
                  validator: _validateInteger,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving || _checkingDestination || _loadingShelves
              ? null
              : _save,
          child: Text(
            _saving
                ? 'Salvando...'
                : widget.isEditing
                ? 'Salvar alterações'
                : 'Salvar exemplar',
          ),
        ),
      ],
    );
  }
}
