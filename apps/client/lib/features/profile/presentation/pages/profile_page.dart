import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';
import 'package:meu_acervo/features/social/presentation/controllers/social_controller.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        SocialController(context.read<SocialRepository>())..load(),
    child: const _ProfileContent(),
  );
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent();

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
    final ownPosts = social.feed.where((post) => post.own);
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
              Text('Minhas publicações', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              if (social.busy) const LinearProgressIndicator(),
              if (social.message case final message?)
                ListTile(
                  title: Text(message),
                  trailing: IconButton(
                    tooltip: 'Tentar novamente',
                    onPressed: social.load,
                    icon: const Icon(LucideIcons.refreshCw),
                  ),
                )
              else if (!social.busy && ownPosts.isEmpty)
                const ListTile(
                  leading: Icon(LucideIcons.messageSquare),
                  title: Text('Nenhuma publicação própria no feed carregado.'),
                ),
              for (final post in ownPosts)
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
              if (social.nextOffset != null)
                TextButton(
                  onPressed: social.busy
                      ? null
                      : () => social.load(append: true),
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
