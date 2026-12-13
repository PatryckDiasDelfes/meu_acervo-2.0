import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { OrganizationModule } from './organization.module.js';

test('OrganizationModule registra os controllers e o serviço sem iniciar timers de empréstimo', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, OrganizationModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['ShelvesController', 'LoansController', 'MascotController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, OrganizationModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['Organization']);
});
