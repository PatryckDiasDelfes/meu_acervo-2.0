import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/social/domain/entities/social.dart';
import 'package:meu_acervo/features/social/presentation/controllers/social_controller.dart';

class ActivityCard extends StatelessWidget {
  const ActivityCard({
    super.key,
    required this.post,
    required this.controller,
    required this.comments,
    required this.report,
    required this.block,
  });
  final SocialPost post;
  final SocialController controller;
  final VoidCallback comments, report, block;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    final private = post.visibility == 'private';
    final date = post.createdAt?.toLocal();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  child: Text(
                    post.author.trim().isEmpty
                        ? '?'
                        : post.author.trim().characters.first.toUpperCase(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.author,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        [
                          post.kind == 'reading' ? 'Leitura' : 'Publicação',
                          if (private) 'Privada',
                          if (date != null)
                            MaterialLocalizations.of(context)
                                .formatShortDate(date),
                        ].join(' · '),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(post.caption),
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: c.busy ? null : () => controller.toggleLike(post),
                  icon: Icon(
                    LucideIcons.heart,
                    color: post.liked
                        ? Theme.of(context).colorScheme.error
                        : null,
                  ),
                  label: Text(
                    '${post.liked ? 'Descurtir' : 'Curtir'} · ${post.likeCount}',
                  ),
                ),
                TextButton(
                  onPressed: c.busy ? null : comments,
                  child: Text('Comentários · ${post.commentCount}'),
                ),
                if (!post.own)
                  TextButton(
                    onPressed: c.busy
                        ? null
                        : () => controller.toggleFollow(post),
                    child: Text(post.following ? 'Deixar de seguir' : 'Seguir'),
                  ),
                if (post.own)
                  TextButton(
                    onPressed: c.busy
                        ? null
                        : () => controller.toggleVisibility(post),
                    child: Text(
                      private ? 'Publicar na comunidade' : 'Tornar privada',
                    ),
                  ),
                if (!post.own) ...[
                  TextButton(
                    onPressed: c.busy ? null : report,
                    child: const Text('Denunciar'),
                  ),
                  TextButton(
                    onPressed: c.busy ? null : block,
                    child: const Text('Bloquear'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
