import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'authority.dart';
import 'login.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _askCode(BuildContext context) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Authority access'),
        content: TextField(
            controller: c,
            decoration: const InputDecoration(labelText: 'Access code')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
            onPressed: () async {
              final r = await appState.unlockAuthority(c.text);
              if (ctx.mounted) Navigator.pop(ctx, r);
            },
            child: const Text('Unlock'),
          ),
        ],
      ),
    );
    if (ok == false && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Wrong access code')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Profile & Settings')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            Center(
              child: Column(children: [
                const Logo(size: 84),
                const SizedBox(height: 12),
                Text(appState.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                Text(appState.email.isEmpty ? 'Local profile (no account)' : appState.email,
                    style: const TextStyle(color: kMuted)),
              ]),
            ),
            const SectionTitle('Preferences'),
            PCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.cloud_off_rounded),
                  title: const Text('Offline mode', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Save data on device only', style: TextStyle(color: kMuted)),
                  value: appState.offlineMode,
                  onChanged: appState.setOffline,
                ),
                const Divider(color: kBorder),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Hazard alerts', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Nearby & high-risk warnings', style: TextStyle(color: kMuted)),
                  value: appState.alerts,
                  onChanged: appState.setAlerts,
                ),
              ]),
            ),
            const SectionTitle('Data sync'),
            PCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Icon(Icons.sync),
                  const SizedBox(width: 12),
                  Expanded(child: Text('${appState.pending} report(s) pending sync', style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: (appState.offlineMode || appState.syncing)
                      ? null
                      : () async {
                          final ok = await appState.syncNow();
                          if (ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('All reports synced')));
                          }
                        },
                  icon: appState.syncing
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text(appState.offlineMode ? 'Turn off offline mode to sync' : 'Sync now'),
                ),
              ]),
            ),
            const SectionTitle('Authority'),
            PCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Icon(Icons.admin_panel_settings_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                        appState.authority
                            ? 'Authority access enabled'
                            : 'For municipal / road department staff',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ]),
                const SizedBox(height: 14),
                if (appState.authority) ...[
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const AuthorityScreen())),
                    icon: const Icon(Icons.dashboard_customize_outlined),
                    label: const Text('Open authority dashboard'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                      onPressed: appState.lockAuthority,
                      child: const Text('Disable authority access')),
                ] else
                  OutlinedButton.icon(
                    onPressed: () => _askCode(context),
                    icon: const Icon(Icons.key_rounded),
                    label: const Text('Enter access code'),
                  ),
              ]),
            ),
            const SectionTitle('About'),
            const PCard(
              child: Text(
                'SYNAPSE X v1.0\nAI Detection + GPS Intelligence + Community Reporting + Predictive Road Safety + 3D Visualization.',
                style: TextStyle(height: 1.5),
              ),
            ),
            const SizedBox(height: 22),
            OutlinedButton.icon(
              onPressed: () async {
                await appState.logout();
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
            ),
          ],
        ),
      ),
    );
  }
}
