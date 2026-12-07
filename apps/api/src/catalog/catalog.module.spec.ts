import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { CatalogModule } from './catalog.module.js';

test('CatalogModule registra os controllers e serviços', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, CatalogModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['CatalogController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, CatalogModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['CatalogService', 'OpenLibraryService']);
});
