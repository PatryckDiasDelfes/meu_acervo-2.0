import 'package:flutter/foundation.dart';

import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/features/social/domain/entities/social.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';

class SocialController extends ChangeNotifier {
  SocialController(this._repository);
  final SocialRepository _repository;

  List<SocialPost> feed = [];
  List<SocialPost> ownPosts = [];
  int? ownPostsNextOffset;
  bool ownPostsBusy = false;
  String? ownPostsMessage;
  List<FeaturedWork> featuredWorks = [];
  List<FeaturedWork> featuredCandidates = [];
  bool featuredBusy = false;
  String? featuredMessage;
  List<String> blocks = [];
  List<SocialFollowedAccount> following = [];
  List<ModerationReport> reports = [];
  SocialPreferences? preferences;
  int? nextOffset;
  bool busy = false;
  bool review = false;
  bool followingOnly = false;
  String? message;
  bool _disposed = false;

  Future<void> load({bool append = false}) async {
    if (busy) return;
    busy = true;
    message = null;
    _safeNotify();
    try {
      await _load(append: append);
    } on AppFailure catch (f) {
      message = f.message;
    } finally {
      busy = false;
      _safeNotify();
    }
  }

  Future<void> loadProfileIdentity() => _run(() async {
    final (profile, accounts) = await (
      _repository.loadPreferences(),
      _repository.loadFollowing(),
    ).wait;
    preferences = profile;
    following = accounts;
  });

  Future<void> loadOwnPosts({bool append = false}) async {
    if (ownPostsBusy) return;
    final offset = append ? ownPostsNextOffset : 0;
    if (offset == null) return;
    ownPostsBusy = true;
    ownPostsMessage = null;
    _safeNotify();
    try {
      final page = await _repository.loadOwnPosts(offset);
      final combined = append ? [...ownPosts, ...page.items] : page.items;
      final unique = <String, SocialPost>{};
      for (final post in combined) {
        unique[post.id] = post;
      }
      ownPosts = unique.values.toList(growable: false);
      ownPostsNextOffset = page.nextOffset;
    } on AppFailure catch (failure) {
      ownPostsMessage = failure.message;
    } finally {
      ownPostsBusy = false;
      _safeNotify();
    }
  }

  Future<void> loadFeaturedProfile({bool loadCandidates = false}) async {
    if (featuredBusy) return;
    featuredBusy = true;
    featuredMessage = null;
    _safeNotify();
    try {
      final results = await Future.wait([
        _repository.loadFeaturedWorks(),
        if (loadCandidates) _repository.loadFeaturedCandidates(),
      ]);
      featuredWorks = results.first;
      if (loadCandidates) featuredCandidates = results[1];
    } on AppFailure catch (failure) {
      featuredMessage = failure.message;
    } finally {
      featuredBusy = false;
      _safeNotify();
    }
  }

  Future<void> saveFeaturedWorks(List<String> workIds) async {
    if (featuredBusy) return;
    if (workIds.length > 4 || workIds.toSet().length != workIds.length) {
      featuredMessage = 'Escolha até quatro livros diferentes.';
      _safeNotify();
      return;
    }
    featuredBusy = true;
    featuredMessage = null;
    _safeNotify();
    try {
      featuredWorks = await _repository.saveFeaturedWorks(workIds);
    } on AppFailure catch (failure) {
      featuredMessage = failure.message;
    } finally {
      featuredBusy = false;
      _safeNotify();
    }
  }

  Future<void> _load({bool append = false}) async {
    if (review) {
      reports = await _repository.loadModerationReports();
    } else {
      final offset = append ? nextOffset : 0;
      if (offset == null) return;
      final page = await _repository.loadFeed(
        offset,
        followingOnly: followingOnly,
      );
      feed = append ? [...feed, ...page.items] : page.items;
      nextOffset = page.nextOffset;
      if (!append) {
        final results = await Future.wait([
          _repository.loadPreferences(),
          _repository.loadBlocks(),
          _repository.loadFollowing(),
        ]);
        preferences = results[0] as SocialPreferences;
        blocks = results[1] as List<String>;
        following = results[2] as List<SocialFollowedAccount>;
      }
    }
  }

  Future<void> createPost(
    String postId,
    String caption,
    String visibility,
  ) async {
    await _run(() async {
      await _repository.createPost(postId, caption, visibility);
      await _load();
    });
  }

  Future<void> updatePreferences(String displayName, bool automatic) async {
    await _run(() async {
      await _repository.updatePreferences(displayName, automatic);
      await _load();
    });
  }

  Future<void> toggleLike(SocialPost post) async {
    await _run(() async {
      await _repository.toggleLike(post.id, post.liked != true);
      await _load();
    });
  }

  Future<void> toggleFollow(SocialPost post) async {
    await _run(() async {
      await _repository.toggleFollow(post.authorId, post.following != true);
      await _load();
    });
  }

  Future<void> unfollow(String accountId) async {
    await _run(() async {
      await _repository.toggleFollow(accountId, false);
      await _load();
    });
  }

  Future<void> toggleBlock(String accountId, bool active) async {
    await _run(() async {
      await _repository.toggleBlock(accountId, active);
      await _load();
    });
  }

  Future<void> toggleVisibility(SocialPost post) async {
    await _run(() async {
      final next = post.visibility == 'private' ? 'community' : 'private';
      await _repository.toggleVisibility(post.id, next);
      await _load();
    });
  }

  Future<void> reportPost(String postId, String reason) async {
    await _run(() async {
      await _repository.reportPost(postId, reason);
      await _load();
      message = 'Denúncia encaminhada para análise.';
    });
  }

  Future<void> decideReport(ModerationReport report, String decision) async {
    await _run(() async {
      await _repository.decideModerationReport(
        report.activityId,
        report.reporterId,
        decision,
      );
      await _load();
    });
  }

  void switchView(bool toReview) {
    review = toReview;
    load();
  }

  void setFollowingOnly(bool value) {
    followingOnly = value;
    load();
  }

  Future<void> _run(Future<void> Function() fn) async {
    if (busy) return;
    busy = true;
    message = null;
    _safeNotify();
    try {
      await fn();
    } on AppFailure catch (f) {
      message = f.message;
    } finally {
      busy = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

// ── Comments ─────────────────────────────────────────────────────────────────

class CommentsController extends ChangeNotifier {
  CommentsController(this._repository, this._postId);
  final SocialRepository _repository;
  final String _postId;

  List<SocialComment> comments = [];
  int? nextOffset;
  bool busy = false;
  String? error;
  bool _disposed = false;

  Future<void> _loadPage({bool append = false}) async {
    final offset = append ? nextOffset : 0;
    if (offset == null) return;
    final page = await _repository.loadComments(_postId, offset);
    comments = append ? [...comments, ...page.items] : page.items;
    nextOffset = page.nextOffset;
  }

  Future<void> load({bool append = false}) async {
    if (append && nextOffset == null) return;
    await _run(() => _loadPage(append: append));
  }

  Future<bool> addComment(String commentId, String message) async {
    bool sent = false;
    await _run(() async {
      await _repository.addComment(_postId, commentId, message);
      sent = true;
      // Refresh inside the current operation. Calling public load() here would
      // be ignored because this controller is already busy.
      await _loadPage();
    });
    return sent;
  }

  Future<void> removeComment(String commentId) async {
    await _run(() async {
      await _repository.removeComment(_postId, commentId);
      await _loadPage();
    });
  }

  Future<void> _run(Future<void> Function() fn) async {
    if (busy) return;
    busy = true;
    error = null;
    _safeNotify();
    try {
      await fn();
    } on AppFailure catch (f) {
      error = f.message;
    } finally {
      busy = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
