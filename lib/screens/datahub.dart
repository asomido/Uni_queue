import 'package:flutter/material.dart';

import '../widgets/common_widgets.dart';
import 'services_list.dart';
import 'storage_screen.dart';
import 'tickets_list.dart';

class DataHubScreen extends StatelessWidget {
  const DataHubScreen({super.key});

  static const String routeName = '/datahub';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: const Text(
          'Data Hub',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: GlassPage(
        child: Center(
          child: GlassPanel(
            borderRadius: 24,
            padding: const EdgeInsets.all(24),
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
              _HubButton(
                label: 'Services (CRUD)',
                icon: Icons.build_rounded,
                onTap: () => Navigator.pushNamed(
                  context,
                  ServicesListScreen.routeName,
                ),
              ),
              _HubButton(
                label: 'Tickets (List/Detail)',
                icon: Icons.confirmation_number_rounded,
                onTap: () => Navigator.pushNamed(
                  context,
                  TicketsListScreen.routeName,
                ),
              ),
              _HubButton(
                label: 'Storage Uploads',
                icon: Icons.cloud_upload_rounded,
                onTap: () => Navigator.pushNamed(
                  context,
                  StorageScreen.routeName,
                ),
              ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HubButton extends StatelessWidget {
  const _HubButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => ClickGuard.run(onTap),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.black),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
