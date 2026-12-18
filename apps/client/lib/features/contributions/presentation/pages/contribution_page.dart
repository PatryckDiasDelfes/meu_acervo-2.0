import 'package:meu_acervo/shared/widgets/form_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';

import 'package:meu_acervo/features/contributions/presentation/controllers/contributions_controller.dart';

class ManualEditionDialog extends StatefulWidget {
  const ManualEditionDialog({
    super.key,
    this.correction,
    this.initialTitle,
    this.initialIsbn,
    this.suggestion,
    this.initialCategory,
  });

  final Edition? correction;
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
  late final _label = TextEditingController(
    text:
        widget.correction?.label ??
        widget.suggestion?.isbn ??
        'Edição não informada',
  );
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
    final startText = _originalVolumeStart.text.trim();
    final endText = _originalVolumeEnd.text.trim();
    final start = int.tryParse(startText);
    final end = int.tryParse(endText);
    if ((startText.isEmpty != endText.isEmpty) ||
        (startText.isNotEmpty &&
            (start == null || end == null || start < 1 || end < start))) {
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
        label: _label.text.trim(),
        publisher: _publisher.text.trim(),
        isbn: _isbn.text.trim(),
        editorialFormat: _editorialFormat,
        editorialFormatLabel: _formatLabel.text.trim(),
        volumeNumber: _volumeNumber.text.trim(),
        originalVolumeStart: start,
        originalVolumeEnd: end,
      );
      if (mounted && edition != null) {
        Navigator.of(context).pop(edition);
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
      canPop: !c.busy,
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
                if (widget.suggestion != null)
                  const Text(
                    'Sugestão externa. Confira os dados da edição antes de salvar.',
                  ),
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
                _field(_label, 'Identificação da edição', 120, required: true),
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
                    title: const Text('Buscar capa pelo ISBN'),
                    subtitle: const Text(
                      'Consulta Google Books, Open Library e BrasilAPI quando a edição não tem capa própria.',
                    ),
                    value: _automaticCover,
                    onChanged: _attempted
                        ? null
                        : (v) => setState(() => _automaticCover = v),
                  ),
                ],
                if (c.error case final error?)
                  Semantics(liveRegion: true, child: Text(error)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: c.busy ? null : () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
          FilledButton(
            onPressed: c.busy ? null : _save,
            child: Text(
              c.busy
                  ? 'Salvando…'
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

class ContributionsPage extends StatefulWidget {
  const ContributionsPage({super.key, required this.api});
  final AcervoApi api;

  @override
  State<ContributionsPage> createState() => _ContributionsPageState();
}

class _ContributionsPageState extends State<ContributionsPage> {
  List<dynamic> _rows = [];
  List<dynamic> _corrections = [];
  String? _message;
  bool _busy = false;
  bool _moderating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({
    String? work,
    String? correction,
    String? decision,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (work != null && decision != null) {
        await widget.api.request(
          'catalog/contributions/$work/review',
          body: {'status': decision},
        );
      }
      if (correction != null && decision != null) {
        await widget.api.request(
          'catalog/contributions/corrections/$correction/review',
          body: {'status': decision},
        );
      }
      final suffix = _moderating ? '/moderation' : '';
      final results = await Future.wait([
        widget.api.request('catalog/contributions$suffix'),
        widget.api.request('catalog/contributions$suffix/corrections'),
      ]);
      _rows = results.first as List<dynamic>;
      _corrections = results.last as List<dynamic>;
    } on LibraryFailure catch (failure) {
      _message = failure.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final moderator =
        context
            .read<SessionController>()
            .session
            ?.user
            .appMetadata['meu_acervo_catalog_moderator'] ==
        true;

    return Scaffold(
      appBar: AppBar(title: const Text('Solicitações do catálogo')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const PageIntro(
                eyebrow: 'Catálogo colaborativo',
                title: 'Solicitações do catálogo',
                description: 'Acompanhe correções e publicações ou revise contribuições pendentes.',
                icon: Icons.fact_check_outlined,
              ),
              if (moderator)
                SegmentedButton<bool>(
                  selected: {_moderating},
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text('Minhas solicitações'),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Fila de moderação'),
                    ),
                  ],
                  onSelectionChanged: _busy
                      ? null
                      : (values) {
                          setState(() {
                            _moderating = values.single;
                            _rows = [];
                            _corrections = [];
                          });
                          _load();
                        },
                ),
              if (_busy) const LinearProgressIndicator(),
              if (_message case final error?)
                ListTile(
                  title: Text(error),
                  trailing: TextButton(
                    onPressed: _busy ? null : _load,
                    child: const Text('Tentar novamente'),
                  ),
                ),
              if (!_busy &&
                  _message == null &&
                  _rows.isEmpty &&
                  _corrections.isEmpty)
                const ListTile(title: Text('Nenhuma solicitação.')),
              for (final item in _corrections)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Correção · ${item['proposed']['title']}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        for (final (field, label) in [
                          ('title', 'Título'),
                          ('category', 'Categoria'),
                          ('label', 'Edição'),
                          ('publisher', 'Editora'),
                          ('isbn', 'ISBN'),
                        ])
                          if (item['previous'][field] !=
                              item['proposed'][field])
                            Text(
                              '$label · ${item['previous'][field] ?? 'Ausente'} → ${item['proposed'][field] ?? 'Ausente'}',
                            ),
                        Text(switch (item['status']) {
                          'approved' => 'Correção aplicada',
                          'rejected' => 'Correção recusada',
                          _ => 'Em análise',
                        }),
                        if (_moderating)
                          Wrap(
                            spacing: 8,
                            children: [
                              FilledButton(
                                onPressed: _busy
                                    ? null
                                    : () => _load(
                                        correction: item['id'] as String,
                                        decision: 'approved',
                                      ),
                                child: const Text('Aplicar correção'),
                              ),
                              OutlinedButton(
                                onPressed: _busy
                                    ? null
                                    : () => _load(
                                        correction: item['id'] as String,
                                        decision: 'rejected',
                                      ),
                                child: const Text('Recusar'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              for (final row in _rows)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row['title'] as String,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        for (final edition in row['editions'] as List<dynamic>)
                          Text(
                            [
                              edition['label'],
                              edition['publisher'],
                              edition['isbn'],
                            ].whereType<String>().join(' · '),
                          ),
                        Text(switch (row['status']) {
                          'approved' => 'Publicado',
                          'rejected' => 'Mantido em privado',
                          _ => 'Em análise',
                        }),
                        if (_moderating)
                          Wrap(
                            spacing: 12,
                            children: [
                              FilledButton(
                                onPressed: _busy
                                    ? null
                                    : () => _load(
                                        work: row['workId'] as String,
                                        decision: 'approved',
                                      ),
                                child: const Text('Publicar no catálogo'),
                              ),
                              OutlinedButton(
                                onPressed: _busy
                                    ? null
                                    : () => _load(
                                        work: row['workId'] as String,
                                        decision: 'rejected',
                                      ),
                                child: const Text('Manter privado'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
Formatted 1 file (1 changed) in 0.04 seconds.
