import 'package:material_ui/material_ui.dart';

class LibraryAppBar extends StatelessWidget implements PreferredSizeWidget {
  const LibraryAppBar({super.key, required this.name, required this.actions});
  final String name;
  final List<Widget> actions;
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
  @override
  Widget build(BuildContext context) => AppBar(
    title: Tooltip(
      message: name,
      child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
    actions: actions,
  );
}
