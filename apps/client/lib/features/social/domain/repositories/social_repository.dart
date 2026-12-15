import 'package:meu_acervo/features/social/domain/entities/social.dart';

abstract interface class SocialRepository {
  Future<SocialFeedPage> loadFeed(int offset, {bool followingOnly = false});
  Future<SocialFeedPage> loadOwnPosts(int offset);
  Future<List<FeaturedWork>> loadFeaturedWorks();
  Future<List<FeaturedWork>> loadFeaturedCandidates();
  Future<List<FeaturedWork>> saveFeaturedWorks(List<String> workIds);
  Future<SocialPreferences> loadPreferences();
  Future<List<String>> loadBlocks();
  Future<List<SocialFollowedAccount>> loadFollowing();
  Future<void> createPost(String postId, String caption, String visibility);
  Future<void> updatePreferences(String displayName, bool automatic);
  Future<void> toggleLike(String postId, bool active);
  Future<void> toggleFollow(String accountId, bool active);
  Future<void> toggleBlock(String accountId, bool active);
  Future<void> toggleVisibility(String postId, String visibility);
  Future<void> reportPost(String postId, String reason);
  Future<SocialCommentPage> loadComments(String postId, int offset);
  Future<void> addComment(String postId, String commentId, String message);
  Future<void> removeComment(String postId, String commentId);
  Future<List<ModerationReport>> loadModerationReports();
  Future<void> decideModerationReport(
    String activityId,
    String reporterId,
    String decision,
  );
}
