import '../widgets/catalog_cover_requests.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';

import '../../data/datasources/contributions_remote_datasource.dart';
import '../controllers/contribution_queue_controller.dart';

export '../widgets/manual_edition_dialog.dart';

class ContributionsPage extends StatefulWidget {
  const ContributionsPage({super.key, required this.api});
  final AcervoApi api;

  @override
  State<ContributionsPage> createState() => _ContributionsPageState();
}

class _ContributionsPageState extends State<ContributionsPage> {
  late final _queue = ContributionQueueController(
    ContributionsRemoteDataSource(widget.api),
  );

  @override
  void initState() {
    super.initState();
    _queue.addListener(_refresh);
    _queue.load();
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _queue.dispose();
    super.dispose();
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
                  selected: {_queue.moderating},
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
                  onSelectionChanged: _queue.busy
                      ? null
                      : (values) => _queue.selectQueue(values.single),
                ),
              CatalogCoverRequests(
                key: ValueKey(_queue.moderating),
                api: widget.api,
                moderating: _queue.moderating,
              ),
              if (_queue.busy) const LinearProgressIndicator(),
              if (_queue.message case final error?)
                ListTile(
                  title: Text(error),
                  trailing: TextButton(
                    onPressed: _queue.busy ? null : _queue.load,
                    child: const Text('Tentar novamente'),
                  ),
                ),
              if (!_queue.busy &&
                  _queue.message == null &&
                  _queue.rows.isEmpty &&
                  _queue.corrections.isEmpty)
                const ListTile(title: Text('Nenhuma solicitação.')),
              for (final item in _queue.corrections)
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
                        if (_queue.moderating)
                          Wrap(
                            spacing: 8,
                            children: [
                              FilledButton(
                                onPressed: _queue.busy
                                    ? null
                                    : () => _queue.load(
                                        correction: item['id'] as String,
                                        decision: 'approved',
                                      ),
                                child: const Text('Aplicar correção'),
                              ),
                              OutlinedButton(
                                onPressed: _queue.busy
                                    ? null
                                    : () => _queue.load(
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
              for (final row in _queue.rows)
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
                        if (_queue.moderating)
                          Wrap(
                            spacing: 12,
                            children: [
                              FilledButton(
                                onPressed: _queue.busy
                                    ? null
                                    : () => _queue.load(
                                        work: row['workId'] as String,
                                        decision: 'approved',
                                      ),
                                child: const Text('Publicar no catálogo'),
                              ),
                              OutlinedButton(
                                onPressed: _queue.busy
                                    ? null
                                    : () => _queue.load(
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
