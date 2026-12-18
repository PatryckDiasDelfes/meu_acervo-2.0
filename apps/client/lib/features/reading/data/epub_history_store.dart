import '../domain/repositories/epub_history_repository.dart';
import 'epub_meter.dart';

class EpubHistoryStore implements EpubHistoryRepository {
  const EpubHistoryStore();

  @override
  Stream<EpubHistoryTotals> watch(String owner, {required String day}) =>
      Stream.multi((output) async {
        var cancelled = false;
        output.onCancel = () => cancelled = true;
        try {
          final meter = await EpubMeter.open(owner);
          if (cancelled) return;
          void publish() {
            try {
              output.addSync(meter.totals(day));
            } catch (error, stack) {
              output.addErrorSync(error, stack);
            }
          }

          final changes = meter.box.watch().listen(
            (_) => publish(),
            onError: output.addErrorSync,
            onDone: output.closeSync,
          );
          output.onCancel = changes.cancel;
          publish();
        } catch (error, stack) {
          if (cancelled) return;
          output.addErrorSync(error, stack);
          output.closeSync();
        }
      });
}
