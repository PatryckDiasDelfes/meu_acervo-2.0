import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  bool _busy = false;
  String get _key => 'profile_avatar:${widget.owner}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final value = await _preferences.getString(_key);
      if (mounted && value != null) {
        setState(() => _avatar = base64Decode(value));
      }
    } catch (_) {
      // A missing or unreadable photo falls back to the user's initials.
    }
  }

  Future<void> _photo({bool remove = false}) async {
    setState(() => _busy = true);
    try {
      if (remove) {
        await _preferences.remove(_key);
        if (mounted) setState(() => _avatar = null);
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
      await _preferences.setString(_key, base64Encode(bytes));
      if (mounted) setState(() => _avatar = bytes);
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
              radius: 32,
              backgroundColor: theme.colorScheme.secondary,
              foregroundColor: theme.colorScheme.onSecondary,
              foregroundImage: _avatar == null ? null : MemoryImage(_avatar!),
              child: Text(widget.initials),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(widget.name, style: theme.textTheme.headlineSmall),
            ),
          ],
        ),
        if (widget.session.profileBio.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(widget.session.profileBio),
          ),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: _busy ? null : _photo,
              child: const Text('Trocar foto'),
            ),
            if (_avatar != null)
              TextButton(
                onPressed: _busy ? null : () => _photo(remove: true),
                child: const Text('Remover foto'),
              ),
            TextButton(
              onPressed: _busy ? null : _editBio,
              child: const Text('Editar bio'),
            ),
          ],
        ),
      ],
    );
  }
}
