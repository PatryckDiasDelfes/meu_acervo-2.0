import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { Block } from './dto/block.dto.js';
import { Comment } from './dto/comment.dto.js';
import { CommentInput } from './dto/comment-input.dto.js';
import { CommentsPage } from './dto/comments-page.dto.js';
import { Database } from '../database/database.module.js';
import { Decision } from './dto/decision.dto.js';
import { Feed } from './dto/feed.dto.js';
import { FeedActivity } from './dto/feed-activity.dto.js';
import { PostInput } from './dto/post-input.dto.js';
import { Preferences } from './dto/preferences.dto.js';
import { QueueItem } from './dto/queue-item.dto.js';
import { Report } from './dto/report.dto.js';
import { SocialFeedQuery } from './dto/social-feed-query.dto.js';
import { Visibility } from './dto/visibility.dto.js';

@Injectable()
export class Social {
  constructor(private readonly database: Database) {}

  feed(owner: string, query: SocialFeedQuery): Promise<Feed> {
    return this.database.asUser(owner, async (db) => {
      const { rows } = await db.query<FeedActivity>(
        `select a.id,a.owner_id "authorId",coalesce(social.visible_display_name(a.owner_id,a.visibility),'Leitor') author,
           a.kind,a.caption,a.visibility,a.owner_id=$1 own,a.created_at "createdAt",
           exists(select 1 from social.likes l where l.activity_id=a.id and l.owner_id=$1) liked,
           f.followed_id is not null following,
           (select count(*)::float8 from social.likes l where l.activity_id=a.id) "likeCount",
           (select count(*)::float8 from social.comments c where c.activity_id=a.id) "commentCount"
         from social.activities a left join social.follows f on f.followed_id=a.owner_id
         where (not $3::boolean or f.followed_id is not null or a.owner_id=$1)
         order by a.created_at desc,a.id limit 31 offset $2`, [owner,query.offset,query.scope === 'following']);
      return { items: rows.slice(0,30), nextOffset: rows.length > 30 ? query.offset + 30 : null };
    });
  }

  ownPosts(owner: string, offset: number): Promise<Feed> {
    return this.database.asUser(owner, async (db) => {
      const { rows } = await db.query<FeedActivity>(
        `select a.id,a.owner_id "authorId",coalesce(social.visible_display_name(a.owner_id,a.visibility),'Leitor') author,
           a.kind,a.caption,a.visibility,true own,a.created_at "createdAt",
           exists(select 1 from social.likes l where l.activity_id=a.id and l.owner_id=$1) liked,
           f.followed_id is not null following,
           (select count(*)::float8 from social.likes l where l.activity_id=a.id) "likeCount",
           (select count(*)::float8 from social.comments c where c.activity_id=a.id) "commentCount"
         from social.activities a left join social.follows f on f.followed_id=a.owner_id
         where a.owner_id=$1
         order by a.created_at desc,a.id limit 31 offset $2`, [owner,offset]);
      return { items: rows.slice(0,30), nextOffset: rows.length > 30 ? offset + 30 : null };
    });
  }

  featuredWorks(owner: string) {
    return this.database.asUser(owner, async (db) => {
      const { rows } = await db.query(
        `select fw.work_id id,w.title,
           coalesce((select string_agg(distinct e.author,' · ' order by e.author)
             from catalog.editions e where e.work_id=w.id and nullif(btrim(e.author),'') is not null),'') author,
           (select e.external_cover from catalog.editions e
             where e.work_id=w.id and e.external_cover is not null order by e.id limit 1) cover,
           fw.position
         from social.featured_works fw join catalog.works w on w.id=fw.work_id
         order by fw.position`,
      );
      return { items: rows };
    });
  }

  featuredCandidates(owner: string) {
    return this.database.asUser(owner, async (db) => {
      const { rows } = await db.query(
        `select w.id,w.title,
           coalesce(string_agg(distinct e.author,' · ' order by e.author)
             filter (where nullif(btrim(e.author),'') is not null),'') author,
           max(e.external_cover) cover
         from collection.copies c
         join collection.registrations r on r.id=c.registration_id
         join catalog.editions e on e.id=r.edition_id
         join catalog.works w on w.id=e.work_id
         where coalesce(c.destination_id,r.acervo_id) in
           (select a.id from collection.acervos a)
         group by w.id,w.title
         order by lower(w.title),w.id
         limit 200`,
      );
      return { items: rows };
    });
  }

  replaceFeaturedWorks(owner: string, workIds: string[]) {
    return this.database.asUser(owner, async (db) => {
      if (workIds.length) {
        const { rows: [owned] } = await db.query<{ count: number }>(
          `select count(distinct w.id)::int count
           from collection.copies c
           join collection.registrations r on r.id=c.registration_id
           join catalog.editions e on e.id=r.edition_id
           join catalog.works w on w.id=e.work_id
           where w.id=any($1::uuid[])
             and coalesce(c.destination_id,r.acervo_id) in
               (select a.id from collection.acervos a)`,
          [workIds],
        );
        if (owned.count !== workIds.length) {
          throw new BadRequestException('Selecione apenas livros presentes no seu acervo.');
        }
      }
      await db.query('delete from social.featured_works');
      for (const [position, workId] of workIds.entries()) {
        await db.query(
          'insert into social.featured_works(work_id,position) values($1,$2)',
          [workId,position],
        );
      }
      const { rows } = await db.query(
        `select fw.work_id id,w.title,
           coalesce((select string_agg(distinct e.author,' · ' order by e.author)
             from catalog.editions e where e.work_id=w.id and nullif(btrim(e.author),'') is not null),'') author,
           (select e.external_cover from catalog.editions e
             where e.work_id=w.id and e.external_cover is not null order by e.id limit 1) cover,
           fw.position
         from social.featured_works fw join catalog.works w on w.id=fw.work_id
         order by fw.position`,
      );
      return { items: rows };
    });
  }

  comments(owner: string, post: string, offset: number): Promise<CommentsPage> {
    return this.database.asUser(owner, async (db) => {
      const activity = await db.query('select 1 from social.activities where id=$1',[post]);
      if (!activity.rowCount) throw new NotFoundException('Atividade indisponível.');
      const { rows } = await db.query<Comment>(
        `select c.id,coalesce(social.visible_display_name(c.owner_id,'community'),'Leitor') author,
           c.message,c.owner_id=$2 own,c.created_at "createdAt" from social.comments c
         where c.activity_id=$1 order by c.created_at desc,c.id limit 31 offset $3`,[post,owner,offset]);
      return { items: rows.slice(0,30), nextOffset: rows.length > 30 ? offset + 30 : null };
    });
  }

  addComment(owner: string, post: string, id: string, input: CommentInput) {
    return this.database.asUser(owner, async (db) => {
      const activity = await db.query('select 1 from social.activities where id=$1',[post]);
      if (!activity.rowCount) throw new NotFoundException('Atividade indisponível.');
      await db.query('insert into social.comments(id,activity_id,message) values($1,$2,$3) on conflict do nothing',
        [id,post,input.message]);
      const { rowCount } = await db.query(
        'select 1 from social.comments where id=$1 and activity_id=$2 and owner_id=$3 and message=$4',
        [id,post,owner,input.message]);
      if (!rowCount) throw new ConflictException('Identificador de comentário em uso.');
      return { id };
    });
  }

  removeComment(owner: string, post: string, id: string) {
    return this.database.asUser(owner, async (db) => {
      await db.query('delete from social.comments where id=$1 and activity_id=$2 and owner_id=$3',[id,post,owner]);
      return { removed: true };
    });
  }

  like(owner: string, post: string, active: boolean) {
    return this.database.asUser(owner, async (db) => {
      const activity = await db.query('select 1 from social.activities where id=$1',[post]);
      if (!activity.rowCount) throw new NotFoundException('Atividade indisponível.');
      await db.query(active
        ? 'insert into social.likes(activity_id) values($1) on conflict do nothing'
        : 'delete from social.likes where activity_id=$1', [post]);
      return { active };
    });
  }

  following(owner: string) {
    return this.database.asUser(owner, async (db) => (await db.query<{ id:string; name:string | null }>(
      `select followed_id id,social.visible_display_name(followed_id,'community') name
       from social.follows order by name nulls last,followed_id`,
    )).rows);
  }

  follow(owner: string, target: string, active: boolean) {
    if (owner.toLowerCase() === target.toLowerCase()) throw new BadRequestException('Escolha outra conta.');
    return this.database.asUser(owner, async (db) => {
      if (active) {
        const { rows: [account] } = await db.query<{ visible: boolean }>(
          "select loans.account_exists($1) and social.can_read_activity($1,'community') visible",[target]);
        if (!account.visible) throw new NotFoundException('Conta indisponível.');
        await db.query('insert into social.follows(followed_id) values($1) on conflict do nothing',[target]);
      } else {
        await db.query('delete from social.follows where followed_id=$1',[target]);
      }
      return { active };
    });
  }

  preferences(owner: string): Promise<Preferences> {
    return this.database.asUser(owner, async (db) => {
      const { rows: [prefs] } = await db.query<Preferences>(
        'select display_name "displayName",automatic from social.preferences');
      return prefs ?? { displayName: 'Leitor', automatic: false };
    });
  }

  savePreferences(owner: string, input: Preferences) {
    return this.database.asUser(owner, async (db) => {
      await db.query(`insert into social.preferences(display_name,automatic) values($1,$2)
        on conflict(owner_id) do update set display_name=excluded.display_name,automatic=excluded.automatic`,
        [input.displayName,input.automatic]);
      return input;
    });
  }

  publish(owner: string, id: string, input: PostInput) {
    return this.database.asUser(owner, async (db) => {
      await db.query(`insert into social.activities(id,kind,caption,visibility)
        values($1,'manual',$2,$3) on conflict do nothing`, [id,input.caption,input.visibility]);
      const { rows: [post] } = await db.query<{ caption: string; visibility: string }>(
        'select caption,visibility from social.activities where id=$1 and owner_id=$2 and kind=\'manual\'',
        [id,owner]);
      if (!post || post.caption !== input.caption || post.visibility !== input.visibility) {
        throw new ConflictException('Identificador de publicação em uso.');
      }
      return { id };
    });
  }

  changeVisibility(owner: string, id: string, input: Visibility) {
    return this.database.asUser(owner, async (db) => {
      const updated = await db.query('update social.activities set visibility=$2 where id=$1 and owner_id=$3',
        [id,input.visibility,owner]);
      if (!updated.rowCount) throw new NotFoundException('Atividade própria não encontrada.');
      return input;
    });
  }

  blocks(owner: string) {
    return this.database.asUser(owner, async (db) => (await db.query<{ id: string }>(
      'select blocked_id id from social.blocks order by blocked_id',
    )).rows.map(({id}) => id));
  }

  block(owner: string, id: string, input: Block) {
    if (owner.toLowerCase() === id.toLowerCase()) throw new BadRequestException('Você já controla sua própria atividade.');
    return this.database.asUser(owner, async (db) => {
      if (input.active) {
        const { rows: [account] } = await db.query<{ exists: boolean }>('select loans.account_exists($1) exists',[id]);
        if (!account.exists) throw new NotFoundException('Conta não encontrada.');
        await db.query('insert into social.blocks(blocked_id) values($1) on conflict do nothing',[id]);
      } else {
        await db.query('delete from social.blocks where blocked_id=$1',[id]);
      }
      return input;
    });
  }

  report(owner: string, id: string, input: Report) {
    return this.database.asUser(owner, async (db) => {
      const post = await db.query('select 1 from social.activities where id=$1 and owner_id<>$2',[id,owner]);
      if (!post.rowCount) throw new NotFoundException('Atividade não encontrada para denúncia.');
      await db.query('insert into social.reports(activity_id,reason) values($1,$2) on conflict do nothing',
        [id,input.reason]);
      return { received: true };
    });
  }

  queue(moderator: string): Promise<QueueItem[]> {
    return this.database.asUser(moderator, async (db) => (await db.query<QueueItem>(
      `select r.activity_id "activityId",r.owner_id "reporterId",r.reason,r.created_at "createdAt",a.caption
       from social.reports r join social.activities a on a.id=r.activity_id
       where r.state='pending' order by r.created_at,r.activity_id,r.owner_id limit 100`,
    )).rows, { socialModerator: true });
  }

  moderate(moderator: string, id: string, reporter: string, input: Decision) {
    return this.database.asUser(moderator, async (db) => {
      await db.query('select pg_advisory_xact_lock(hashtextextended($1,1240))',[id.toLowerCase()]);
      const { rows: [report] } = await db.query<{ state: string }>(
        'select state from social.reports where activity_id=$1 and owner_id=$2',[id,reporter]);
      if (!report) throw new NotFoundException('Denúncia não encontrada.');
      if (report.state !== 'pending') {
        if (report.state === input.decision) return input;
        throw new ConflictException('Esta denúncia já foi analisada.');
      }

      if (input.decision === 'hidden') {
        const hidden = await db.query('update social.activities set hidden_at=now() where id=$1',[id]);
        if (!hidden.rowCount) throw new NotFoundException('Atividade indisponível.');
      }
      await db.query(
        `update social.reports set state=$3,reviewer_id=$4,reviewed_at=now()
         where activity_id=$1 and state='pending' and ($3='hidden' or owner_id=$2)`,
        [id,reporter,input.decision,moderator]);
      return input;
    }, { socialModerator: true });
  }
}
