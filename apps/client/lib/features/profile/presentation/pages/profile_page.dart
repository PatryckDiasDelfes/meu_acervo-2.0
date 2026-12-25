import '../widgets/profile_roles.dart';
import '../widgets/featured_work_card.dart';
import '../widgets/profile_identity_editor.dart';
import '../widgets/profile_cover_scope.dart';
import '../../../catalog/presentation/controllers/cover_previews_controller.dart';

import '../widgets/featured_works_dialog.dart';

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';
import 'package:meu_acervo/features/social/presentation/controllers/social_controller.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => SocialController(context.read<SocialRepository>())
      ..loadProfileIdentity()
      ..loadOwnPosts()
      ..loadFeaturedProfile(),
    child: const ProfileCoverScope(child: _ProfileContent()),
  );
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent();

  Future<void> _openAccountSettings(
    BuildContext context,
    SocialController social,
  ) async {
    await context.push('/conta');
    if (context.mounted) {
      await social.loadProfileIdentity();
    }
  }

  Future<void> _editFeatured(
    BuildContext context,
    SocialController social,
  ) async {
    await social.loadFeaturedProfile(loadCandidates: true);
    if (!context.mounted) return;
    if (social.featuredMessage != null) return;
    final selected = await showDialog<List<String>>(
      context: context,
      builder: (_) => ChangeNotifierProvider.value(
        value: context.read<CoverPreviewsController>(),
        child: FeaturedWorksDialog(
          candidates: social.featuredCandidates,
          initialIds: social.featuredWorks.map((work) => work.id).toList(),
        ),
      ),
    );
    if (context.mounted && selected != null) {
      await social.saveFeaturedWorks(selected);
    }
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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (session.session?.user.id case final owner?)
                        ProfileIdentityEditor(
                          key: ValueKey(owner),
                          session: session,
                          owner: owner,
                          name: display,
                          initials: initials,
                        )
                      else
                        Text(display, style: theme.textTheme.headlineSmall),
                      if (social.preferences != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          '${social.following.length} seguindo',
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                      if (session.session?.user.id case final owner?) ...[
                        const SizedBox(height: 12),
                        ProfileRoles(
                          key: ValueKey(('roles', owner, session.isAdmin)),
                          isAdmin: session.isAdmin,
                          isCatalogModerator: session.isCatalogModerator,
                          isSocialModerator: session.isSocialModerator,
                          isPremiumAdmin: session.isPremiumAdmin,
                        ),
                        if (session.isCatalogModerator)
                          TextButton.icon(
                            onPressed: () => context.push('/revisar-capas'),
                            icon: const Icon(LucideIcons.images),
                            label: const Text('Revisar capas'),
                          ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        onPressed: () => _openAccountSettings(context, social),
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
                LayoutBuilder(
                  builder: (context, constraints) => GridView.builder(
                    gridDelegate: FeaturedWorkCard.gridDelegate(
                      context,
                      constraints.maxWidth,
                    ),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: social.featuredWorks.length,
                    itemBuilder: (_, index) =>
                        FeaturedWorkCard(social.featuredWorks[index]),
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
