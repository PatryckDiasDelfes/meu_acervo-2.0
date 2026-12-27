import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { CoversModule } from './covers.module.js';

test('CoversModule registra os controllers e serviços', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, CoversModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['CoversController', 'CoverSettingsController', 'CatalogCoversController', 'CopyCoversController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, CoversModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['Covers']);
});
