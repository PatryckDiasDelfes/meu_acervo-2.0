import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Block } from './dto/block.dto.js';
import { Body, Controller, ForbiddenException, Get, Param, ParseUUIDPipe, Put, Query, Req, UseGuards } from '@nestjs/common';
import { CommentInput } from './dto/comment-input.dto.js';
import { CommentsPage } from './dto/comments-page.dto.js';
import { Decision } from './dto/decision.dto.js';
import { Feed } from './dto/feed.dto.js';
import { FeedQuery } from './dto/feed-query.dto.js';
import { FeaturedWorksInput } from './dto/featured-works-input.dto.js';
import { FeaturedWorkCandidates, FeaturedWorks } from './dto/featured-work.dto.js';
import { PostInput } from './dto/post-input.dto.js';
import { Preferences } from './dto/preferences.dto.js';
import { QueueItem } from './dto/queue-item.dto.js';
import { Report } from './dto/report.dto.js';
import { Social } from './social.service.js';
import { SocialFeedQuery } from './dto/social-feed-query.dto.js';
import { SupabaseAuthGuard, type AccountRequest } from '../auth/auth.module.js';
import { Visibility } from './dto/visibility.dto.js';

@ApiTags('Social')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('social')
export class SocialController {
  constructor(private readonly social: Social) {}
  @Get('feed') @ApiOkResponse({ type: Feed })
  feed(@Req() req: AccountRequest, @Query() query: SocialFeedQuery) {
    return this.social.feed(req.accountId,query);
  }
  @Get('posts/mine') @ApiOkResponse({ type: Feed })
  ownPosts(@Req() req: AccountRequest, @Query() query: FeedQuery) {
    return this.social.ownPosts(req.accountId,query.offset);
  }
  @Get('profile/featured') @ApiOkResponse({ type: FeaturedWorks })
  featuredWorks(@Req() req: AccountRequest) {
    return this.social.featuredWorks(req.accountId);
  }
  @Get('profile/featured/candidates') @ApiOkResponse({ type: FeaturedWorkCandidates })
  featuredCandidates(@Req() req: AccountRequest) {
    return this.social.featuredCandidates(req.accountId);
  }
  @Put('profile/featured') @ApiOkResponse({ type: FeaturedWorks })
  replaceFeaturedWorks(@Req() req: AccountRequest,@Body() input: FeaturedWorksInput) {
    return this.social.replaceFeaturedWorks(req.accountId,input.workIds);
  }
  @Get('posts/:id/comments') @ApiOkResponse({ type: CommentsPage })
  comments(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Query() page: FeedQuery) {
    return this.social.comments(req.accountId,id,page.offset);
  }
  @Put('posts/:id/comments/:comment')
  addComment(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,
    @Param('comment',ParseUUIDPipe) comment: string,@Body() input: CommentInput) {
    return this.social.addComment(req.accountId,id,comment,input);
  }
  @Put('posts/:id/comments/:comment/removal')
  removeComment(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,
    @Param('comment',ParseUUIDPipe) comment: string) {
    return this.social.removeComment(req.accountId,id,comment);
  }
  @Put('posts/:id/like')
  like(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Block) {
    return this.social.like(req.accountId,id,input.active);
  }
  @Get('following')
  following(@Req() req: AccountRequest) { return this.social.following(req.accountId); }

  @Put('following/:id')
  follow(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Block) {
    return this.social.follow(req.accountId,id,input.active);
  }
  @Get('preferences') @ApiOkResponse({ type: Preferences })
  preferences(@Req() req: AccountRequest) { return this.social.preferences(req.accountId); }
  @Put('preferences') @ApiOkResponse({ type: Preferences })
  save(@Req() req: AccountRequest,@Body() input: Preferences) { return this.social.savePreferences(req.accountId,input); }
  @Put('posts/:id')
  publish(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: PostInput) {
    return this.social.publish(req.accountId,id,input);
  }
  @Put('posts/:id/visibility')
  visibility(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Visibility) {
    return this.social.changeVisibility(req.accountId,id,input);
  }
  @Get('blocks')
  blocks(@Req() req: AccountRequest) { return this.social.blocks(req.accountId); }
  @Put('blocks/:id')
  block(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Block) {
    return this.social.block(req.accountId,id,input);
  }
  @Put('posts/:id/report')
  report(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,@Body() input: Report) {
    return this.social.report(req.accountId,id,input);
  }
  @Get('moderation') @ApiOkResponse({ type: [QueueItem] })
  queue(@Req() req: AccountRequest) {
    if (!req.socialModerator) throw new ForbiddenException('Acesso de moderação necessário.');
    return this.social.queue(req.accountId);
  }
  @Put('moderation/:id/:reporter')
  review(@Req() req: AccountRequest,@Param('id',ParseUUIDPipe) id: string,
    @Param('reporter',ParseUUIDPipe) reporter: string,@Body() input: Decision) {
    if (!req.socialModerator) throw new ForbiddenException('Acesso de moderação necessário.');
    return this.social.moderate(req.accountId,id,reporter,input);
  }
}
