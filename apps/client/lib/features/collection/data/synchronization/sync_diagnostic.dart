import '../../../../core/errors/library_failure.dart';

enum SyncFailureCategory {
  network('Rede'),
  authentication('Autenticação'),
  conflict('Conflito'),
  storage('Armazenamento'),
  unknown('Não classificada');

  const SyncFailureCategory(this.label);
  final String label;
}

enum SyncOperation {
  createEdition('Criar edição'),
  registerCopies('Cadastrar exemplares'),
  updateCopy('Atualizar exemplar'),
  updateCover('Sincronizar capa pessoal'),
  updateInventory('Atualizar histórico'),
  editCopiesBatch('Editar exemplares em lote'),
  editSeriesMetadata('Editar séries e volumes'),
  saveShelf('Salvar estante'),
  createCollection('Criar acervo'),
  moveCopies('Mover exemplares'),
  refreshServer('Consultar servidor'),
  saveLocal('Salvar dados neste aparelho'),
  unknown('Operação não identificada');

  const SyncOperation(this.label);
  final String label;

  static SyncOperation fromPath(String? path) {
    if (path == null || path.isEmpty) return unknown;
    if (path.contains('contributions')) return createEdition;
    if (path.contains('registrations')) return registerCopies;
    if (path.startsWith('collection/copies/') &&
        (path.endsWith('/cover') || path.endsWith('/cover/remove'))) {
      return updateCover;
    }
    if (path.contains('/revisions/')) return updateCopy;
    if (path.endsWith('/batch-condition')) return editCopiesBatch;
    if (path.endsWith('/batch-series-metadata')) return editSeriesMetadata;
    if (path.contains('inventory')) return updateInventory;
    if (path.contains('shelves')) return saveShelf;
    final parts = path.split('/');
    if (parts.length == 3 &&
        parts[0] == 'collection' &&
        parts[1] == 'acervos') {
      return createCollection;
    }
    if ((parts.length == 4 && parts.last == 'batch') ||
        (parts.length == 6 && parts.last == 'location') ||
        (parts.length == 7 && parts[5] == 'destination')) {
      return moveCopies;
    }
    return unknown;
  }
}

class SyncFailureDetails {
  const SyncFailureDetails({
    required this.category,
    required this.operation,
    required this.reason,
  });

  final SyncFailureCategory category;
  final SyncOperation operation;
  final String reason;

  factory SyncFailureDetails.fromError(
    Object error, {
    required SyncOperation operation,
    bool storageFailure = false,
    bool remoteRefresh = false,
  }) {
    final failure = error is LibraryFailure ? error : null;
    final category = storageFailure
        ? SyncFailureCategory.storage
        : failure?.kind == LibraryFailureKind.auth ||
              [401, 403].contains(failure?.statusCode)
        ? SyncFailureCategory.authentication
        : failure?.kind == LibraryFailureKind.network ||
              failure?.statusCode == 503
        ? SyncFailureCategory.network
        : failure?.current != null ||
              [400, 404, 409].contains(failure?.statusCode)
        ? SyncFailureCategory.conflict
        : SyncFailureCategory.unknown;
    final reason = storageFailure
        ? 'Falha ao gravar dados no dispositivo'
        : remoteRefresh
        ? 'Falha ao consultar o servidor'
        : switch (category) {
            SyncFailureCategory.network =>
              'Verifique a conexão e tente novamente',
            SyncFailureCategory.authentication =>
              'A sessão expirou ou não tem autorização',
            SyncFailureCategory.conflict =>
              'Os dados precisam ser atualizados ou revisados',
            SyncFailureCategory.storage =>
              'Falha ao gravar dados no dispositivo',
            SyncFailureCategory.unknown =>
              'Não foi possível concluir a operação',
          };
    return SyncFailureDetails(
      category: category,
      operation: operation,
      reason: reason,
    );
  }
}

class SyncDiagnostic {
  const SyncDiagnostic({
    required this.lastAttemptAt,
    required this.lastCompletedAt,
    required this.pending,
    this.failure,
  });

  static const appVersion = '1.0.2+12';

  final DateTime? lastAttemptAt;
  final DateTime? lastCompletedAt;
  final int pending;
  final SyncFailureDetails? failure;

  String _date(DateTime? value) =>
      value?.toLocal().toIso8601String() ?? 'Não registrada';

  String toSafeText() {
    final details = failure;
    return [
      'Meu Acervo — Diagnóstico de sincronização',
      'Versão: $appVersion',
      'Última tentativa: ${_date(lastAttemptAt)}',
      'Última conclusão bem-sucedida: ${_date(lastCompletedAt)}',
      'Operações pendentes: $pending',
      if (details == null) 'Falha: nenhuma registrada',
      if (details != null) 'Categoria: ${details.category.label}',
      if (details != null) 'Operação bloqueada: ${details.operation.label}',
      if (details != null) 'Motivo: ${details.reason}',
    ].join('\n');
  }
}
