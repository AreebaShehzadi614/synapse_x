import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'authority.dart';
import 'login.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appState, langCtl]),
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(tr('Profile & Settings'))),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            Center(
              child: Column(children: [
                const Logo(size: 84),
                const SizedBox(height: 12),
                Text(appState.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                Text(appState.email.isEmpty ? tr('Local profile (no account)') : appState.email,
                    style: const TextStyle(color: kMuted)),
              ]),
            ),
            SectionTitle(tr('Preferences')),
            PCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    const Icon(Icons.language),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(tr('Language'),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    ChoiceChip(
                      label: const Text('English'),
                      selected: !langCtl.ur,
                      onSelected: (_) => langCtl.set(false),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('اردو'),
                      selected: langCtl.ur,
                      onSelected: (_) => langCtl.set(true),
                    ),
                  ]),
                ),
                const Divider(color: kBorder),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.cloud_off_rounded),
                  title: Text(tr('Offline mode'), style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(tr('Save data on device only'), style: TextStyle(color: kMuted)),
                  value: appState.offlineMode,
                  onChanged: appState.setOffline,
                ),
                const Divider(color: kBorder),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: Text(tr('Hazard alerts'), style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(tr('Nearby & high-risk warnings'), style: TextStyle(color: kMuted)),
                  value: appState.alerts,
                  onChanged: appState.setAlerts,
                ),
              ]),
            ),
            SectionTitle(tr('Data sync')),
            PCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Icon(Icons.sync),
                  const SizedBox(width: 12),
                  Expanded(child: Text(tr('{n} report(s) pending sync', {'n': appState.pending}), style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: (appState.offlineMode || appState.syncing)
                      ? null
                      : () async {
                          final ok = await appState.syncNow();
                          if (ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('All reports synced'))));
                          }
                        },
                  icon: appState.syncing
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text(appState.offlineMode ? tr('Turn off offline mode to sync') : tr('Sync now')),
                ),
              ]),
            ),
            SectionTitle(tr('Authority')),
            PCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Icon(Icons.admin_panel_settings_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                        appState.authority
                            ? tr('Authority access enabled')
                            : tr('Authority access is given by the administrator'),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ]),
                const SizedBox(height: 14),
                if (appState.authority)
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const AuthorityScreen())),
                    icon: const Icon(Icons.dashboard_customize_outlined),
                    label: Text(tr('Open authority dashboard')),
                  )
                else if (appState.cloudUser) ...[
                  Text(tr('Send your user ID to the administrator to get access.'),
                      style: const TextStyle(color: kMuted, fontSize: 12)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: appState.uid));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(tr('User ID copied'))));
                      }
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(tr('Copy my user ID')),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await appState.checkAuthority();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(appState.authority
                                ? tr('Authority access enabled')
                                : tr('No authority access yet'))));
                      }
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(tr('Check access again')),
                  ),
                ] else
                  Text(tr('Login with an online account to use authority access.'),
                      style: const TextStyle(color: kMuted, fontSize: 12)),
              ]),
            ),
            SectionTitle(tr('About')),
            PCard(
              child: Text(
                tr('SYNAPSE X v1.0\nAI Detection + GPS Intelligence + Community Reporting + Predictive Road Safety + 3D Visualization.'),
                style: const TextStyle(height: 1.5),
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
              label: Text(tr('Logout')),
            ),
          ],
        ),
      ),
    );
  }
}
