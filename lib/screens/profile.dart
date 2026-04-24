import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_service.dart';
import '../widgets/common_widgets.dart';
import 'login.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  static const String routeName = '/profile';

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameController = TextEditingController();
  bool _isLoading = true;
  bool _isSaving = false;
  String? _avatarUrl;
  String? _avatarPath;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final user = SupabaseService.client.auth.currentUser;
      if (user == null) {
        throw 'You must log in first.';
      }

      final profile = await SupabaseService.client
          .from('profiles')
          .select('full_name,avatar_url,avatar_path')
          .eq('id', user.id)
          .maybeSingle();

      _nameController.text = profile?['full_name'] as String? ?? '';
      _avatarPath = profile?['avatar_path'] as String?;

      _avatarUrl = await _resolveAvatarUrl(_avatarPath) ??
          (profile?['avatar_url'] as String?);

      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _pickAndUploadAvatar() async {
    try {
      final user = SupabaseService.client.auth.currentUser;
      if (user == null) throw 'You must log in first.';

      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (!mounted) return;
      if (result == null) return;

      final file = result.files.single;
      if (file.bytes == null) {
        throw 'Unable to read image bytes.';
      }
      final ext = (file.extension ?? '').toLowerCase();
      if (ext != 'png' && ext != 'jpg' && ext != 'jpeg') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Only PNG or JPG files are allowed.'),
          ),
        );
        return;
      }

      setState(() => _isSaving = true);

      final path =
          '${user.id}/profile_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await SupabaseService.client.storage.from('uploads').uploadBinary(
            path,
            file.bytes!,
            fileOptions: FileOptions(
              contentType: ext == 'png' ? 'image/png' : 'image/jpeg',
              upsert: true,
            ),
          );

      final signedUrl =
          await _resolveAvatarUrl(path) ?? '';

      if (signedUrl.isNotEmpty) {
        await SupabaseService.client
            .from('profiles')
            .update({'avatar_url': signedUrl, 'avatar_path': path})
            .eq('id', user.id);
      }

      if (_avatarPath != null && _avatarPath!.isNotEmpty) {
        await SupabaseService.client.storage
            .from('uploads')
            .remove([_avatarPath!]);
      }

      if (!mounted) return;
      setState(() {
        _avatarUrl = signedUrl.isEmpty ? null : signedUrl;
        _avatarPath = path;
        _isSaving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showErrorSnackBar(context, 'Error: $e');
    }
  }

  Future<void> _saveProfile() async {
    try {
      final user = SupabaseService.client.auth.currentUser;
      if (user == null) throw 'You must log in first.';

      setState(() => _isSaving = true);

      await SupabaseService.client.from('profiles').update({
        'full_name': _nameController.text.trim(),
      }).eq('id', user.id);

      if (!mounted) return;
      setState(() => _isSaving = false);
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showErrorSnackBar(context, 'Error: $e');
    }
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Log out?'),
          content: const Text('Are you sure you want to log out?'),
          actions: [
            TextButton(
              onPressed: () =>
                  ClickGuard.run(() => Navigator.pop(context, false)),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () =>
                  ClickGuard.run(() => Navigator.pop(context, true)),
              child: const Text('Log out'),
            ),
          ],
        );
      },
    );

    if (shouldLogout == true) {
      await SupabaseService.client.auth.signOut();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        LoginScreen.routeName,
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const GlassAppBar(
        title: Text(
          'Profile',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: GlassPage(
        child: Center(
          child: _isLoading
              ? const CircularProgressIndicator()
              : GlassPanel(
                  borderRadius: 24,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                  child: SizedBox(
                    width: 520,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildAvatar(),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _isSaving
                                ? null
                                : () => ClickGuard.run(_pickAndUploadAvatar),
                            child: const Text(
                              'Upload Profile Picture',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            label: 'Name',
                            controller: _nameController,
                          ),
                          const SizedBox(height: 16),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: ErrorPanel(message: _error!),
                            ),
                          ElevatedButton.icon(
                            onPressed: _isSaving
                                ? null
                                : () => ClickGuard.run(_saveProfile),
                            icon: const Icon(Icons.save, color: Colors.black),
                            label: const Text(
                              'Save',
                              style: TextStyle(color: Colors.black),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                          const SizedBox(height: 12),
                          GlassPanel(
                            borderRadius: 18,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: TextButton.icon(
                              onPressed: () => ClickGuard.run(_confirmLogout),
                              icon:
                                  const Icon(Icons.logout, color: Colors.black),
                              label: const Text(
                                'Log out',
                                style: TextStyle(color: Colors.black),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    const size = 96.0;
    if (_avatarUrl == null || _avatarUrl!.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.2),
          border: Border.all(color: Colors.white.withValues(alpha: 0.6)),
        ),
        child: const Icon(Icons.person, color: Colors.white, size: 40),
      );
    }
    return ClipOval(
      child: Image.network(
        _avatarUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
      ),
    );
  }

  Future<String?> _resolveAvatarUrl(String? path) async {
    if (path == null || path.isEmpty) return null;
    try {
      return await SupabaseService.client.storage
          .from('uploads')
          .createSignedUrl(path, 3600);
    } catch (_) {
      return null;
    }
  }
}
