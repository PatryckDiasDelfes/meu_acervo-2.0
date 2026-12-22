import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../account/data/account_personal_content.dart';
import '../../../auth/presentation/controllers/session_controller.dart';

class ProfileIdentityEditor extends StatefulWidget {
  const ProfileIdentityEditor({
    super.key,
    required this.session,
    required this.owner,
    required this.name,
    required this.initials,
  });

  final SessionController session;
  final String owner, name, initials;

  @override
  State<ProfileIdentityEditor> createState() => _ProfileIdentityEditorState();
}

class _ProfileIdentityEditorState extends State<ProfileIdentityEditor> {
  late final _preferences = SharedPreferencesAsync();
  Uint8List? _avatar;
  bool _busy = true;
  bool _loadFailed = false;
  String get _key => 'profile_avatar:${widget.owner}';

  AccountPersonalContent get _content => AccountPersonalContent(
    api: context.read<AcervoApi>(),
    preferences: _preferences,
    owner: widget.owner,
    cacheKey: _key,
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    String? cached;
    try {
      cached = await _preferences.getString(_key);
      _showAvatar(cached);
    } catch (_) {
      cached = null;
    }
    if (!mounted) return;
    try {
      _showAvatar(await _content.load(cached));
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showAvatar(String? value) {
    if (!mounted) return;
    final bytes = value == null || value.isEmpty ? null : base64Decode(value);
    setState(() {
      _avatar = bytes;
      _loadFailed = false;
    });
  }

  Future<void> _photo({bool remove = false}) async {
    setState(() => _busy = true);
    try {
      if (remove) {
        _showAvatar(await _content.save(''));
        return;
      }
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 384,
        maxHeight: 384,
        imageQuality: 75,
      );
      if (file == null) return;
      if (await file.length() > 250000) throw const FormatException();
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      _showAvatar(await _content.save(base64Encode(bytes)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar a foto.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editBio() async {
    var value = widget.session.profileBio;
    final bio = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar bio'),
        content: TextFormField(
          initialValue: value,
          maxLength: 280,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Sobre você'),
          onChanged: (text) => value = text,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, value.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (!mounted || bio == null) return;
    setState(() => _busy = true);
    try {
      await widget.session.saveProfileBio(widget.owner, bio);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível salvar a bio. Tente novamente.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: theme.colorScheme.secondary,
              foregroundColor: theme.colorScheme.onSecondary,
              foregroundImage: _avatar == null ? null : MemoryImage(_avatar!),
              child: Text(
                widget.initials,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSecondary,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                widget.name,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        if (widget.session.profileBio.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              widget.session.profileBio,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
        if (_loadFailed)
          TextButton(
            onPressed: _busy
                ? null
                : () {
                    setState(() => _busy = true);
                    _load();
                  },
            child: const Text('Tentar sincronizar a foto'),
          ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton.icon(
              onPressed: _busy ? null : _photo,
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Trocar foto'),
            ),
            if (_avatar != null)
              TextButton(
                onPressed: _busy ? null : () => _photo(remove: true),
                child: const Text('Remover foto'),
              ),
            TextButton.icon(
              onPressed: _busy ? null : _editBio,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar bio'),
            ),
          ],
        ),
      ],
    );
  }
}
