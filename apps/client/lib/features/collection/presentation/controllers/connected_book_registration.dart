import 'package:uuid/uuid.dart';

import '../../../../core/network/acervo_api.dart';
import '../../../guest_library/data/guest_library.dart';
import '../../../guest_library/data/guest_transfer.dart';
import '../../../guest_library/presentation/controllers/book_list_controller.dart';
import 'registration_edition.dart';

class ConnectedBookRegistration {
  ConnectedBookRegistration(
    this._api,
    this._details,
    this._operation,
    this._editionId,
    this.persistEdition,
  );

  final AcervoApi _api;
  final BookEdit _details;
  final String _operation;
  String? _editionId;
  final Future<void> Function(String)? persistEdition;
  bool registered = false;

  Future<int> submit() async {
    final book = _details.book;
    var editionId = _editionId;
    if (editionId == null) {
      final edition = await resolveRegistrationEdition(_api, book, _operation);
      editionId = edition.id;
      await persistEdition?.call(editionId);
      _editionId = editionId;
    }
    final copies = [
      for (var i = 0; i < _details.quantity; i++)
        GuestCopy.fromJson({
          ...book.toJson(),
          'id': const Uuid().v5(Namespace.url.value, '$_operation/$i'),
        }),
    ];
    final cover = _details.cover;
    final result = await GuestTransfer(_api).send(
      _details.destination,
      copies,
      {for (final copy in copies) copy.id: editionId},
      preview: false,
      publisherAlreadySavedOnEdition: true,
      readPersonalCover: cover == null ? null : (_) async => cover,
    );
    registered = true;
    return result.pendingCovers;
  }
}
