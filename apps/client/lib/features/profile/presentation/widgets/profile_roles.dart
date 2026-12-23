import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../admin/domain/repositories/admin_repository.dart';

class ProfileRoles extends StatefulWidget {
  const ProfileRoles({
    super.key,
    required this.isAdmin,
    required this.isCatalogModerator,
    required this.isSocialModerator,
    required this.isPremiumAdmin,
  });

  final bool isAdmin;
  final bool isCatalogModerator;
  final bool isSocialModerator;
  final bool isPremiumAdmin;

  @override
  State<ProfileRoles> createState() => _ProfileRolesState();
}

class _ProfileRolesState extends State<ProfileRoles> {
  Future<bool>? _ownerPermission;

  @override
  void initState() {
    super.initState();
    if (widget.isAdmin) {
      _ownerPermission = context
          .read<AdminRepository?>()
          ?.loadOwnerPermission();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _ownerPermission,
    builder: (context, owner) {
      final roles = [
        if (owner.data == true) 'Proprietário',
        if (widget.isAdmin) 'Administração do app',
        if (widget.isCatalogModerator) 'Moderação do catálogo',
        if (widget.isSocialModerator) 'Moderação da comunidade',
        if (widget.isPremiumAdmin) 'Administração Premium',
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cargos da conta',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final role in roles.isEmpty ? const ['Leitor'] : roles)
                Chip(label: Text(role)),
            ],
          ),
          if (owner.hasError)
            const Text('Não foi possível verificar a função de proprietário.'),
        ],
      );
    },
  );
}
