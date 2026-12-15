import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/features/social/domain/entities/social.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';
import 'package:meu_acervo/features/social/presentation/controllers/social_controller.dart';

import 'social_controller_test.mocks.dart';

@GenerateMocks([SocialRepository])
void main() {
  test('expõe mensagem da falha e volta a aceitar operações', () async {
    final repository = MockSocialRepository();
    final controller = SocialController(repository);
    addTearDown(controller.dispose);
    when(repository.loadFeed(0, followingOnly: false))
        .thenThrow(const NetworkFailure());

    await controller.load();

    expect(controller.message, const NetworkFailure().message);
    expect(controller.busy, isFalse);
  });

  test(
    'atualiza comentários após adicionar e remover sem operação aninhada',
    () async {
      final repository = MockSocialRepository();
      var page = const SocialCommentPage(
        items: [
          SocialComment(
            id: 'comment-1',
            author: 'Leitora',
            message: 'Comentário inicial',
            own: false,
          ),
        ],
      );
      when(repository.loadComments('post-1', 0)).thenAnswer((_) async => page);
      when(repository.addComment('post-1', 'comment-2', 'Novo comentário'))
          .thenAnswer((_) async {});
      when(repository.removeComment('post-1', 'comment-1'))
          .thenAnswer((_) async {});

      final controller = CommentsController(repository, 'post-1');
      addTearDown(controller.dispose);

      await controller.load();
      expect(controller.comments.map((item) => item.id), ['comment-1']);

      page = const SocialCommentPage(
        items: [
          SocialComment(
            id: 'comment-1',
            author: 'Leitora',
            message: 'Comentário inicial',
            own: false,
          ),
          SocialComment(
            id: 'comment-2',
            author: 'Eu',
            message: 'Novo comentário',
            own: true,
          ),
        ],
      );
      await controller.addComment('comment-2', 'Novo comentário');

      expect(controller.comments.map((item) => item.id), [
        'comment-1',
        'comment-2',
      ]);
      expect(controller.busy, isFalse);

      page = const SocialCommentPage(
        items: [
          SocialComment(
            id: 'comment-2',
            author: 'Eu',
            message: 'Novo comentário',
            own: true,
          ),
        ],
      );
      await controller.removeComment('comment-1');

      expect(controller.comments.map((item) => item.id), ['comment-2']);
      expect(controller.busy, isFalse);
      verify(repository.loadComments('post-1', 0)).called(3);
    },
  );

  test(
    'carrega publicações próprias por páginas sem depender do feed comunitário',
    () async {
      final repository = MockSocialRepository();
      final first = SocialPost(
        id: 'post-1',
        author: 'Eu',
        authorId: 'account-1',
        caption: 'Primeira publicação',
        kind: 'manual',
        visibility: 'community',
        own: true,
        liked: false,
        likeCount: 0,
        commentCount: 0,
        following: false,
      );
      final second = SocialPost(
        id: 'post-2',
        author: 'Eu',
        authorId: 'account-1',
        caption: 'Segunda publicação',
        kind: 'manual',
        visibility: 'private',
        own: true,
        liked: false,
        likeCount: 0,
        commentCount: 0,
        following: false,
      );
      when(
        repository.loadOwnPosts(0),
      ).thenAnswer((_) async => SocialFeedPage(items: [first], nextOffset: 30));
      when(repository.loadOwnPosts(30))
          .thenAnswer((_) async => SocialFeedPage(items: [second]));
      final controller = SocialController(repository);
      addTearDown(controller.dispose);

      await controller.loadOwnPosts();
      expect(controller.ownPosts.map((post) => post.id), ['post-1']);
      expect(controller.ownPostsNextOffset, 30);
      await controller.loadOwnPosts(append: true);
      expect(controller.ownPosts.map((post) => post.id), ['post-1', 'post-2']);
      expect(controller.ownPostsNextOffset, isNull);
      expect(controller.ownPostsBusy, isFalse);
    },
  );

  test('carrega e salva até quatro livros em destaque', () async {
    final repository = MockSocialRepository();
    const featured = FeaturedWork(
      id: 'work-1',
      title: 'Livro em destaque',
      author: 'Autoria',
      position: 0,
    );
    when(repository.loadFeaturedWorks()).thenAnswer((_) async => [featured]);
    when(repository.loadFeaturedCandidates())
        .thenAnswer((_) async => [featured]);
    final selectedIds = ['work-1'];
    when(repository.saveFeaturedWorks(selectedIds))
        .thenAnswer((_) async => [featured]);
    final controller = SocialController(repository);
    addTearDown(controller.dispose);

    await controller.loadFeaturedProfile(loadCandidates: true);
    expect(controller.featuredWorks.single.id, 'work-1');
    expect(controller.featuredCandidates.single.id, 'work-1');
    await controller.saveFeaturedWorks(selectedIds);
    expect(controller.featuredWorks.single.title, 'Livro em destaque');
    expect(controller.featuredBusy, isFalse);
    verify(repository.saveFeaturedWorks(selectedIds)).called(1);
  });

}
