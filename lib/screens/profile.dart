import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'authority.dart';
import 'login.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _editName(BuildContext context) async {
    var text = appState.name;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Edit name')),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          maxLength: 30,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: tr('Full name')),
          onChanged: (v) => text = v,
          onFieldSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, text),
              child: Text(tr('Save'))),
        ],
      ),
    );
    if (result != null) await appState.setName(result);
  }

  Future<void> _changePhoto(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(tr('Take photo')),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(tr('Gallery')),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
          if (appState.avatarPath.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(tr('Remove photo')),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
        ]),
      ),
    );
    if (choice == null) return;
    try {
      if (choice == 'remove') {
        await appState.setAvatar(null);
        return;
      }
      final x = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );
      if (x != null) await appState.setAvatar(await x.readAsBytes());
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(tr('Could not open the camera or gallery'))));
      }
    }
  }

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
                GestureDetector(
                  onTap: () => _changePhoto(context),
                  child: Stack(alignment: AlignmentDirectional.bottomEnd, children: [
                    if (appState.avatarPath.isEmpty)
                      const Logo(size: 96)
                    else
                      ClipOval(
                        child: Image.file(
                          File(appState.avatarPath),
                          width: 96,
                          height: 96,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Logo(size: 96),
                        ),
                      ),
                    const CircleAvatar(
                        radius: 15, child: Icon(Icons.photo_camera, size: 16)),
                  ]),
                ),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const SizedBox(width: 48), // balances the pencil button
                  Flexible(
                    child: Text(appState.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  ),
                  IconButton(
                    tooltip: tr('Edit name'),
                    onPressed: () => _editName(context),
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                ]),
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
