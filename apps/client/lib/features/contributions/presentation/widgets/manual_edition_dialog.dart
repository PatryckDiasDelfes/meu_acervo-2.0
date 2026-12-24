import 'dart:typed_data';

import '../../../catalog/presentation/widgets/isbn_review.dart';
import '../../../catalog/presentation/widgets/manual_cover_actions.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/shared/widgets/form_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/features/catalog/data/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';

import 'package:meu_acervo/features/contributions/presentation/controllers/contributions_controller.dart';

import '../../domain/editorial_input.dart';

String _metadataSourceLabel(String source) => switch (source) {
  'open_library' => 'Open Library',
  'brasil_api' => 'Brasil API',
  'google_books' => 'Google Books',
  _ => source,
};

class ManualEditionDialog extends StatefulWidget {
  const ManualEditionDialog({
    super.key,
    this.correction,
    this.initialTitle,
    this.initialIsbn,
    this.suggestion,
    this.initialCategory,
    this.saveCover,
  });

  final Edition? correction;
  final Future<void> Function(Edition, Uint8List)? saveCover;
  final String? initialTitle, initialIsbn;
  final ExternalEdition? suggestion;
  final Category? initialCategory;

  @override
  State<ManualEditionDialog> createState() => _ManualEditionDialogState();
}

class _ManualEditionDialogState extends State<ManualEditionDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(
    text:
        widget.correction?.title ??
        widget.suggestion?.title ??
        widget.initialTitle,
  );
  late final _label = TextEditingController(text: widget.correction?.label);
  late final _publisher = TextEditingController(
    text: widget.correction?.publisher ?? widget.suggestion?.publisher,
  );
  late final _isbn = TextEditingController(
    text:
        widget.correction?.isbn ??
        widget.suggestion?.isbn ??
        widget.initialIsbn,
  );
  late final _author = TextEditingController(text: widget.suggestion?.author);
  late final _subtitle = TextEditingController(
    text: widget.suggestion?.subtitle,
  );
  late final _volumeNumber = TextEditingController(
    text: widget.suggestion?.volumeNumber,
  );
  late final _formatLabel = TextEditingController();
  late final _originalVolumeStart = TextEditingController(
    text: widget.suggestion?.originalVolumeStart?.toString(),
  );
  late final _originalVolumeEnd = TextEditingController(
    text: widget.suggestion?.originalVolumeEnd?.toString(),
  );
  EditorialFormat? _editorialFormat;
  bool _automaticCover = false;
  final _workId = const Uuid().v4();
  final _editionId = const Uuid().v4();
  late Category _category =
      widget.correction?.category ?? widget.initialCategory ?? Category.book;
  bool _attempted = false;
  bool _savingCover = false;
  Edition? _saved;
  Uint8List? _cover;
  String? _coverError;

  Future<void> _finishEdition(Edition edition) async {
    final bytes = _cover;
    final save = widget.saveCover;
    if (bytes != null && save != null) {
      setState(() {
        _savingCover = true;
        _coverError = null;
      });
      try {
        await save(edition, bytes);
      } catch (_) {
        if (mounted) {
          setState(() {
            _savingCover = false;
            _coverError =
                'Título salvo. Não foi possível gravar a capa privada.';
          });
        }
        return;
      }
    }
    if (mounted) Navigator.of(context).pop(edition);
  }

  late final ContributionsController _controller;

  @override
  void initState() {
    super.initState();
    _editorialFormat = widget.suggestion?.editorialFormat;
    _controller = ContributionsController(
      context.read<ContributionsRepository>(),
    );
    _controller.addListener(_onUpdate);
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onUpdate);
    _controller.dispose();
    _author.dispose();
    _title.dispose();
    _subtitle.dispose();
    _volumeNumber.dispose();
    _formatLabel.dispose();
    _originalVolumeStart.dispose();
    _originalVolumeEnd.dispose();
    _label.dispose();
    _publisher.dispose();
    _isbn.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_controller.busy || !_form.currentState!.validate()) return;
    final range = parseOriginalVolumes(
      _originalVolumeStart.text,
      _originalVolumeEnd.text,
    );
    if (range == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Informe uma abrangência original válida: início e fim.',
          ),
        ),
      );
      return;
    }
    setState(() => _attempted = true);
    final correction = widget.correction;
    if (correction == null) {
      final edition = await _controller.submitEdition(
        workId: _workId,
        editionId: _editionId,
        title: _title.text.trim(),
        subtitle: _subtitle.text.trim(),
        author: _author.text.trim(),
        externalCover: _automaticCover,
        category: _category,
        label: _label.text.trim().isEmpty
            ? 'Edição não informada'
            : _label.text.trim(),
        publisher: _publisher.text.trim(),
        isbn: _isbn.text.trim(),
        editorialFormat: _editorialFormat,
        editorialFormatLabel: _formatLabel.text.trim(),
        volumeNumber: _volumeNumber.text.trim(),
        originalVolumeStart: range.start,
        originalVolumeEnd: range.end,
      );
      if (mounted && edition != null) {
        _saved = edition;
        await _finishEdition(edition);
      }
    } else {
      final ok = await _controller.submitCorrection(
        workId: _workId,
        editionId: correction.id,
        title: _title.text.trim(),
        category: _category,
        label: _label.text.trim(),
        publisher: _publisher.text.trim(),
        isbn: _isbn.text.trim(),
      );
      if (mounted && ok) {
        Navigator.of(context).pop(correction);
      }
    }
  }

  Widget _field(
    TextEditingController controller,
    String name,
    int limit, {
    bool required = false,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: controller,
      enabled: !_attempted,
      maxLength: limit,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: name, counterText: ''),
      validator: (value) => required && (value ?? '').trim().isEmpty
          ? 'Preencha este campo.'
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return PopScope(
      canPop: !c.busy && !_savingCover,
      child: FormScreen(
        busy: c.busy,
        title: Text(
          widget.correction == null
              ? 'Cadastrar título manualmente'
              : 'Sugerir correção',
        ),
        content: SizedBox(
          width: 460,
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageIntro(
                  eyebrow: 'Dados bibliográficos',
                  title: widget.correction == null
                      ? 'Cadastrar edição'
                      : 'Sugerir correção',
                  description: widget.correction == null
                      ? 'Cadastre um título privado e informe os dados da edição.'
                      : 'Proponha ajustes que serão avaliados antes de atualizar o catálogo.',
                  icon: Icons.menu_book_outlined,
                ),
                Text(
                  widget.correction == null
                      ? 'O título fica disponível apenas na sua conta.'
                      : 'O catálogo é atualizado após aprovação. Alterações no título ou na categoria afetam todas as edições desta obra.',
                ),
                if (widget.suggestion != null) ...[
                  IsbnReview({
                    'Autor': _author,
                    'Editora': _publisher,
                    'Edição': _label,
                  }),
                  if (widget.suggestion!.metadataSources.isNotEmpty)
                    Text(
                      'Fontes que retornaram dados: ${widget.suggestion!.metadataSources.map(_metadataSourceLabel).join(', ')}',
                    ),
                ],
                const SizedBox(height: 14),
                _field(_title, 'Título', 250, required: true),
                if (widget.correction == null)
                  _field(_subtitle, 'Subtítulo (opcional)', 250),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DropdownButtonFormField<Category>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Categoria'),
                    items: [
                      for (final value in Category.values)
                        DropdownMenuItem(
                          value: value,
                          child: Text(value.singular),
                        ),
                    ],
                    onChanged: _attempted
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _category = value);
                            }
                          },
                  ),
                ),
                _field(
                  _label,
                  'Identificação da edição',
                  120,
                  required: widget.correction != null,
                ),
                _field(_publisher, 'Editora', 160),
                _field(_isbn, 'ISBN, se houver', 32),
                if (widget.correction == null) ...[
                  _field(_author, 'Autor', 200),
                  const SizedBox(height: 4),
                  Text(
                    'Formato editorial',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  DropdownButtonFormField<EditorialFormat?>(
                    initialValue: _editorialFormat,
                    decoration: const InputDecoration(
                      labelText: 'Formato identificado pela API ou preenchido manualmente',
                    ),
                    items: [
                      const DropdownMenuItem<EditorialFormat?>(
                        value: null,
                        child: Text('Não identificado'),
                      ),
                      for (final format in EditorialFormat.values)
                        DropdownMenuItem<EditorialFormat?>(
                          value: format,
                          child: Text(switch (format) {
                            EditorialFormat.standard => 'Volume convencional',
                            EditorialFormat.twoInOne => '2 em 1',
                            EditorialFormat.threeInOne => '3 em 1',
                            EditorialFormat.omnibus => 'Omnibus',
                            EditorialFormat.remix => 'Remix',
                            EditorialFormat.special => 'Edição especial',
                            EditorialFormat.box => 'Box',
                            EditorialFormat.other => 'Outro formato',
                          }),
                        ),
                    ],
                    onChanged: _attempted
                        ? null
                        : (value) => setState(() => _editorialFormat = value),
                  ),
                  if (_editorialFormat == EditorialFormat.other)
                    _field(
                      _formatLabel,
                      'Descreva o formato',
                      80,
                      required: true,
                    ),
                  _field(_volumeNumber, 'Número da edição comercial', 32),
                  Row(
                    children: [
                      Expanded(
                        child: _field(
                          _originalVolumeStart,
                          'Volume original inicial',
                          5,
                          keyboard: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _field(
                          _originalVolumeEnd,
                          'Volume original final',
                          5,
                          keyboard: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const Text(
                    'A numeração da edição comercial é independente da abrangência dos volumes originais. Deixe a abrangência vazia quando não se aplicar.',
                  ),
                  SwitchListTile(
                    title: const Text('Buscar capas em fontes externas'),
                    subtitle: const Text(
                      'Permite consultar Google Books, Open Library e BrasilAPI por ISBN ou por título, autor e editora.',
                    ),
                    value: _automaticCover,
                    onChanged: _attempted
                        ? null
                        : (v) => setState(() => _automaticCover = v),
                  ),
                ],
                if (widget.saveCover != null &&
                    widget.correction == null &&
                    !_attempted) ...[
                  if (_cover case final preview?)
                    Image.memory(preview, height: 110, fit: BoxFit.contain),
                  ManualCoverActions(
                    maxBytes: 2000000,
                    select: (bytes) => setState(() => _cover = bytes),
                    identity: () => (
                      isbn: _isbn.text,
                      title: _title.text,
                      author: _author.text,
                      publisher: _publisher.text,
                    ),
                  ),
                ],
                if (_coverError case final error?) Text(error),
                if (c.error case final error?)
                  Semantics(liveRegion: true, child: Text(error)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: c.busy || _savingCover
                ? null
                : () => Navigator.pop(context, _saved),
            child: Text(_saved == null ? 'Fechar' : 'Continuar sem capa'),
          ),
          FilledButton(
            onPressed: c.busy || _savingCover
                ? null
                : () => _saved == null ? _save() : _finishEdition(_saved!),
            child: Text(
              c.busy || _savingCover
                  ? 'Salvando…'
                  : _saved != null
                  ? 'Tentar salvar capa'
                  : widget.correction == null
                  ? 'Salvar título privado'
                  : 'Enviar sugestão',
            ),
          ),
        ],
      ),
    );
  }
}

// ── ContributionsPage ─────────────────────────────────────────────────────────
