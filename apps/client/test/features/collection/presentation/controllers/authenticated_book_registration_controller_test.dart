import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/catalog/domain/entities/book_registration_draft.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/data/authenticated_book_registration_adapter.dart';
import 'package:meu_acervo/features/collection/data/authenticated_registration_coordinator.dart';
import 'package:meu_acervo/features/collection/data/authenticated_registration_executor.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/domain/repositories/library_repository.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/authenticated_book_registration_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/shared/domain/library_page.dart';

class _Repository implements LibraryRepository {
  int copyLoads = 0;

  @override
  Future<List<Acervo>> acervos() async => const [];

  @override
  Future<void> createAcervo(String id, String name) async {}

  @override
  Future<LibraryPage<Copy>> copies(
    String acervoId,
    Category? category,
    int offset, {
    String query = '',
    String? editionId,
  }) async {
    copyLoads++;
    return const LibraryPage(items: []);
  }

  @override
  Future<void> move(String source, String copy, String destination) async {}

  @override
  Future<void> registerCopies(
    String acervoId,
    String id,
    String editionId,
    int quantity, {
    String? initialShelf,
  }) async {}

  @override
  Future<LibraryPage<Edition>> search(
    String query,
    Category? category,
    int offset,
  ) async => const LibraryPage(items: []);
}

class _Executor implements AuthenticatedRegistrationExecutor {
  _Executor(this.result);

  final AuthenticatedRegistrationResult result;
  AuthenticatedRegistrationPlan? received;
  int calls = 0;

  @override
  Future<AuthenticatedRegistrationResult> execute(
    AuthenticatedRegistrationPlan plan,
  ) async {
    calls++;
    received = plan;
    return result;
  }
}

void main() {
  const edition = Edition(
    id: 'edition-1',
    title: 'Livro',
    workId: 'work-1',
    category: Category.book,
    label: 'Edição comum',
    author: 'Autoria',
    isbn: '9780000000000',
  );

  BookRegistrationDraft draft({
    String destination = 'collection-1',
    int quantity = 2,
    String shelf = 'Estante A',
    String? editingCopyId,
  }) => BookRegistrationDraft(
    title: 'Livro',
    author: 'Autoria',
    isbn: '9780000000000',
    destinationId: destination,
    shelf: shelf,
    quantity: quantity,
    condition: 'Muito bom',
    inventory: const RegistrationInventory(
      series: 'Coleção',
      volume: 2,
      total: 10,
      paid: 2590,
      value: 3200,
      date: '2026-12-20',
      source: 'Sebo',
      history: ['Compra registrada'],
    ),
    operationId: 'registration-1',
    metadataOrigin: 'visitor-form',
    editingCopyId: editingCopyId,
  );

  const saved = AuthenticatedRegistrationResult(
    registrationId: 'registration-1',
    copyIds: ['copy-1', 'copy-2'],
    inventoryCopyIds: ['copy-1', 'copy-2'],
    coverSaved: false,
  );

  test('prepares the complete draft and refreshes after remote save', () async {
    final repository = _Repository();
    final library = LibraryController(repository, accountId: 'account-1')
      ..acervos = const [Acervo(id: 'collection-1', name: 'Meu Acervo')]
      ..selected = const Acervo(id: 'collection-1', name: 'Meu Acervo');
    final executor = _Executor(saved);
    final controller = AuthenticatedBookRegistrationController(
      library: library,
      executor: executor,
      loadShelves: (id) async => {'shelf-1': 'Estante A'},
    );

    final result = await controller.save(
      draft: draft(),
      edition: edition,
      registrationId: 'fallback-id',
    );

    expect(result.copyIds, ['copy-1', 'copy-2']);
    expect(executor.calls, 1);
    expect(executor.received!.registrationId, 'registration-1');
    expect(executor.received!.shelfId, 'shelf-1');
    expect(executor.received!.copyMetadata.inventory.history, [
      'Compra registrada',
    ]);
    expect(repository.copyLoads, 1);
    expect(controller.busy, isFalse);
    controller.dispose();
    library.dispose();
  });

  test(
    'rejects a destination outside the account before calling the executor',
    () async {
      final repository = _Repository();
      final library = LibraryController(repository, accountId: 'account-1')
        ..acervos = const [Acervo(id: 'other-collection', name: 'Outro')]
        ..selected = const Acervo(id: 'other-collection', name: 'Outro');
      final executor = _Executor(saved);
      final controller = AuthenticatedBookRegistrationController(
        library: library,
        executor: executor,
        loadShelves: (_) async => const {},
      );

      await expectLater(
        controller.save(
          draft: draft(),
          edition: edition,
          registrationId: 'fallback-id',
        ),
        throwsA(isA<Exception>()),
      );
      expect(executor.calls, 0);
      expect(repository.copyLoads, 0);
      controller.dispose();
      library.dispose();
    },
  );

  test(
    'allows an explicit destination other than the current selection',
    () async {
      final repository = _Repository();
      final library = LibraryController(repository, accountId: 'account-1')
        ..acervos = const [
          Acervo(id: 'collection-1', name: 'Meu Acervo'),
          Acervo(id: 'collection-2', name: 'Leituras'),
        ]
        ..selected = const Acervo(id: 'collection-1', name: 'Meu Acervo');
      final executor = _Executor(saved);
      var loadedShelfCollection = '';
      final controller = AuthenticatedBookRegistrationController(
        library: library,
        executor: executor,
        loadShelves: (id) async {
          loadedShelfCollection = id;
          return {'shelf-2': 'Estante A'};
        },
      );

      await controller.save(
        draft: draft(destination: 'collection-2'),
        edition: edition,
        registrationId: 'fallback-id',
      );

      expect(loadedShelfCollection, 'collection-2');
      expect(executor.received!.collectionId, 'collection-2');
      expect(executor.received!.shelfId, 'shelf-2');
      expect(repository.copyLoads, 0);
      controller.dispose();
      library.dispose();
    },
  );

  test(
    'prepares an existing copy edit without changing its identity',
    () async {
      final repository = _Repository();
      final library = LibraryController(repository, accountId: 'account-1')
        ..acervos = const [Acervo(id: 'collection-1', name: 'Meu Acervo')]
        ..selected = const Acervo(id: 'collection-1', name: 'Meu Acervo');
      final executor = _Executor(saved);
      final controller = AuthenticatedBookRegistrationController(
        library: library,
        executor: executor,
        loadShelves: (_) async => const {},
      );

      await controller.save(
        draft: draft(quantity: 1, editingCopyId: 'copy-existing', shelf: ''),
        edition: edition,
        registrationId: 'edit-operation',
      );

      expect(executor.received!.isEditing, isTrue);
      expect(executor.received!.copyMetadata.copyId, 'copy-existing');
      expect(executor.received!.quantity, 1);
      expect(repository.copyLoads, 1);
      controller.dispose();
      library.dispose();
    },
  );

  test('does not replace local state after an offline queued save', () async {
    final repository = _Repository();
    final library = LibraryController(repository, accountId: 'account-1')
      ..acervos = const [Acervo(id: 'collection-1', name: 'Meu Acervo')]
      ..selected = const Acervo(id: 'collection-1', name: 'Meu Acervo');
    final executor = _Executor(
      const AuthenticatedRegistrationResult(
        registrationId: 'registration-1',
        copyIds: ['local-copy-1', 'local-copy-2'],
        inventoryCopyIds: ['local-copy-1', 'local-copy-2'],
        coverSaved: false,
        queued: true,
      ),
    );
    final controller = AuthenticatedBookRegistrationController(
      library: library,
      executor: executor,
      loadShelves: (_) async => {'shelf-1': 'Estante A'},
    );

    final result = await controller.save(
      draft: draft(),
      edition: edition,
      registrationId: 'fallback-id',
    );

    expect(result.queued, isTrue);
    expect(repository.copyLoads, 0);
    controller.dispose();
    library.dispose();
  });
}
