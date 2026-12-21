class SocialPost {
  const SocialPost({
    required this.id,
    required this.author,
    required this.authorId,
    required this.caption,
    required this.kind,
    required this.visibility,
    required this.own,
    required this.liked,
    required this.likeCount,
    required this.commentCount,
    required this.following,
    this.createdAt,
  });
  final String id;
  final String author;
  final String authorId;
  final String caption;
  final String kind;
  final String visibility;
  final bool own;
  final bool liked;
  final int likeCount;
  final int commentCount;
  final bool following;
  final DateTime? createdAt;
}

class SocialFeedPage {
  const SocialFeedPage({required this.items, this.nextOffset});
  final List<SocialPost> items;
  final int? nextOffset;
}

class SocialComment {
  const SocialComment({
    required this.id,
    required this.author,
    required this.message,
    required this.own,
  });
  final String id;
  final String author;
  final String message;
  final bool own;
}

class SocialCommentPage {
  const SocialCommentPage({required this.items, this.nextOffset});
  final List<SocialComment> items;
  final int? nextOffset;
}

class SocialPreferences {
  const SocialPreferences({required this.displayName, required this.automatic});
  final String displayName;
  final bool automatic;
}

class SocialFollowedAccount {
  const SocialFollowedAccount({required this.id, this.name});
  final String id;
  final String? name;
}

class ModerationReport {
  const ModerationReport({
    required this.activityId,
    required this.reporterId,
    required this.caption,
    required this.reason,
  });
  final String activityId;
  final String reporterId;
  final String caption;
  final String reason;
}

class FeaturedWork {
  const FeaturedWork({
    required this.id,
    required this.title,
    required this.author,
    this.position,
    this.editionId,
    this.isbn,
    this.externalCover = false,
  });

  final String? editionId, isbn;
  final bool externalCover;
  final String id;
  final String title;
  final String author;
  final int? position;
}
