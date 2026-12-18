typedef EpubHistoryTotals = ({int daily, int accumulated});

abstract interface class EpubHistoryRepository {
  Stream<EpubHistoryTotals> watch(String owner, {required String day});
}
