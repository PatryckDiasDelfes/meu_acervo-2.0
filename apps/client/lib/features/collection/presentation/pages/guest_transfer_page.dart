import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/repositories/library_repository.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/contributions/data/datasources/contributions_remote_datasource.dart';
import 'package:meu_acervo/features/contributions/data/repositories/rest_contributions_repository.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:meu_acervo/features/contributions/presentation/pages/contribution_page.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/guest_transfer.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';

class GuestTransferPage extends StatefulWidget {
  const GuestTransferPage({
    super.key,
    required this.library,
    required this.account,
    required this.api,
    required this.repository,
  });

  final GuestLibrary library;
  final String account;
  final AcervoApi api;
  final LibraryRepository repository;

  @override
  State<GuestTransferPage> createState() => _GuestTransferPageState();
}

class _GuestTransferPageState extends State<GuestTransferPage> {
  LibraryRepository get _remote => widget.repository;
  late final _transfer = GuestTransfer(widget.api);
  List<GuestCollection> _sources = [];
  List<GuestCopy> _copies = [];
  List<Acervo> _destinations = [];
  GuestCollection? _source;
  Acervo? _destination;
  final _editions = <String, Edition>{};
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await operation();
    } on LibraryFailure catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Não foi possível concluir. Seus exemplares locais continuam disponíveis.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() => _run(() async {
    final sources = await widget.library.collections();
    final destinations = await _remote.acervos();
    final copies = await widget.library.load(collectionId: sources.first.id);
    if (!mounted) return;
    setState(() {
      _sources = sources;
      _destinations = destinations;
      _source = sources.first;
      _destination = destinations.firstOrNull;
      _copies = copies;
      _editions.clear();
    });
  });

  Future<void> _pick(GuestCopy copy) => _run(() async {
    final selection = await showDialog<Edition>(
      context: context,
      builder: (_) => _EditionPicker(copy: copy, remote: _remote),
    );
    if (mounted && selection != null) {
      setState(() => _editions[copy.id] = selection);
    }
  });

  Future<void> _create(GuestCopy copy) => _run(() async {
    final edition = await showDialog<Edition>(
      context: context,
      builder: (_) => Provider<ContributionsRepository>.value(
        value: RestContributionsRepository(
          ContributionsRemoteDataSource(widget.api),
        ),
        child: ManualEditionDialog(initialTitle: copy.title),
      ),
    );
    if (mounted && edition != null) {
      setState(() => _editions[copy.id] = edition);
    }
  });

  Future<void> _preview() => _run(() async {
    final source = _source!;
    final destination = _destination!;
    final mapping = _editions.map((id, edition) => MapEntry(id, edition.id));
    for (final copy in _copies) {
      final edition = _editions[copy.id];
      final knownWork = copy.workId?.trim();
      if (edition != null &&
          knownWork != null &&
          knownWork.isNotEmpty &&
          knownWork.toLowerCase() != edition.workId.toLowerCase()) {
        throw const LibraryFailure(
          'A edição selecionada não corresponde à identidade de obra já vinculada ao exemplar.',
        );
      }
    }
    final counts = await _transfer.send(
      destination.id,
      _copies,
      mapping,
      preview: true,
    );
    if (!mounted) return;

    final matchReview = counts.possibleMatchItems
        .map((match) {
          final candidates = (match['candidates'] as List? ?? const [])
              .whereType<Map>()
              .map((candidate) {
                final title =
                    candidate['title']?.toString() ?? 'Título indisponível';
                final copyId = candidate['copyId']?.toString() ?? '';
                return '  • $title${copyId.isEmpty ? '' : ' (exemplar $copyId)'}';
              })
              .join('\n');
          return '• ${match['sourceTitle'] ?? 'Exemplar local'}\n'
              '${candidates.isEmpty ? '  Sem detalhes disponíveis.' : candidates}';
        })
        .join('\n\n');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirmar incorporação'),
        scrollable: true,
        content: Text(
          'Origem: ${source.name}\nConta: ${widget.account}\n'
          'Destino: ${destination.name}\n\n'
          '${counts.newItems} novos, ${counts.existingItems} já incorporados, '
          '${counts.possibleMatches} possíveis correspondências para revisão e '
          '${_copies.length - mapping.length} sem edição selecionada.\n\n'
          'Possíveis correspondências não serão descartadas: cada exemplar físico '
          'será preservado separadamente. A origem local continua intacta; '
          'localização, conservação e inventário selecionados serão copiados '
          'para o acervo da conta. As capas pessoais serão copiadas para a conta '
          'quando o exemplar ainda não tiver uma capa individual. '
          'As capas compartilhadas do catálogo serão preservadas.'
          '${matchReview.isEmpty ? '' : '\n\nCandidatos encontrados para revisão:\n$matchReview'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Incorporar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final canonicalWorks = {
      for (final entry in _editions.entries)
        if (entry.value.workId.trim().isNotEmpty) entry.key: entry.value.workId,
    };
    final result = await _transfer.send(
      destination.id,
      _copies,
      mapping,
      preview: false,
      readPersonalCover: widget.library.personalCoverFor,
    );
    final coverWarning = result.pendingCovers == 0
        ? ''
        : ' ${result.pendingCovers} capas continuam só neste dispositivo. '
              'Repita a incorporação neste acervo para tentar novamente.';
    var localWarning = '';
    try {
      if (canonicalWorks.isNotEmpty) {
        await widget.library.assignCanonicalWorkIds(source.id, canonicalWorks);
        _copies = await widget.library.load(collectionId: source.id);
      }
    } catch (_) {
      localWarning = ' A incorporação foi concluída, mas os vínculos locais não puderam ser atualizados.';
    }
    if (mounted) {
      setState(
        () => _message =
            '${result.newItems} incorporados, ${result.existingItems} já existentes. '
            '${result.possibleMatches} possíveis correspondências foram mantidas separadas.$coverWarning$localWarning',
      );
    }
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Incorporar acervo local')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const PageIntro(
          eyebrow: 'Migração de biblioteca',
          title: 'Incorporar acervo local',
          description: 'Revise seus exemplares neste dispositivo e associe cada um a uma edição da sua conta.',
          icon: Icons.library_add_outlined,
        ),
        Text('Conta: ${widget.account}'),
        if (_busy) const LinearProgressIndicator(),
        if (_message case final message?) Text(message),
        if (_sources.isEmpty && !_busy)
          TextButton(onPressed: _load, child: const Text('Tentar novamente')),
        if (_sources.isNotEmpty) ...[
          DropdownButtonFormField<GuestCollection>(
            initialValue: _source,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Acervo deste dispositivo',
            ),
            items: [
              for (final item in _sources)
                DropdownMenuItem(value: item, child: Text(item.name)),
            ],
            onChanged: _busy
                ? null
                : (source) {
                    if (source == null) return;
                    _run(() async {
                      final copies = await widget.library.load(
                        collectionId: source.id,
                      );
                      if (!mounted) return;
                      setState(() {
                        _source = source;
                        _copies = copies;
                        _editions.clear();
                      });
                    });
                  },
          ),
          DropdownButtonFormField<Acervo>(
            initialValue: _destination,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Acervo da conta'),
            items: [
              for (final item in _destinations)
                DropdownMenuItem(value: item, child: Text(item.name)),
            ],
            onChanged: _busy
                ? null
                : (value) => setState(() => _destination = value),
          ),
          if (_destinations.isEmpty)
            const Text('Crie um acervo na conta antes de incorporar.'),
          if (_copies.isEmpty) const Text('Este acervo local está vazio.'),
          for (final copy in _copies)
            Card(
              child: ListTile(
                title: Text(copy.title),
                subtitle: Text(
                  _editions[copy.id]?.label ?? 'Selecione uma edição',
                ),
                onTap: _busy ? null : () => _pick(copy),
                trailing: PopupMenuButton<String>(
                  enabled: !_busy,
                  onSelected: (action) {
                    if (action == 'criar') {
                      _create(copy);
                    } else {
                      setState(() => _editions.remove(copy.id));
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'criar',
                      child: Text('Cadastrar edição privada'),
                    ),
                    if (_editions.containsKey(copy.id))
                      const PopupMenuItem(
                        value: 'limpar',
                        child: Text('Ignorar na incorporação'),
                      ),
                  ],
                ),
              ),
            ),
          FilledButton(
            onPressed: !_busy && _destination != null && _editions.isNotEmpty
                ? _preview
                : null,
            child: const Text('Prévia'),
          ),
        ],
      ],
    ),
  );
}

class _EditionPicker extends StatefulWidget {
  const _EditionPicker({required this.copy, required this.remote});

  final GuestCopy copy;
  final LibraryRepository remote;

  @override
  State<_EditionPicker> createState() => _EditionPickerState();
}

class _EditionPickerState extends State<_EditionPicker> {
  late final _query = TextEditingController(text: widget.copy.title);
  late Future<List<Edition>> _results = _search();

  Future<List<Edition>> _search() async =>
      (await widget.remote.search(_query.text, null, 0)).items;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Escolher edição'),
    content: SizedBox(
      width: 390,
      height: 320,
      child: Column(
        children: [
          TextField(
            controller: _query,
            decoration: InputDecoration(
              labelText: 'Título, editora ou ISBN',
              suffixIcon: IconButton(
                tooltip: 'Buscar',
                icon: const Icon(Icons.search),
                onPressed: () => setState(() => _results = _search()),
              ),
            ),
            onSubmitted: (_) => setState(() => _results = _search()),
          ),
          Expanded(
            child: FutureBuilder<List<Edition>>(
              future: _results,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Text('Falha na busca. Tente novamente.');
                }
                final editions = snapshot.data ?? [];
                if (editions.isEmpty) {
                  return const Text('Nenhuma edição encontrada.');
                }
                return ListView(
                  children: [
                    for (final edition in editions)
                      ListTile(
                        title: Text(edition.title),
                        subtitle: Text(
                          [
                            edition.label,
                            ?edition.publisher,
                            ?edition.isbn,
                          ].join(' · '),
                        ),
                        onTap: () => Navigator.pop(context, edition),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
    ],
  );
}
