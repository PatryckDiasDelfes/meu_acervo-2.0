import '../../data/guest_library.dart';
import 'inventory_controller.dart';

class FinancialReportController {
  FinancialReportController(
    this.copies, {
    this.selected,
    this.collections = const [],
    this.load,
  });
  final List<GuestCollection> collections;
  final Future<List<GuestCopy>> Function(String id)? load;

  Future<void> select(String id) async {
    final fetch = load;
    if (id == selected || fetch == null) return;
    final result = await fetch(id);
    copies = result;
    selected = id;
    shelf = null;
  }

  List<GuestCopy> copies;
  String? selected, shelf;
  DateTime? start, end;

  List<String> get shelves =>
      copies.map((copy) => copy.location.trim()).toSet().toList()..sort();

  Iterable<GuestCopy> get visible => copies.where((copy) {
    if (shelf != null && copy.location.trim() != shelf) return false;
    if (start == null || end == null) return true;
    final date = DateTime.tryParse(copy.inventory.date);
    return date != null && !date.isBefore(start!) && date.isBefore(end!);
  });

  ({InventoryReport totals, int count, int withoutPaid, int withoutValue})
  get report {
    final items = visible.toList(growable: false);
    return (
      totals: InventoryReport(items),
      count: items.length,
      withoutPaid: items.where((copy) => copy.inventory.paid == 0).length,
      withoutValue: items.where((copy) => copy.inventory.value == 0).length,
    );
  }
}
