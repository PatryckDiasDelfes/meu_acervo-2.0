import 'package:material_ui/material_ui.dart';

class FormScreen extends StatelessWidget {
  const FormScreen({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
    required this.busy,
  });
  final Widget title, content;
  final List<Widget> actions;
  final bool busy;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: title, automaticallyImplyLeading: !busy),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(child: content),
      ),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          alignment: WrapAlignment.end,
          spacing: 10,
          children: actions,
        ),
      ),
    ),
  );
}
