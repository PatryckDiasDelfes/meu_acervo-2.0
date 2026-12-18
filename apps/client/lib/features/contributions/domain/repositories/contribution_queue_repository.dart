typedef ContributionQueue = ({List<dynamic> rows, List<dynamic> corrections});

abstract interface class ContributionQueueRepository {
  Future<ContributionQueue> queue({
    required bool moderating,
    String? work,
    String? correction,
    String? decision,
  });
}
