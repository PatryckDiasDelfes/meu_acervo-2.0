import 'package:material_ui/material_ui.dart';

class SyncTimestamp extends StatelessWidget {
  const SyncTimestamp(this.completedAt, {super.key, this.textAlign});

  final DateTime? completedAt;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final local = completedAt?.toLocal();
    if (local == null) {
      return Text(
        'Nenhuma sincronização concluída neste aparelho.',
        textAlign: textAlign,
      );
    }
    final date = MaterialLocalizations.of(context).formatShortDate(local);
    final time = TimeOfDay.fromDateTime(local).format(context);
    return Text('Última sincronização · $date, $time', textAlign: textAlign);
  }
}
