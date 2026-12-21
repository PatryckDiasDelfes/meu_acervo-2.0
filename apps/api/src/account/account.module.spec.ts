import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { AccountModule } from './account.module.js';

test('AccountModule registra os controllers e serviços', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, AccountModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['AccountController', 'AccountContentController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, AccountModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['AccountService']);
});
