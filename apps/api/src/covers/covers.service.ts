import sharp from 'sharp';
import type { PoolClient } from 'pg';
import { BadRequestException, ConflictException, Injectable, NotFoundException, ServiceUnavailableException } from '@nestjs/common';
import { CoverInput } from './dto/cover-input.dto.js';
import { Database } from '../database/database.module.js';
import { dirname, join } from 'node:path';
import { mkdir, opendir, readFile, rename, rm, writeFile } from 'node:fs/promises';
import { productConfig } from '../config/product.js';
import { createHash, randomUUID } from 'node:crypto';

type CoverTarget = 'edition' | 'copy';

const bucket = 'meu-acervo-covers';

@Injectable()
export class Covers {
  constructor(private readonly database: Database) {}

  private async key(db: PoolClient, owner: string, id: string, target: CoverTarget): Promise<string> {
    const query = target === 'copy'
      ? 'select 1 from collection.copies where id=$1 and owner_id=$2'
      : 'select 1 from catalog.editions where id=$1';
    const { rowCount } = await db.query(query, target === 'copy' ? [id, owner] : [id]);
    if (!rowCount) {
      throw new NotFoundException(target === 'copy' ? 'Exemplar indisponível.' : 'Edição indisponível.');
    }
    return `${owner.toLowerCase()}/${target === 'copy' ? 'copy-' : ''}${id.toLowerCase()}.webp`;
  }

  private async storage(method: 'GET' | 'POST' | 'DELETE', key: string, body?: Buffer, signal?: AbortSignal): Promise<Response> {
    const secret = process.env.SUPABASE_STORAGE_SERVICE_ROLE_KEY;
    const url = process.env.SUPABASE_URL?.replace(/\/$/, '');
    if (!secret || !url) throw new ServiceUnavailableException('Armazenamento de capas indisponível.');
    const route = method === 'GET' ? 'object/authenticated' : 'object';
    try {
      return await fetch(`${url}/storage/v1/${route}/${bucket}/${key}`, {
        method,
        headers: {
          apikey: secret,
          Authorization: `Bearer ${secret}`,
          ...(body ? { 'Content-Type': 'image/webp', 'x-upsert': 'true' } : {}),
        },
        body: body ? Uint8Array.from(body) : undefined,
        signal: signal ? AbortSignal.any([signal, AbortSignal.timeout(10000)]) : AbortSignal.timeout(10000),
      });
    } catch {
      throw new ServiceUnavailableException('Não foi possível acessar o armazenamento.');
    }
  }

  async get(owner: string, id: string, target: CoverTarget = 'edition'): Promise<Buffer> {
    const key = await this.database.asUser(owner, db => this.key(db, owner, id, target));
    return this.readKey(key);
  }

  private async readKey(key: string, signal?: AbortSignal): Promise<Buffer> {
    const directory = process.env.COVERS_DIRECTORY;
    if (directory) {
      try {
        return await readFile(join(directory,key), { signal });
      } catch (error) {
        if ((error as NodeJS.ErrnoException).code === 'ENOENT') {
          throw new NotFoundException('Esta edição ainda não tem uma capa privada.');
        }
        throw new ServiceUnavailableException('Não foi possível ler a capa.');
      }
    }
    const response = await this.storage('GET',key,undefined,signal);
    if (response.status === 404 || response.status === 400) {
      const details = await response.json().catch(() => null) as { statusCode?: string; error?: string } | null;
      if (response.status === 404 || details?.statusCode === '404' || details?.error === 'not_found') {
        throw new NotFoundException('Esta edição ainda não tem uma capa privada.');
      }
    }
    if (!response.ok) throw new ServiceUnavailableException('Não foi possível ler a capa.');
    return Buffer.from(await response.arrayBuffer());
  }

  async *accountImages(owner: string, signal: AbortSignal): AsyncGenerator<{name: string; bytes: Buffer}> {
    const prefix = owner.toLowerCase();
    const directory = process.env.COVERS_DIRECTORY;
    const validName = /^(?:copy-)?[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\.webp$/;
    if (directory) {
      const entries = await opendir(join(directory,prefix)).catch(error => {
        if (error.code === 'ENOENT') return null;
        throw error;
      });
      if (!entries) return;
      for await (const entry of entries) {
        signal.throwIfAborted();
        if (entry.isFile() && validName.test(entry.name)) {
          yield {name:entry.name, bytes:await this.readKey(`${prefix}/${entry.name}`, signal)};
        }
      }
      return;
    }
    const secret = process.env.SUPABASE_STORAGE_SERVICE_ROLE_KEY;
    const url = process.env.SUPABASE_URL?.replace(/\/$/, '');
    if (!secret || !url) throw new ServiceUnavailableException('Armazenamento de capas indisponível.');
    const limit = 100;
    for (let offset = 0; ; offset += limit) {
      const response = await fetch(`${url}/storage/v1/object/list/${bucket}`, {
        method:'POST',
        headers:{apikey:secret, Authorization:`Bearer ${secret}`, 'Content-Type':'application/json'},
        body:JSON.stringify({prefix,limit,offset,sortBy:{column:'name',order:'asc'}}),
        signal:AbortSignal.any([signal, AbortSignal.timeout(10000)]),
      }).catch(() => null);
      if (!response?.ok) throw new ServiceUnavailableException('Não foi possível listar as capas privadas.');
      const files = await response.json() as {name:string}[];
      for (const file of files) {
        if (validName.test(file.name)) {
          yield {name:file.name, bytes:await this.readKey(`${prefix}/${file.name}`, signal)};
        }
      }
      if (files.length < limit) return;
    }
  }

  async eraseAccount(owner: string): Promise<void> {
    const prefix = owner.toLowerCase();
    const directory = process.env.COVERS_DIRECTORY;
    if (directory) {
      await rm(join(directory,prefix),{recursive:true,force:true});
      return;
    }
    const secret = process.env.SUPABASE_STORAGE_SERVICE_ROLE_KEY;
    const url = process.env.SUPABASE_URL?.replace(/\/$/, '');
    if (!secret || !url) throw new ServiceUnavailableException('Armazenamento de capas indisponível.');
    const headers = { apikey:secret, Authorization:`Bearer ${secret}`, 'Content-Type':'application/json' };
    try {
      for (;;) {
        const list = await fetch(`${url}/storage/v1/object/list/${bucket}`, {
          method:'POST', headers, body:JSON.stringify({prefix,limit:100}), signal:AbortSignal.timeout(10000),
        });
        if (!list.ok) throw new Error('List failed');
        const files = await list.json() as {name:string}[];
        if (!files.length) return;
        const response = await fetch(`${url}/storage/v1/object/${bucket}`, {
          method:'DELETE', headers,
          body:JSON.stringify({prefixes:files.map(file => `${prefix}/${file.name}`)}),
          signal:AbortSignal.timeout(10000),
        });
        if (!response.ok) throw new Error('Delete failed');
      }
    } catch {
      throw new ServiceUnavailableException('Não foi possível excluir as capas privadas.');
    }
  }

  private async copyKey(db: PoolClient, owner: string, id: string) {
    const key = await this.key(db, owner, id, 'copy');
    await db.query('select pg_advisory_xact_lock(hashtextextended($1, 9812))', [key]);
    return key;
  }

  private version(image: Buffer) {
    return createHash('sha256').update(image).digest('hex');
  }

  private async currentVersion(key: string) {
    try {
      return this.version(await this.readKey(key));
    } catch (error) {
      if (error instanceof NotFoundException) return 'none';
      throw error;
    }
  }

  copyVersion(owner: string, id: string) {
    return this.database.asUser(owner, async db => ({
      version: await this.currentVersion(await this.copyKey(db, owner, id)),
    }));
  }

  private checkVersion(expected: string, version: string) {
    if (expected !== version) {
      throw new ConflictException({
        message: 'A capa pessoal mudou. Confira a versão na sincronização.',
        current: { coverVersion: version },
      });
    }
  }

  removeCopy(owner: string, id: string, expectedVersion: string) {
    return this.database.asUser(owner, async db => {
      const key = await this.copyKey(db, owner, id);
      const current = await this.currentVersion(key);
      if (current !== 'none') {
        this.checkVersion(expectedVersion, current);
        const directory = process.env.COVERS_DIRECTORY;
        try {
          if (directory) {
            await rm(join(directory, key), {force: true});
          } else {
            const response = await this.storage('DELETE', key);
            if (!response.ok && response.status !== 404) throw new Error('Delete failed');
          }
        } catch {
          throw new ServiceUnavailableException('Não foi possível excluir a capa pessoal.');
        }
      }
      return { saved: true, version: 'none' };
    });
  }

  async save(owner: string, id: string, input: CoverInput, target: CoverTarget = 'edition', ifMissing = false, expectedVersion = 'none'): Promise<{ saved: boolean; version?: string }> {
    const source = Buffer.from(input.data,'base64');
    if (!source.length || source.length > productConfig().coverMaxBytes) {
      throw new BadRequestException('A imagem excede o limite de tamanho configurado para capas.');
    }
    let image: Buffer;
    try {
      const pipeline = sharp(source, { limitInputPixels: 24000000, failOn: 'error' });
      const { format } = await pipeline.metadata();
      if (format !== 'jpeg' && format !== 'png' && format !== 'webp') {
        throw new Error('Unsupported format');
      }
      image = await pipeline.autoOrient().resize(900,1250,{fit:'inside',withoutEnlargement:true})
        .webp({quality:82}).toBuffer();
    } catch {
      throw new BadRequestException('Escolha uma imagem JPG, PNG ou WebP válida com até 24 megapixels.');
    }

    return this.database.asUser(owner, async db => {
      const key = target === 'copy'
        ? await this.copyKey(db, owner, id)
        : await this.key(db, owner, id, target);
      const version = target === 'copy' ? this.version(image) : undefined;
      if (version !== undefined) {
        const current = await this.currentVersion(key);
        if (ifMissing && current !== 'none') return { saved: false };
        if (current === version) return { saved: true, version };
        if (!ifMissing) this.checkVersion(expectedVersion, current);
      }
      const directory = process.env.COVERS_DIRECTORY;
      if (directory) {
        const destination = join(directory,key);
        const temporary = destination + '.' + randomUUID();
        try {
          await mkdir(dirname(destination),{recursive:true,mode:0o700});
          await writeFile(temporary,image,{mode:0o600,flag:'wx'});
          await rename(temporary,destination);
        } catch {
          throw new ServiceUnavailableException('Não foi possível salvar a capa.');
        } finally {
          await rm(temporary,{force:true}).catch(() => undefined);
        }
      } else {
        const response = await this.storage('POST',key,image);
        if (!response.ok) throw new ServiceUnavailableException('Não foi possível salvar a capa.');
      }
      return { saved: true, ...(version === undefined ? {} : { version }) };
    });
  }
}
