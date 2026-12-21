import 'package:meu_acervo/core/errors/failure_mapper.dart';
import 'package:meu_acervo/features/social/data/datasources/social_remote_datasource.dart';
import 'package:meu_acervo/features/social/domain/entities/social.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';

class RestSocialRepository implements SocialRepository {
  RestSocialRepository(this._dataSource);
  final SocialRemoteDataSource _dataSource;

  @override
  Future<SocialFeedPage> loadFeed(
    int offset, {
    bool followingOnly = false,
  }) async {
    try {
      final data = await _dataSource.loadFeed(
        offset,
        followingOnly: followingOnly,
      );
      return SocialFeedPage(
        items: (data['items'] as List<dynamic>).map((item) {
          final p = item as Map<String, dynamic>;
          return SocialPost(
            id: p['id'] as String,
            author: p['author'] as String,
            authorId: p['authorId'] as String,
            caption: p['caption'] as String,
            kind: p['kind'] as String,
            visibility: p['visibility'] as String,
            own: p['own'] as bool,
            liked: p['liked'] == true,
            likeCount: (p['likeCount'] as num?)?.toInt() ?? 0,
            commentCount: (p['commentCount'] as num?)?.toInt() ?? 0,
            following: p['following'] == true,
            createdAt: DateTime.tryParse(p['createdAt'] as String? ?? ''),
          );
        }).toList(),
        nextOffset: data['nextOffset'] as int?,
      );
    } catch (e) {
      throw mapError(e);
    }
  }

  SocialFeedPage _feedPage(Map<String, dynamic> data) => SocialFeedPage(
    items: (data['items'] as List<dynamic>).map((item) {
      final p = item as Map<String, dynamic>;
      return SocialPost(
        id: p['id'] as String,
        author: p['author'] as String,
        authorId: p['authorId'] as String,
        caption: p['caption'] as String,
        kind: p['kind'] as String,
        visibility: p['visibility'] as String,
        own: p['own'] as bool,
        liked: p['liked'] == true,
        likeCount: (p['likeCount'] as num?)?.toInt() ?? 0,
        commentCount: (p['commentCount'] as num?)?.toInt() ?? 0,
        following: p['following'] == true,
        createdAt: DateTime.tryParse(p['createdAt'] as String? ?? ''),
      );
    }).toList(),
    nextOffset: data['nextOffset'] as int?,
  );

  List<FeaturedWork> _featured(List<dynamic> data) => data.map((item) {
    final work = item as Map<String, dynamic>;
    return FeaturedWork(
      id: work['id'] as String,
      title: work['title'] as String,
      author: work['author'] as String? ?? '',
      position: (work['position'] as num?)?.toInt(),
      editionId: work['editionId'] as String?,
      isbn: work['isbn'] as String?,
      externalCover: work['externalCover'] == true,
    );
  }).toList();

  @override
  Future<SocialFeedPage> loadOwnPosts(int offset) async {
    try {
      return _feedPage(await _dataSource.loadOwnPosts(offset));
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<FeaturedWork>> loadFeaturedWorks() async {
    try {
      return _featured(await _dataSource.loadFeaturedWorks());
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<FeaturedWork>> loadFeaturedCandidates() async {
    try {
      return _featured(await _dataSource.loadFeaturedCandidates());
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<FeaturedWork>> saveFeaturedWorks(List<String> workIds) async {
    try {
      return _featured(await _dataSource.saveFeaturedWorks(workIds));
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<SocialPreferences> loadPreferences() async {
    try {
      final data = await _dataSource.loadPreferences();
      return SocialPreferences(
        displayName: data['displayName'] as String? ?? '',
        automatic: data['automatic'] == true,
      );
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<String>> loadBlocks() async {
    try {
      final data = await _dataSource.loadBlocks();
      return data.cast<String>();
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<SocialFollowedAccount>> loadFollowing() async {
    try {
      final data = await _dataSource.loadFollowing();
      return data.map((item) {
        final a = item as Map<String, dynamic>;
        return SocialFollowedAccount(
          id: a['id'] as String,
          name: a['name'] as String?,
        );
      }).toList();
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> createPost(
    String postId,
    String caption,
    String visibility,
  ) async {
    try {
      await _dataSource.savePost(postId, caption, visibility);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> updatePreferences(String displayName, bool automatic) async {
    try {
      await _dataSource.savePreferences(displayName, automatic);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> toggleLike(String postId, bool active) async {
    try {
      await _dataSource.toggleLike(postId, active);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> toggleFollow(String accountId, bool active) async {
    try {
      await _dataSource.toggleFollow(accountId, active);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> toggleBlock(String accountId, bool active) async {
    try {
      await _dataSource.toggleBlock(accountId, active);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> toggleVisibility(String postId, String visibility) async {
    try {
      await _dataSource.updateVisibility(postId, visibility);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> reportPost(String postId, String reason) async {
    try {
      await _dataSource.reportPost(postId, reason);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<SocialCommentPage> loadComments(String postId, int offset) async {
    try {
      final data = await _dataSource.loadComments(postId, offset);
      return SocialCommentPage(
        items: (data['items'] as List<dynamic>).map((item) {
          final c = item as Map<String, dynamic>;
          return SocialComment(
            id: c['id'] as String,
            author: c['author'] as String,
            message: c['message'] as String,
            own: c['own'] == true,
          );
        }).toList(),
        nextOffset: data['nextOffset'] as int?,
      );
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> addComment(
    String postId,
    String commentId,
    String message,
  ) async {
    try {
      await _dataSource.addComment(postId, commentId, message);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> removeComment(String postId, String commentId) async {
    try {
      await _dataSource.removeComment(postId, commentId);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<List<ModerationReport>> loadModerationReports() async {
    try {
      final data = await _dataSource.loadModerationReports();
      return data.map((item) {
        final r = item as Map<String, dynamic>;
        return ModerationReport(
          activityId: r['activityId'] as String,
          reporterId: r['reporterId'] as String,
          caption: r['caption'] as String,
          reason: r['reason'] as String,
        );
      }).toList();
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> decideModerationReport(
    String activityId,
    String reporterId,
    String decision,
  ) async {
    try {
      await _dataSource.decideModerationReport(
        activityId,
        reporterId,
        decision,
      );
    } catch (e) {
      throw mapError(e);
    }
  }
}
