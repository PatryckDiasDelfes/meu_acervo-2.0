import '../widgets/social_dialogs.dart';
import '../widgets/activity_card.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/social/domain/entities/social.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';
import 'package:meu_acervo/features/social/presentation/controllers/social_controller.dart';

import 'package:meu_acervo/features/home/presentation/widgets/home_header.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

class SocialPage extends StatefulWidget {
  const SocialPage({super.key, this.home = false});

  final bool home;

  @override
  State<SocialPage> createState() => _SocialPageState();
}

class _SocialPageState extends State<SocialPage> {
  late final SocialController _controller;
  late final Future<String> _greeting;

  @override
  void initState() {
    super.initState();
    if (widget.home) {
      _greeting = HomeHeader.pickGreeting(context.read<SessionController>());
    }
    _controller = SocialController(context.read<SocialRepository>());
    _controller.addListener(_onUpdate);
    _controller.load();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onUpdate);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _dialog(
    String title, {
    SocialPost? post,
    bool preferences = false,
  }) async {
    final input = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => SocialForm(
        title: title,
        settings: preferences ? _controller.preferences : null,
        report: post != null,
      ),
    );
    if (input == null || !mounted) return;
    if (preferences) {
      await _controller.updatePreferences(
        input['displayName'] as String,
        input['automatic'] as bool,
      );
    } else if (post != null) {
      await _controller.reportPost(post.id, input['reason'] as String);
    } else {
      await _controller.createPost(
        const Uuid().v4(),
        input['caption'] as String,
        input['visibility'] as String,
      );
    }
  }

  Future<void> _block(String id, bool active) async {
    if (active) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Bloquear esta conta?'),
          content: const Text(
            'Vocês deixarão de ver as atividades um do outro no feed.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Bloquear'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    await _controller.toggleBlock(id, active);
  }

  Future<void> _openComments(SocialPost post) async {
    final repo = context.read<SocialRepository>();
    await showDialog<void>(
      context: context,
      builder: (_) => CommentsDialog(repository: repo, postId: post.id),
    );
    if (mounted) _controller.load();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final metadata = context
        .read<SessionController>()
        .session
        ?.user
        .appMetadata;
    final isModerator = metadata?['meu_acervo_social_moderator'] == true;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.home ? 'Meu Acervo' : 'Social'),
        actions: [
          IconButton(
            tooltip: 'Atualizar feed',
            onPressed: c.busy ? null : () => _controller.load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList.list(
                  children: [
                    if (widget.home) HomeHeader(greeting: _greeting),
                    if (!widget.home)
                      const PageIntro(
                        eyebrow: 'Comunidade literária',
                        title: 'Encontre sua próxima conversa',
                        description: 'Compartilhe leituras, descubra recomendações e acompanhe quem lê com você.',
                        icon: LucideIcons.users,
                      ),
                    if (isModerator)
                      SegmentedButton<bool>(
                        selected: {c.review},
                        segments: const [
                          ButtonSegment(value: false, label: Text('Feed')),
                          ButtonSegment(value: true, label: Text('Denúncias')),
                        ],
                        onSelectionChanged: c.busy
                            ? null
                            : (values) => _controller.switchView(values.single),
                      ),
                    if (c.busy) const LinearProgressIndicator(),
                    if (c.message case final message?)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(message),
                        ),
                      ),
                    if (c.review) ...[
                      if (!c.busy && c.reports.isEmpty)
                        const ListTile(
                          title: Text('Nenhuma denúncia pendente.'),
                        ),
                      for (final report in c.reports)
                        Card(
                          child: ListTile(
                            title: Text(report.caption),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(report.reason),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    OutlinedButton(
                                      onPressed: c.busy
                                          ? null
                                          : () => _controller.decideReport(
                                              report,
                                              'dismissed',
                                            ),
                                      child: const Text('Arquivar denúncia'),
                                    ),
                                    FilledButton(
                                      onPressed: c.busy
                                          ? null
                                          : () => _controller.decideReport(
                                              report,
                                              'hidden',
                                            ),
                                      child: const Text('Ocultar atividade'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ] else ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton(
                            onPressed: c.busy
                                ? null
                                : () => _dialog('Criar publicação'),
                            child: const Text('Nova publicação'),
                          ),
                          OutlinedButton(
                            onPressed: c.busy || c.preferences == null
                                ? null
                                : () => _dialog(
                                    'Preferências do Social',
                                    preferences: true,
                                  ),
                            child: const Text('Preferências'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<bool>(
                        selected: {c.followingOnly},
                        segments: const [
                          ButtonSegment(value: true, label: Text('Seguindo')),
                          ButtonSegment(
                            value: false,
                            label: Text('Comunidade'),
                          ),
                        ],
                        onSelectionChanged: c.busy
                            ? null
                            : (selection) => _controller.setFollowingOnly(
                                selection.single,
                              ),
                      ),
                      const SizedBox(height: 12),
                      if (c.following.isNotEmpty)
                        ExpansionTile(
                          title: const Text('Contas que sigo'),
                          children: [
                            for (final account in c.following)
                              ListTile(
                                title: Text(
                                  account.name ??
                                      'Conta ${account.id.substring(0, 8)}',
                                ),
                                trailing: TextButton(
                                  onPressed: c.busy
                                      ? null
                                      : () => _controller.unfollow(account.id),
                                  child: const Text('Deixar de seguir'),
                                ),
                              ),
                          ],
                        ),
                      if (c.blocks.isNotEmpty)
                        ExpansionTile(
                          title: const Text('Contas bloqueadas'),
                          children: [
                            for (final id in c.blocks)
                              ListTile(
                                title: Text('Conta ${id.substring(0, 8)}'),
                                trailing: TextButton(
                                  onPressed: c.busy
                                      ? null
                                      : () => _block(id, false),
                                  child: const Text('Desbloquear'),
                                ),
                              ),
                          ],
                        ),
                      if (!c.busy && c.message == null && c.feed.isEmpty)
                        const ListTile(
                          title: Text('Nenhuma atividade no feed.'),
                        ),
                    ],
                  ],
                ),
              ),
              if (!c.review)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.builder(
                    itemCount: c.feed.length,
                    itemBuilder: (_, i) => _activity(c.feed[i]),
                  ),
                ),
              if (!c.review && c.nextOffset != null)
                SliverToBoxAdapter(
                  child: TextButton(
                    onPressed: c.busy
                        ? null
                        : () => _controller.load(append: true),
                    child: const Text('Carregar mais atividades'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _activity(SocialPost post) => ActivityCard(
    key: ValueKey(post.id),
    post: post,
    controller: _controller,
    comments: () => _openComments(post),
    report: () => _dialog('Denunciar atividade', post: post),
    block: () => _block(post.authorId, true),
  );
}
