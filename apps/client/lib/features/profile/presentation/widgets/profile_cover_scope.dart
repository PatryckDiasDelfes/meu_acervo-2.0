import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/acervo_api.dart';
import '../../../catalog/data/repositories/rest_cover_repository.dart';
import '../../../catalog/presentation/controllers/cover_previews_controller.dart';

class ProfileCoverScope extends StatelessWidget {
  const ProfileCoverScope({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        CoverPreviewsController(RestCoverRepository(context.read<AcervoApi>())),
    child: child,
  );
}
