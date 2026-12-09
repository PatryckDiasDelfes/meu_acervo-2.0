import 'package:supabase_flutter/supabase_flutter.dart';

/// The EPUB stays local. The hash identifies the same file on both devices.
class EpubPositionSync {
  const EpubPositionSync(this.client, this.accountId, this.hash);

  final SupabaseClient client;
  final String accountId;
  final String hash;

  bool get _sameAccount => client.auth.currentUser?.id == accountId;

  Future<Map<String, dynamic>> reconcile(Map<String, dynamic> local) async {
    if (!_sameAccount) return local;
    final remote = await client
        .from('epub_reading_positions')
        .select('cfi,progress,changed_at')
        .eq('owner_id', accountId)
        .eq('book_hash', hash)
        .maybeSingle()
        .timeout(const Duration(seconds: 3));
    final localTime = local['positionChangedAt'] as String?;
    final remoteTime = remote?['changed_at'] as String?;
    if (remote != null &&
        remoteTime != null &&
        (localTime == null ||
            DateTime.parse(remoteTime).isAfter(DateTime.parse(localTime)))) {
      return {
        ...local,
        'cfi': remote['cfi'],
        'progress': remote['progress'],
        'positionChangedAt': remoteTime,
      };
    }
    if (remoteTime == null && localTime == null && local['cfi'] is String) {
      final legacy = {...local, 'positionChangedAt': '1970-01-01T00:00:00Z'};
      await upload(legacy);
      return legacy;
    }
    if (remoteTime == null ||
        (localTime != null &&
            DateTime.parse(localTime).isAfter(DateTime.parse(remoteTime)))) {
      await upload(local);
    }
    return local;
  }

  Future<void> upload(Map<dynamic, dynamic> book) async {
    final changedAt = book['positionChangedAt'];
    final cfi = book['cfi'];
    if (!_sameAccount ||
        changedAt is! String ||
        cfi is! String ||
        cfi.isEmpty) {
      return;
    }
    await client
        .rpc<void>(
          'save_epub_reading_position',
          params: {
            'p_book_hash': hash,
            'p_cfi': cfi,
            'p_progress': book['progress'],
            'p_changed_at': changedAt,
          },
        )
        .timeout(const Duration(seconds: 5));
  }
}
