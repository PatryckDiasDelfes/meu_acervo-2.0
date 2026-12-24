import 'package:material_ui/material_ui.dart';

import '../controllers/library_list_appearance_controller.dart';
import 'library_list_appearance_dialog.dart';

class LibraryListAppearanceScope extends StatelessWidget {
  const LibraryListAppearanceScope({
    super.key,
    required this.scope,
    required this.collection,
    required this.builder,
  });

  final String scope;
  final String? collection;
  final Widget Function(
    LibraryListAppearanceController? appearance,
    VoidCallback? edit,
  )
  builder;

  @override
  Widget build(BuildContext context) {
    final id = collection;
    if (id == null) return builder(null, null);
    return _ScopedAppearance(
      key: ValueKey((scope, id)),
      scope: scope,
      collection: id,
      builder: builder,
    );
  }
}

class _ScopedAppearance extends StatefulWidget {
  const _ScopedAppearance({
    required super.key,
    required this.scope,
    required this.collection,
    required this.builder,
  });

  final String scope, collection;
  final Widget Function(
    LibraryListAppearanceController? appearance,
    VoidCallback? edit,
  )
  builder;

  @override
  State<_ScopedAppearance> createState() => _ScopedAppearanceState();
}

class _ScopedAppearanceState extends State<_ScopedAppearance> {
  late final _controller = LibraryListAppearanceController(
    widget.scope,
    widget.collection,
  );

  @override
  void initState() {
    super.initState();
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => widget.builder(
      _controller,
      _controller.ready
          ? () => showDialog<void>(
              context: context,
              builder: (_) => LibraryListAppearanceDialog(
                initial: _controller.appearance,
                save: _controller.save,
              ),
            )
          : null,
    ),
  );
}
