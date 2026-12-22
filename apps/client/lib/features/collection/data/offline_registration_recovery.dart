part of 'offline_library.dart';

/// A durable authenticated registration that still has commands waiting in
/// the owner-scoped OfflineLibrary queue.
class PendingRegistrationRecovery {
  const PendingRegistrationRecovery({
    required this.registrationId,
    required this.collectionId,
    required this.copyCount,
    required this.registrationPending,
    required this.pendingInventoryCopyCount,
  });

  final String registrationId;
  final String collectionId;
  final int copyCount;
  final bool registrationPending;
  final int pendingInventoryCopyCount;
}

/// Builds recovery summaries from the persisted queue and its local copy
/// records. The queue remains the source of truth; this is a read-only view.
List<PendingRegistrationRecovery> buildPendingRegistrationRecoveries({
  required Iterable<Map<String, dynamic>> queuedOperations,
  required Iterable<Map<String, dynamic>> copies,
}) {
  final builders = <String, _PendingRegistrationBuilder>{};
  final byCopyId = <String, _PendingRegistrationBuilder>{};

  for (final copy in copies) {
    final registrationId = copy['registrationId'];
    final copyId = copy['id'];
    if (registrationId is! String ||
        registrationId.isEmpty ||
        copyId is! String ||
        copyId.isEmpty) {
      continue;
    }
    final collectionId = copy['collection'];
    final builder = builders.putIfAbsent(
      registrationId,
      () => _PendingRegistrationBuilder(
        registrationId: registrationId,
        collectionId: collectionId is String ? collectionId : '',
      ),
    );
    builder.copyIds.add(copyId);
    if (collectionId is String && collectionId.isNotEmpty) {
      builder.collectionId = collectionId;
    }
    byCopyId[copyId] = builder;
    final serverId = copy['serverId'];
    if (serverId is String && serverId.isNotEmpty) {
      byCopyId[serverId] = builder;
    }
  }

  for (final operation in queuedOperations) {
    final path = operation['path'];
    if (path is! String) continue;
    final parts = path.split('/');

    if (parts.length == 5 &&
        parts[0] == 'collection' &&
        parts[1] == 'acervos' &&
        parts[3] == 'registrations') {
      final registrationId = parts[4];
      if (registrationId.isEmpty) continue;
      final builder = builders.putIfAbsent(
        registrationId,
        () => _PendingRegistrationBuilder(
          registrationId: registrationId,
          collectionId: parts[2],
        ),
      );
      builder.registrationPending = true;
      builder.collectionId = parts[2];
      continue;
    }

    if (parts.length == 7 &&
        parts[0] == 'collection' &&
        parts[1] == 'acervos' &&
        parts[3] == 'copies' &&
        parts[5] == 'inventory') {
      final builder = byCopyId[parts[4]];
      if (builder != null) builder.pendingInventoryCopyIds.add(parts[4]);
    }
  }

  return builders.values
      .where(
        (builder) =>
            builder.registrationPending ||
            builder.pendingInventoryCopyIds.isNotEmpty,
      )
      .map(
        (builder) => PendingRegistrationRecovery(
          registrationId: builder.registrationId,
          collectionId: builder.collectionId,
          copyCount: builder.copyIds.length,
          registrationPending: builder.registrationPending,
          pendingInventoryCopyCount: builder.pendingInventoryCopyIds.length,
        ),
      )
      .toList()
    ..sort((a, b) => a.registrationId.compareTo(b.registrationId));
}

class _PendingRegistrationBuilder {
  _PendingRegistrationBuilder({
    required this.registrationId,
    required this.collectionId,
  });

  final String registrationId;
  String collectionId;
  final Set<String> copyIds = {};
  final Set<String> pendingInventoryCopyIds = {};
  bool registrationPending = false;
}

extension OfflineRegistrationRecovery on OfflineLibrary {
  /// Pending registration/inventory steps, reconstructed from durable local
  /// records after app restart. This getter never mutates or replays the queue.
  List<PendingRegistrationRecovery> get pendingRegistrationRecoveries =>
      buildPendingRegistrationRecoveries(
        queuedOperations: _queue,
        copies: _copies.values,
      );

  /// Number of queued cover uploads. Cover bytes remain in the owner-scoped
  /// queue and are replayed by the existing synchronization worker.
  int get pendingCoverUploads => _queue
      .where(
        (operation) =>
            (operation['path'] as String?)?.endsWith('/cover') == true,
      )
      .length;
}
