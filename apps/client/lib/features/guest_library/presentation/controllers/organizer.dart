import 'package:meu_acervo/features/guest_library/data/guest_library.dart';

abstract interface class Organizer {
  GuestCollection get selected;
  List<GuestCollection> get collections;
  List<GuestCopy>? get copies;
  List<String> get locations;
  bool get canRename;
  int? get limit;
  Future<List<String>> shelves(String target);
  Future<void> customize(String target, String? old, String name);
  Future<void> removeShelf(String target, String name);
  bool get canTag;
  Future<UndoOrganization> tagSelected(Set<String> ids, String tag);
  Future<UndoOrganization> updateConditionSelected(
    Set<String> ids,
    String condition,
  );
  Future<UndoOrganization> updateSeriesSelected(
    Set<String> ids,
    String series,
    int volume,
    int total,
  );
  Future<UndoOrganization> moveSelected(
    String target,
    Set<String> ids,
    String shelf,
  );
}

typedef UndoOrganization = Future<void> Function();

typedef OrganizationResult = ({
  UndoOrganization undo,
  String message,
  String undoMessage,
});
