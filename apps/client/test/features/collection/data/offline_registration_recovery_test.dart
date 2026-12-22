import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';

void main() {
  group('buildPendingRegistrationRecoveries', () {
    test('groups a pending registration and per-copy inventory commands', () {
      final result = buildPendingRegistrationRecoveries(
        queuedOperations: [
          {
            'path':
                'collection/acervos/collection-1/registrations/registration-1',
            'body': {'quantity': 2},
          },
          {
            'path': 'collection/acervos/collection-1/copies/local-registration-1-1/inventory/op-1',
            'body': {
              'history': ['Compra'],
            },
          },
          {
            'path': 'collection/acervos/collection-1/copies/local-registration-1-2/inventory/op-2',
            'body': {
              'history': ['Troca'],
            },
          },
        ],
        copies: [
          {
            'id': 'local-registration-1-1',
            'registrationId': 'registration-1',
            'collection': 'collection-1',
          },
          {
            'id': 'local-registration-1-2',
            'registrationId': 'registration-1',
            'collection': 'collection-1',
          },
        ],
      );

      expect(result, hasLength(1));
      expect(result.single.registrationId, 'registration-1');
      expect(result.single.collectionId, 'collection-1');
      expect(result.single.copyCount, 2);
      expect(result.single.registrationPending, isTrue);
      expect(result.single.pendingInventoryCopyCount, 2);
    });

    test(
      'recovers inventory after registration acknowledgement was persisted',
      () {
        final result = buildPendingRegistrationRecoveries(
          queuedOperations: [
            {
              'path': 'collection/acervos/collection-1/copies/server-copy-1/inventory/op-1',
              'body': {'history': []},
            },
          ],
          copies: [
            {
              'id': 'local-registration-2-1',
              'serverId': 'server-copy-1',
              'registrationId': 'registration-2',
              'collection': 'collection-1',
            },
          ],
        );

        expect(result, hasLength(1));
        expect(result.single.registrationId, 'registration-2');
        expect(result.single.registrationPending, isFalse);
        expect(result.single.pendingInventoryCopyCount, 1);
        expect(result.single.copyCount, 1);
      },
    );

    test(
      'ignores unrelated commands and copies without registration identity',
      () {
        final result = buildPendingRegistrationRecoveries(
          queuedOperations: [
            {
              'path': 'collection/acervos/collection-1/batch',
              'body': {
                'ids': ['copy-1'],
              },
            },
            {
              'path':
                  'collection/acervos/collection-1/copies/copy-1/inventory/op',
              'body': {'history': []},
            },
          ],
          copies: [
            {'id': 'copy-1', 'collection': 'collection-1'},
          ],
        );

        expect(result, isEmpty);
      },
    );
  });
}
