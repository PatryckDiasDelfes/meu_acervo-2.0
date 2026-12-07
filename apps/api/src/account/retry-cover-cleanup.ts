import { NestFactory } from '@nestjs/core';
import { AccountModule } from './account.module.js';
import { AccountService } from './account.service.js';

async function retry(): Promise<void> {
  const app = await NestFactory.createApplicationContext(AccountModule);
  try {
    const { checked, pending } = await app.get(AccountService).retryCoverCleanup();
    console.log(`Limpezas verificadas: ${checked}. Ainda pendentes neste lote: ${pending}.`);
    if (pending) process.exitCode = 1;
  } finally {
    await app.close();
  }
}

void retry().catch(() => {
  console.error('Não foi possível processar a fila de limpeza de capas.');
  process.exitCode = 1;
});
