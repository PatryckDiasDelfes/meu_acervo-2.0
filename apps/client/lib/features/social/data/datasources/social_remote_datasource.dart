import 'package:meu_acervo/core/network/acervo_api.dart';

class SocialRemoteDataSource {
  SocialRemoteDataSource(this._api);
  final AcervoApi _api;

  Future<Map<String, dynamic>> loadFeed(
    int offset, {
    bool followingOnly = false,
  }) async {
    return await _api.request(
      'social/feed',
      query: {'offset': '$offset', if (followingOnly) 'scope': 'following'},
    ) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> loadOwnPosts(int offset) async {
    return await _api.request('social/posts/mine', query: {'offset': '$offset'})
        as Map<String, dynamic>;
  }

  Future<List<dynamic>> loadFeaturedWorks() async {
    final result =
        await _api.request('social/profile/featured') as Map<String, dynamic>;
    return result['items'] as List<dynamic>;
  }

  Future<List<dynamic>> loadFeaturedCandidates() async {
    final result = await _api.request(
      'social/profile/featured/candidates',
    ) as Map<String, dynamic>;
    return result['items'] as List<dynamic>;
  }

  Future<List<dynamic>> saveFeaturedWorks(List<String> workIds) async {
    final result = await _api.request(
      'social/profile/featured',
      body: {'workIds': workIds},
    ) as Map<String, dynamic>;
    return result['items'] as List<dynamic>;
  }

  Future<Map<String, dynamic>> loadPreferences() async {
    return await _api.request('social/preferences') as Map<String, dynamic>;
  }

  Future<List<dynamic>> loadBlocks() async {
    return await _api.request('social/blocks') as List<dynamic>;
  }

  Future<List<dynamic>> loadFollowing() async {
    return await _api.request('social/following') as List<dynamic>;
  }

  Future<void> savePost(
    String postId,
    String caption,
    String visibility,
  ) async {
    await _api.request(
      'social/posts/$postId',
      body: {'caption': caption, 'visibility': visibility},
    );
  }

  Future<void> savePreferences(String displayName, bool automatic) async {
    await _api.request(
      'social/preferences',
      body: {'displayName': displayName, 'automatic': automatic},
    );
  }

  Future<void> toggleLike(String postId, bool active) async {
    await _api.request('social/posts/$postId/like', body: {'active': active});
  }

  Future<void> toggleFollow(String accountId, bool active) async {
    await _api.request('social/following/$accountId', body: {'active': active});
  }

  Future<void> toggleBlock(String accountId, bool active) async {
    await _api.request('social/blocks/$accountId', body: {'active': active});
  }

  Future<void> updateVisibility(String postId, String visibility) async {
    await _api.request(
      'social/posts/$postId/visibility',
      body: {'visibility': visibility},
    );
  }

  Future<void> reportPost(String postId, String reason) async {
    await _api.request('social/posts/$postId/report', body: {'reason': reason});
  }

  Future<Map<String, dynamic>> loadComments(String postId, int offset) async {
    return await _api.request(
      'social/posts/$postId/comments',
      query: {'offset': '$offset'},
    ) as Map<String, dynamic>;
  }

  Future<void> addComment(
    String postId,
    String commentId,
    String message,
  ) async {
    await _api.request(
      'social/posts/$postId/comments/$commentId',
      body: {'message': message},
    );
  }

  Future<void> removeComment(String postId, String commentId) async {
    await _api.request(
      'social/posts/$postId/comments/$commentId/removal',
      body: const {},
    );
  }

  Future<List<dynamic>> loadModerationReports() async {
    return await _api.request('social/moderation') as List<dynamic>;
  }

  Future<void> decideModerationReport(
    String activityId,
    String reporterId,
    String decision,
  ) async {
    await _api.request(
      'social/moderation/$activityId/$reporterId',
      body: {'decision': decision},
    );
  }
}
