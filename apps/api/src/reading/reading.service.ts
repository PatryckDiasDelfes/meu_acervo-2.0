import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { Chapter } from './dto/chapter.dto.js';
import { Database } from '../database/database.module.js';
import { Goal } from './dto/goal.dto.js';
import { ManualPages } from './dto/manual-pages.dto.js';
import { MarkChapters } from './dto/mark-chapters.dto.js';
import { MarkRange } from './dto/mark-range.dto.js';
import { MarkVolume } from './dto/mark-volume.dto.js';
import { PageTotals } from './dto/page-totals.dto.js';
import { Progress } from './dto/progress.dto.js';
import { Reread } from './dto/reread.dto.js';
import { Volume } from './dto/volume.dto.js';
import { type PoolClient } from 'pg';

@Injectable()
export class Reading {
  constructor(private readonly database: Database) {}

  progress(owner: string, work: string): Promise<Progress> {
    return this.database.asUser(owner, async (db) => {
      const chapters = await db.query<Chapter>(
        `select c.id,c.label,c.pages,m.chapter_id is not null as read
         from catalog.chapters c left join reading.chapter_marks m on m.chapter_id=c.id
         where c.work_id=$1 order by c.position`, [work],
      );
      const volumes = await db.query<Volume>(
        `select v.id,v.label,e.label edition,
          count(vc.chapter_id)>0 and count(vc.chapter_id)=count(m.chapter_id) completed
         from catalog.volumes v join catalog.editions e on e.id=v.edition_id
         left join catalog.volume_chapters vc on vc.volume_id=v.id
         left join reading.chapter_marks m on m.chapter_id=vc.chapter_id
         where v.work_id=$1 group by v.id,e.label order by e.label,v.position`, [work],
      );
      return { chapters: chapters.rows, volumes: volumes.rows };
    });
  }

  private async change(db: PoolClient, owner: string, ids: string[], input: MarkVolume) {
    // Serialize masks for the same reader, including overlapping volume and chapter changes.
    await db.query('select pg_advisory_xact_lock(hashtextextended($1, 3149))', [owner]);
    if (input.read) {
      await db.query(`insert into reading.chapter_marks (chapter_id,read_on)
                       select id,$2::date from unnest($1::uuid[]) id on conflict do nothing`, [ids, input.day]);
    } else {
      await db.query('delete from reading.chapter_marks where chapter_id=any($1::uuid[])', [ids]);
    }
  }

  mark(owner: string, work: string, input: MarkChapters) {
    return this.database.asUser(owner, async (db) => {
      const ids = [...new Set(input.chapterIds.map((id) => id.toLowerCase()))];
      const { rowCount } = await db.query(
        'select id from catalog.chapters where work_id=$1 and id=any($2::uuid[])', [work, ids],
      );
      if (rowCount !== ids.length) throw new NotFoundException('Capítulo não encontrado nesta obra.');
      await this.change(db, owner, ids, input);
    });
  }

  markRange(owner: string, work: string, input: MarkRange) {
    return this.database.asUser(owner, async (db) => {
      const firstId = input.firstChapterId.toLowerCase();
      const lastId = input.lastChapterId.toLowerCase();
      const { rows: bounds } = await db.query<{ id: string; position: number }>(
        'select id,position from catalog.chapters where work_id=$1 and id=any($2::uuid[])',
        [work,[firstId,lastId]],
      );
      const start = bounds.find(row => row.id === firstId);
      const end = bounds.find(row => row.id === lastId);
      if (!start || !end) throw new NotFoundException('Capítulo fora desta obra.');
      if (start.position > end.position) throw new BadRequestException('Selecione o início antes do fim.');
      const { rows } = await db.query<{ id: string }>(
        'select id from catalog.chapters where work_id=$1 and position between $2 and $3',
        [work,start.position,end.position],
      );
      await this.change(db,owner,rows.map(row => row.id),input);
    });
  }

  markVolume(owner: string, volume: string, input: MarkVolume) {
    return this.database.asUser(owner, async (db) => {
      const { rows } = await db.query<{ id: string }>(
        'select chapter_id id from catalog.volume_chapters where volume_id=$1', [volume],
      );
      if (!rows.length) throw new NotFoundException('Volume sem capítulos cadastrados.');
      await this.change(db, owner, rows.map(({ id }) => id), input);
    });
  }

  totals(owner: string, day: string, from?: string, to?: string): Promise<PageTotals> {
    if ((from && !to) || (!from && to)) {
      throw new BadRequestException('Informe o início e o fim do intervalo.');
    }
    if (from && to) {
      const rangeDays = (Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / 86_400_000;
      if (from > to || rangeDays > 41 || day < from || day > to) {
        throw new BadRequestException('Intervalo do calendário inválido ou maior que 42 dias.');
      }
    }
    return this.database.asUser(owner, async db => {
      const { rows: [totals] } = await db.query<PageTotals>(`
        with marked as (
          select chapter_id,read_on from reading.chapter_marks
          union
          select chapter_id,read_on from reading.rereads
        ), automatic as (
          select m.read_on,sum(c.pages)::float8 pages,
            coalesce(sum(c.pages) filter (where first.read_on is distinct from m.read_on),0)::float8 reread
          from marked m join catalog.chapters c on c.id=m.chapter_id
          left join reading.chapter_marks first on first.chapter_id=m.chapter_id
          group by m.read_on
        ), daily as (
          select coalesce(a.read_on,m.read_on) date_key,coalesce(a.pages,0) automatic,
            coalesce(a.reread,0) reread,coalesce(m.pages,0) manual,
            coalesce(m.daily_total,false) daily_total,
            case when m.daily_total then greatest(m.pages-coalesce(a.pages,0),0)
            else coalesce(m.pages,0) end added
          from automatic a full join reading.manual_pages m using(read_on)
        )
        select (select coalesce(sum(c.pages),0)::float8 from catalog.chapters c
                where c.work_id in (
                  select original.work_id from marked join catalog.chapters original on original.id=marked.chapter_id
                )) catalogued,
          coalesce(sum(d.automatic),0)::float8 automatic,coalesce(sum(d.added),0)::float8 manual,
          coalesce(sum(d.automatic+d.added) filter (where d.date_key=$1::date),0)::float8 today,
          coalesce(max(d.manual) filter (where d.date_key=$1::date),0)::float8 "manualToday",
          coalesce(bool_or(d.daily_total) filter (where d.date_key=$1::date),false) "dailyTotal",
          coalesce(max(d.automatic) filter (where d.date_key=$1::date),0)::float8 "automaticToday",
          coalesce(max(d.reread) filter (where d.date_key=$1::date),0)::float8 "rereadToday",
          (select daily_pages from reading.goals) goal,
          (select jsonb_agg(jsonb_build_object('day',to_char(h.day,'YYYY-MM-DD'),
                   'pages',coalesce(actual.automatic+actual.added,0)) order by h.day)
             from generate_series(coalesce($2::date,$1::date-6),coalesce($3::date,$1::date),interval '1 day') h(day)
             left join daily actual on actual.date_key=h.day) history
        from daily d`, [day, from ?? null, to ?? null]);
      return totals;
    });
  }

  recordReread(owner: string, chapter: string, input: Reread) {
    return this.database.asUser(owner, async db => {
      if (!input.recorded) {
        await db.query('delete from reading.rereads where chapter_id=$1 and read_on=$2',[chapter,input.day]);
        return;
      }
      const { rowCount } = await db.query(
        'select 1 from reading.chapter_marks where chapter_id=$1 and read_on<$2',[chapter,input.day]);
      if (!rowCount) throw new BadRequestException('Registre a primeira leitura em uma data anterior.');
      await db.query('insert into reading.rereads(chapter_id,read_on) values($1,$2) on conflict do nothing',
        [chapter,input.day]);
    });
  }

  setManual(owner: string, input: ManualPages) {
    return this.database.asUser(owner, async db => {
      if (input.pages === 0) {
        await db.query('delete from reading.manual_pages where read_on=$1', [input.day]);
      } else {
        await db.query(`insert into reading.manual_pages(read_on,pages,daily_total) values ($1,$2,$3)
          on conflict (owner_id,read_on) do update set pages=excluded.pages,daily_total=excluded.daily_total`,
          [input.day,input.pages,input.dailyTotal ?? false]);
      }
    });
  }

  setGoal(owner: string, input: Goal) {
    return this.database.asUser(owner, async (db) => {
      if (input.pages === 0) {
        await db.query('delete from reading.goals');
      } else {
        await db.query(`insert into reading.goals(daily_pages) values ($1)
           on conflict (owner_id) do update set daily_pages=excluded.daily_pages`, [input.pages]);
      }
    });
  }
}
