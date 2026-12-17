import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/features/social/domain/entities/social.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';
import 'package:meu_acervo/features/social/presentation/widgets/social_dialogs.dart';

class _Repo extends Fake implements SocialRepository {
  final ids = <String>[];
  @override
  Future<SocialCommentPage> loadComments(String postId, int offset) async {
    if (ids.length == 2) throw const NetworkFailure();
    return const SocialCommentPage(items: []);
  }

  @override
  Future<void> addComment(
    String postId,
    String commentId,
    String message,
  ) async {
    ids.add(commentId);
    if (ids.length == 1) throw const NetworkFailure();
  }
}

void main() {
  testWidgets(
    'reenvia comentário com mesmo id e distingue falha ao atualizar lista',
    (tester) async {
      final repo = _Repo();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CommentsDialog(repository: repo, postId: 'post'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Teste');
      await tester.tap(find.text('Comentar'));
      await tester.pumpAndSettle();
      expect(find.text('Teste'), findsOneWidget);
      await tester.tap(find.text('Comentar'));
      await tester.pumpAndSettle();
      expect(repo.ids, hasLength(2));
      expect(repo.ids.first, repo.ids.last);
      expect(find.text('Teste'), findsNothing);
    },
  );
}
