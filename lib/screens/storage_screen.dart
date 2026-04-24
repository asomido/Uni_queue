import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../services/supabase_service.dart';
import '../style.dart';
import '../widgets/common_widgets.dart';

class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key});

  static const String routeName = '/storage';

  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen> {
  bool _isLoading = false;
  String? _error;
  final String _bucket = 'uploads';

  Future<void> _pickAndUpload() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final result = await FilePicker.platform.pickFiles(withData: true);
      if (result == null || result.files.isEmpty) {
        setState(() => _isLoading = false);
        return;
      }

      final file = result.files.first;
      final bytes = file.bytes ?? Uint8List(0);
      final path = '${DateTime.now().millisecondsSinceEpoch}_${file.name}';

      await SupabaseService.client.storage.from(_bucket).uploadBinary(
            path,
            bytes,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Upload complete.')),
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: const Text(
          'Storage Uploads',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: GlassPage(
        child: Center(
          child: GlassPanel(
            borderRadius: 24,
            padding: const EdgeInsets.all(24),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Upload a file to Supabase Storage'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _isLoading ? null : () => ClickGuard.run(_pickAndUpload),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentBlue,
                ),
                child: Text(_isLoading ? 'Uploading...' : 'Choose File'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                ErrorPanel(message: 'Error: $_error'),
              ],
              const SizedBox(height: 8),
              const Text(
                'Bucket: uploads',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}
