import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/social/domain/entities/social.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';
import 'package:meu_acervo/features/social/presentation/controllers/social_controller.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => SocialController(context.read<SocialRepository>())
      ..load()
      ..loadOwnPosts()
      ..loadFeaturedProfile(),
    child: const _ProfileContent(),
  );
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent();

  Future<void> _editFeatured(
    BuildContext context,
    SocialController social,
  ) async {
    await social.loadFeaturedProfile(loadCandidates: true);
    if (!context.mounted) return;
    if (social.featuredMessage != null) return;
    final selected = await showDialog<List<String>>(
      context: context,
      builder: (_) => _FeaturedWorksDialog(
        candidates: social.featuredCandidates,
        initialIds: social.featuredWorks.map((work) => work.id).toList(),
      ),
    );
    if (selected != null) await social.saveFeaturedWorks(selected);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final social = context.watch<SocialController>();
    final theme = Theme.of(context);
    final name = social.preferences?.displayName.trim();
    final display = name == null || name.isEmpty
        ? session.account?.split('@').first ?? 'Minha conta'
        : name;
    final initials = display
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();

    return Scaffold(
      appBar: AppBar(title: const Text('Meu perfil')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              PageIntro(
                eyebrow: 'Identidade literária',
                title: 'Seu perfil',
                description: 'Apresente sua trajetória de leitura e acompanhe suas publicações na comunidade.',
                icon: LucideIcons.userRound,
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 32,
                            backgroundColor: theme.colorScheme.secondary,
                            foregroundColor: theme.colorScheme.onSecondary,
                            child: Text(initials),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              display,
                              style: theme.textTheme.headlineSmall,
                            ),
                          ),
                        ],
                      ),
                      if (social.preferences != null) ...[
                        const SizedBox(height: 12),
                        Text('${social.following.length} seguindo'),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => context.push('/conta'),
                        icon: const Icon(LucideIcons.userRound),
                        label: const Text('Gerenciar perfil e conta'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Livros em destaque',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Editar livros em destaque',
                    onPressed: social.featuredBusy
                        ? null
                        : () => _editFeatured(context, social),
                    icon: const Icon(LucideIcons.pencil),
                  ),
                ],
              ),
              Text(
                'Escolha até quatro livros do seu acervo para representar sua identidade de leitor.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              if (social.featuredBusy) const LinearProgressIndicator(),
              if (social.featuredMessage case final message?)
                ListTile(
                  title: Text(message),
                  trailing: IconButton(
                    tooltip: 'Tentar novamente',
                    onPressed: social.featuredBusy
                        ? null
                        : social.loadFeaturedProfile,
                    icon: const Icon(LucideIcons.refreshCw),
                  ),
                )
              else if (!social.featuredBusy && social.featuredWorks.isEmpty)
                const Card(
                  child: ListTile(
                    leading: Icon(LucideIcons.bookOpen),
                    title: Text('Nenhum livro em destaque ainda.'),
                    subtitle: Text(
                      'Adicione até quatro livros que fazem parte do seu acervo.',
                    ),
                  ),
                )
              else
                for (final work in social.featuredWorks)
                  Card(
                    child: ListTile(
                      leading: const Icon(LucideIcons.bookOpen),
                      title: Text(work.title),
                      subtitle: work.author.isEmpty ? null : Text(work.author),
                    ),
                  ),
              const SizedBox(height: 24),
              Text('Minhas publicações', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              if (social.ownPostsBusy) const LinearProgressIndicator(),
              if (social.ownPostsMessage case final message?)
                ListTile(
                  title: Text(message),
                  trailing: IconButton(
                    tooltip: 'Tentar novamente',
                    onPressed: social.ownPostsBusy ? null : social.loadOwnPosts,
                    icon: const Icon(LucideIcons.refreshCw),
                  ),
                )
              else if (!social.ownPostsBusy && social.ownPosts.isEmpty)
                const ListTile(
                  leading: Icon(LucideIcons.messageSquare),
                  title: Text('Você ainda não publicou na comunidade.'),
                ),
              for (final post in social.ownPosts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text(post.caption),
                      subtitle: Text(
                        '${post.likeCount} curtidas · ${post.commentCount} comentários',
                      ),
                    ),
                  ),
                ),
              if (social.ownPostsNextOffset != null)
                TextButton(
                  onPressed: social.ownPostsBusy
                      ? null
                      : () => social.loadOwnPosts(append: true),
                  child: const Text('Carregar mais publicações'),
                ),
              TextButton.icon(
                onPressed: () => context.push('/social'),
                icon: const Icon(LucideIcons.users),
                label: const Text('Abrir comunidade'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedWorksDialog extends StatefulWidget {
  const _FeaturedWorksDialog({
    required this.candidates,
    required this.initialIds,
  });

  final List<FeaturedWork> candidates;
  final List<String> initialIds;

  @override
  State<_FeaturedWorksDialog> createState() => _FeaturedWorksDialogState();
}

class _FeaturedWorksDialogState extends State<_FeaturedWorksDialog> {
  late final List<String> selectedIds = [...widget.initialIds];

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Livros em destaque'),
    content: SizedBox(
      width: 480,
      height: 420,
      child: widget.candidates.isEmpty
          ? const Center(child: Text('Nenhum livro encontrado no seu acervo.'))
          : ListView(
              children: [
                for (final work in widget.candidates)
                  CheckboxListTile(
                    value: selectedIds.contains(work.id),
                    title: Text(work.title),
                    subtitle: work.author.isEmpty ? null : Text(work.author),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (checked) {
                      if (checked == true && selectedIds.length >= 4) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Você pode destacar no máximo quatro livros.',
                            ),
                          ),
                        );
                        return;
                      }
                      setState(() {
                        if (checked == true) {
                          selectedIds.add(work.id);
                        } else {
                          selectedIds.remove(work.id);
                        }
                      });
                    },
                  ),
              ],
            ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, selectedIds),
        child: const Text('Salvar seleção'),
      ),
    ],
  );
}
