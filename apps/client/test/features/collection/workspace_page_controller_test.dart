import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/external_edition.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';
import 'package:meu_acervo/features/collection/domain/workspace_catalog.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_display_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/workspace_page_controller.dart';
import 'package:meu_acervo/shared/domain/library_page.dart';

class _FakeLibrary extends Fake implements LibraryController {
  @override
  String query = '9780306406157';

  @override
  Category? searchCategory;

  @override
  LibraryPage<Edition>? catalog = LibraryPage(
    items: [_FakeEdition()],
    nextOffset: null,
  );
}

class _FakeEdition extends Fake implements Edition {}

class _FakeDisplay extends Fake implements LibraryDisplayController {}

class _FakeSession extends Fake implements SessionController {}

class _FakeCoverPreviews extends Fake implements CoverPreviewsController {}

class _FakeApi extends Fake implements AcervoApi {}

class _FakeCatalog implements WorkspaceCatalog {
  _FakeCatalog(this.lookupResult);

  final Future<ExternalEdition?> lookupResult;

  @override
  Future<ExternalEdition?> lookup(String isbn) => lookupResult;

  @override
  Future<void> requestPublication(Edition edition) async {}
}

WorkspacePageController _controller({
  required LibraryController library,
  required WorkspaceCatalog catalog,
}) => WorkspacePageController(
  store: null,
  library: library,
  display: _FakeDisplay(),
  catalog: catalog,
  api: _FakeApi(),
  session: _FakeSession(),
  coverPreviews: _FakeCoverPreviews(),
  contributions: null,
);

void main() {
  test('discards an external lookup when the catalog query changes', () async {
    final completer = Completer<ExternalEdition?>();
    final library = _FakeLibrary();
    final controller = _controller(
      library: library,
      catalog: _FakeCatalog(completer.future),
    );
    controller.query.text = '9780306406157';

    final lookup = controller.lookupExternal('9780306406157');
    expect(controller.externalBusy.value, isTrue);
    library.query = '9780140328721';
    completer.complete(
      const ExternalEdition(isbn: '9780306406157', title: 'Old result'),
    );

    final result = await lookup;
    expect(result.current, isFalse);
    expect(result.edition, isNull);
    expect(controller.externalBusy.value, isFalse);
    controller.dispose();
  });

  test(
    'returns a result only while the originating query remains current',
    () async {
      const edition = ExternalEdition(
        isbn: '9780306406157',
        title: 'Current result',
      );
      final library = _FakeLibrary();
      final controller = _controller(
        library: library,
        catalog: _FakeCatalog(Future.value(edition)),
      );
      controller.query.text = '9780306406157';

      final result = await controller.lookupExternal('9780306406157');

      expect(result.current, isTrue);
      expect(result.edition, same(edition));
      expect(controller.externalBusy.value, isFalse);
      controller.dispose();
    },
  );
}
