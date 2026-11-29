import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../core/app_log.dart';
import '../../core/backup.dart';
import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/file_names.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/languages.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/platforms/login_sites.dart';
import '../../data/repositories/prefs.dart';
import '../../shared/widgets/widgets.dart';
import '../downloads/downloads_provider.dart';
import '../library/library_provider.dart';
import 'app_info_provider.dart';
import 'cookies_provider.dart';
import 'engine_update_provider.dart';
import 'error_log_dialog.dart';
import 'settings_provider.dart';
import 'update_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _checkUpdate(WidgetRef ref) async {
    await ref.read(updateProvider.notifier).check();
    final u = ref.read(updateProvider);
    if (u.status == UpdateStatus.upToDate && !AppConfig.repoConfigured) {
      showToast('Set repoOwner in app_config.dart to enable updates');
    } else if (u.status == UpdateStatus.error) {
      showToast(u.message ?? 'Could not check for updates');
    }
  }

  Future<void> _chooseFolder(BuildContext context, WidgetRef ref) async {
    final s = ref.read(settingsProvider);
    final choice = await showChoiceSheet<String>(
      context,
      title: 'Download folder',
      selected: s.saveTreeUri == null ? 'default' : 'custom',
      options: const [('Downloads/Nexbyte (default)', 'default'), ('Choose a folder…', 'custom')],
    );
    if (choice == null) return;
    final engine = ref.read(engineProvider);
    final n = ref.read(settingsProvider.notifier);
    final old = s.saveTreeUri;
    if (choice == 'default') {
      if (old != null) {
        n.clearSaveFolder();
        engine.releaseFolder(old).catchError((_) {});
      }
      return;
    }
    try {
      final picked = await engine.pickFolder();
      if (picked == null) return; // cancelled
      n.setSaveFolder(picked.uri, picked.name);
      if (old != null && old != picked.uri) engine.releaseFolder(old).catchError((_) {});
      showToast('New downloads are saved in ${picked.name}');
    } catch (_) {
      showToast('This folder cannot be used. Please choose another one');
    }
  }

  Future<void> _editTemplate(BuildContext context, WidgetRef ref) async {
    final t = await showTemplateDialog(context, current: ref.read(settingsProvider).fileNameTemplate);
    if (t != null) ref.read(settingsProvider.notifier).setFileNameTemplate(t);
  }

  Future<void> _chooseSubLangs(BuildContext context, WidgetRef ref) async {
    final current = ref.read(settingsProvider).subLangs;
    final known = {for (final l in kSubtitleLanguages) l.$1};
    final picked = await showLanguageSheet(
      context,
      title: 'Subtitle languages',
      note: 'These are selected for you on the Format screen when the video has them.',
      options: [
        for (final l in kSubtitleLanguages) (l.$1, l.$2),
        for (final c in current) if (!known.contains(c)) (c, c),
      ],
      selected: current.toSet(),
    );
    if (picked != null) ref.read(settingsProvider.notifier).setSubLangs(picked.toList()..sort());
  }

  Future<void> _checkEngine(WidgetRef ref) async {
    showToast('Checking download engine…');
    final r = await ref.read(engineUpdateProvider.notifier).check(auto: false);
    if (r == EngineCheck.updated) {
      showToast('Download engine updated');
    } else if (r == EngineCheck.upToDate) {
      showToast('Download engine is up to date');
    } else if (r == EngineCheck.busy) {
      showToast('Wait until your downloads finish, then try again');
    } else if (r == EngineCheck.failed) {
      showToast(ref.read(engineUpdateProvider).error ?? 'Could not check the download engine');
    }
  }

  Future<void> _importCookies(BuildContext context, WidgetRef ref) async {
    final ok = await showNxConfirm(
      context,
      title: 'Use your login cookies?',
      message: 'Optional. Pick a cookies.txt exported from your own account in your browser, so '
          'age-restricted or login-only links can work.\n\n'
          '• Use only your own account. No sharing, no DRM bypass.\n'
          '• The file stays on this phone, is sent only to the site you download from, and you can '
          'remove it anytime.\n'
          '• Many downloads from one account may get it limited by the site.',
      confirmLabel: 'Choose file',
    );
    if (!ok) return;
    final error = await ref.read(cookiesProvider.notifier).importFile();
    if (error == null) return; // cancelled
    showToast(error.isEmpty ? 'Cookies imported. They are used for new downloads' : error);
  }

  Future<void> _signIn(BuildContext context, WidgetRef ref) async {
    final id = await showChoiceSheet<String>(
      context,
      title: 'Sign in to which site?',
      selected: loginSites.first.id,
      options: [for (final s in loginSites) (s.name, s.id)],
    );
    if (id == null || !context.mounted) return;
    final site = loginSiteById(id);
    if (site == null) return;
    final ok = await showNxConfirm(
      context,
      title: 'Sign in to ${site.name}?',
      message: 'You sign in on the site\'s own page, inside Nexbyte. Nexbyte does not read or save your '
          'password. Only the login cookies stay on this phone, and they are sent only to this site '
          'when you download from it.\n\n'
          '• Use only your own account. No sharing, no DRM bypass.\n'
          '• Many downloads from one account may get it limited by the site.',
      confirmLabel: 'Open browser',
    );
    if (!ok) return;
    final error = await ref.read(cookiesProvider.notifier).signIn(site);
    if (error == null) return; // closed without signing in
    showToast(error.isEmpty ? 'Signed in to ${site.name}. It is used for new downloads' : error);
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref, String id) async {
    final name = loginSiteById(id)?.name ?? id;
    final ok = await showNxConfirm(
      context,
      title: 'Sign out of $name?',
      message: 'The login cookies for $name are deleted from this phone.',
      confirmLabel: 'Sign out',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(cookiesProvider.notifier).signOut(id);
    showToast('Signed out of $name');
  }

  Future<void> _removeCookies(BuildContext context, WidgetRef ref) async {
    final ok = await showNxConfirm(
      context,
      title: 'Remove cookies?',
      message: 'The cookies.txt saved in Nexbyte is deleted from this phone.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(cookiesProvider.notifier).remove();
    showToast('Cookies removed');
  }

  Future<void> _clearHistory(BuildContext context, WidgetRef ref) async {
    final ok = await showNxConfirm(
      context,
      title: 'Clear history?',
      message: 'This removes the lists. Downloaded files stay on your phone.',
      confirmLabel: 'Clear',
    );
    if (ok) {
      ref.read(libraryProvider.notifier).clear();
      ref.read(downloadsProvider.notifier).clearFinished();
    }
  }

  /// Saves the settings and the Library list as a JSON file in the download folder.
  Future<void> _backup(WidgetRef ref, String version) async {
    final prefs = ref.read(sharedPrefsProvider);
    final text = Backup.build(
      readPref: prefs.get,
      library: ref.read(libraryProvider),
      appVersion: version,
    );
    File? temp;
    try {
      temp = File('${Directory.systemTemp.path}/nexbyte_backup_${DateTime.now().microsecondsSinceEpoch}.json');
      await temp.writeAsString(text);
      final saved = await ref.read(engineProvider).saveToPublic(
            temp.path,
            Backup.fileName(),
            'application/json',
            treeUri: ref.read(settingsProvider).saveTreeUri,
          );
      showToast('Backup saved: ${saved['name'] ?? Backup.fileName()}');
    } catch (_) {
      AppLog.add('backup failed', 'could not save the backup file');
      showToast('Could not save the backup');
    } finally {
      try {
        await temp?.delete();
      } catch (_) {}
    }
  }

  /// Reads a backup file and brings back the settings and the Library list.
  /// Settings in the file replace the current ones; Library items are added to the list.
  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final ok = await showNxConfirm(
      context,
      title: 'Restore a backup?',
      message: 'Pick a backup file made by Nexbyte.\n\n'
          '• Settings in the file replace your current settings.\n'
          '• Downloads from the file are added to your Library. Nothing is removed.\n'
          '• Login cookies and the download folder are not part of a backup.',
      confirmLabel: 'Choose file',
    );
    if (!ok) return;
    try {
      final text = await ref.read(engineProvider).pickTextFile();
      if (text == null) return; // cancelled
      final backup = Backup.parse(text);
      final prefs = ref.read(sharedPrefsProvider);
      for (final e in backup.settings.entries) {
        final v = e.value;
        if (v is bool) {
          await prefs.setBool(e.key, v);
        } else if (v is int) {
          await prefs.setInt(e.key, v);
        } else if (v is String) {
          await prefs.setString(e.key, v);
        } else if (v is List<String>) {
          await prefs.setStringList(e.key, v);
        }
      }
      ref.invalidate(settingsProvider);
      final added = ref.read(libraryProvider.notifier).merge(backup.library);
      unawaited(ref.read(libraryProvider.notifier).refreshExistence());
      showToast('Restored ${backup.settings.length} settings and $added download${added == 1 ? '' : 's'}');
    } on FormatException catch (e) {
      showToast(e.message);
    } catch (e) {
      AppLog.add('restore failed', errorCodeOf(e));
      showToast(e is EngineException ? e.message : 'Could not read this file');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final update = ref.watch(updateProvider);
    final engineUpdate = ref.watch(engineUpdateProvider);
    final cookies = ref.watch(cookiesProvider);
    final version = ref.watch(appVersionProvider).valueOrNull ?? AppConfig.fallbackVersion;
    final engineVersion = ref.watch(engineVersionProvider).when(
          data: (v) => v,
          loading: () => '…',
          error: (_, __) => '—',
        );

    return ScreenScaffold(
      title: 'Settings',
      children: [
        NxCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: AppColors.limeSoft, borderRadius: BorderRadius.circular(14)),
                child: const Center(child: NxBrandMark(size: 28)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppConfig.appName, style: AppText.bodyStrong),
                    const SizedBox(height: 2),
                    Text('Version $version', style: AppText.metaSmall),
                  ],
                ),
              ),
              _StatusChip(status: update.status, onTap: () => _checkUpdate(ref)),
            ],
          ),
        ),
        const _SectionLabel('DOWNLOADS'),
        NxCard(
          child: Column(
            children: [
              _Row(
                icon: Icons.folder_rounded,
                title: 'Download folder',
                subtitle: s.saveTreeUri == null ? 'Downloads/Nexbyte' : (s.saveFolderName ?? 'Chosen folder'),
                onTap: () => _chooseFolder(context, ref),
              ),
              _Row(
                icon: Icons.drive_file_rename_outline_rounded,
                title: 'File name',
                subtitle: fileNamePreview(s.fileNameTemplate),
                onTap: () => _editTemplate(context, ref),
              ),
              _Row(
                icon: Icons.subtitles_rounded,
                title: 'Subtitle languages',
                subtitle: 'Chosen for you when a video has subtitles',
                value: s.subLangs.isEmpty ? 'None' : s.subLangs.map((c) => c.toUpperCase()).join(', '),
                onTap: () => _chooseSubLangs(context, ref),
              ),
              _Row(
                icon: Icons.tune_rounded,
                title: 'Default quality',
                subtitle: 'Preferred quality for new downloads',
                value: s.quality,
                onTap: () async {
                  final v = await showChoiceSheet<String>(
                    context,
                    title: 'Default quality',
                    selected: s.quality,
                    options: const [
                      ('Best', 'Best'),
                      ('1080p', '1080p'),
                      ('720p', '720p'),
                      ('480p', '480p'),
                      ('360p', '360p'),
                    ],
                  );
                  if (v != null) n.setQuality(v);
                },
              ),
              _Row(
                icon: Icons.wifi_rounded,
                title: 'Wi-Fi only',
                subtitle: "Don't use mobile data",
                trailing: NxToggle(label: 'Wi-Fi only', value: s.wifiOnly, onChanged: n.setWifiOnly),
              ),
              _Row(
                icon: Icons.replay_rounded,
                title: 'Retry automatically',
                subtitle: 'Up to 3 times when the connection drops',
                trailing: NxToggle(label: 'Retry automatically', value: s.autoRetry, onChanged: n.setAutoRetry),
              ),
              _Row(
                icon: Icons.layers_rounded,
                title: 'Max downloads',
                subtitle: 'At the same time',
                value: '${s.maxDownloads}',
                divider: false,
                onTap: () async {
                  final v = await showChoiceSheet<int>(
                    context,
                    title: 'Max simultaneous downloads',
                    selected: s.maxDownloads,
                    options: const [('1', 1), ('2', 2), ('3', 3), ('4', 4), ('5', 5)],
                  );
                  if (v != null) n.setMaxDownloads(v);
                },
              ),
            ],
          ),
        ),
        const _SectionLabel('ADVANCED'),
        NxCard(
          child: Column(
            children: [
              _Row(
                icon: Icons.vpn_key_rounded,
                title: 'Use login cookies',
                subtitle: _cookiesSubtitle(cookies),
                trailing: NxToggle(
                  label: 'Use login cookies',
                  value: cookies.active,
                  onChanged: (v) {
                    if (v && !cookies.info.imported) {
                      _signIn(context, ref);
                    } else {
                      ref.read(cookiesProvider.notifier).setEnabled(v);
                    }
                  },
                ),
              ),
              _Row(
                icon: Icons.public_rounded,
                title: 'Sign in with browser',
                subtitle: 'Log in to a site inside Nexbyte. Only the login cookies stay on this phone',
                onTap: cookies.busy ? null : () => _signIn(context, ref),
              ),
              for (final s in cookies.sites)
                _Row(
                  icon: Icons.check_circle_rounded,
                  title: loginSiteById(s.id)?.name ?? s.id,
                  subtitle: 'Signed in · ${formatAgo(s.savedAt)}',
                  value: 'Sign out',
                  onTap: () => _signOut(context, ref, s.id),
                ),
              _Row(
                icon: Icons.upload_file_rounded,
                title: cookies.info.imported ? 'Replace cookies.txt' : 'Import cookies.txt',
                subtitle: 'Another way: from your own account. Kept only on this phone',
                divider: cookies.info.imported,
                onTap: cookies.busy ? null : () => _importCookies(context, ref),
              ),
              if (cookies.info.imported)
                _Row(
                  icon: Icons.delete_outline_rounded,
                  title: 'Remove cookies',
                  subtitle: 'Deletes the saved cookies.txt',
                  danger: true,
                  divider: false,
                  onTap: () => _removeCookies(context, ref),
                ),
            ],
          ),
        ),
        const _SectionLabel('BACKUP & LOGS'),
        NxCard(
          child: Column(
            children: [
              _Row(
                icon: Icons.backup_rounded,
                title: 'Back up',
                subtitle: 'Save your settings and Library list as a file',
                onTap: () => _backup(ref, version),
              ),
              _Row(
                icon: Icons.restore_rounded,
                title: 'Restore',
                subtitle: 'Bring them back from a backup file',
                onTap: () => _restore(context, ref),
              ),
              _Row(
                icon: Icons.bug_report_rounded,
                title: 'Error log',
                subtitle: 'Stays on this phone. Copy it only if you want to report a problem',
                value: AppLog.isEmpty ? 'Empty' : '${AppLog.length}',
                divider: false,
                onTap: () async {
                  await showErrorLogDialog(
                    context,
                    appVersion: version,
                    engineVersion: engineVersion,
                    openUrl: ref.read(engineProvider).openUrl,
                  );
                  // The count on the row changes after "Clear".
                  if (context.mounted) (context as Element).markNeedsBuild();
                },
              ),
            ],
          ),
        ),
        const _SectionLabel('APP'),
        NxCard(
          child: Column(
            children: [
              _Row(
                icon: Icons.brightness_6_rounded,
                title: 'Theme',
                subtitle: 'Follow the phone, or always light or dark',
                value: _themeLabel(s.themeMode),
                onTap: () async {
                  final v = await showChoiceSheet<String>(
                    context,
                    title: 'Theme',
                    selected: s.themeMode,
                    options: const [('System default', 'system'), ('Light', 'light'), ('Dark', 'dark')],
                  );
                  if (v != null) n.setThemeMode(v);
                },
              ),
              _Row(
                icon: Icons.content_paste_rounded,
                title: 'Clipboard suggestion',
                subtitle: 'Offer a copied link on Home. Never stored or sent',
                trailing: NxToggle(
                  label: 'Clipboard suggestion',
                  value: s.clipboardSuggest,
                  onChanged: n.setClipboardSuggest,
                ),
              ),
              _Row(
                icon: Icons.memory_rounded,
                title: 'Check engine version',
                subtitle: _engineStatus(engineUpdate),
                value: 'yt-dlp $engineVersion',
                onTap: engineUpdate.running ? null : () => _checkEngine(ref),
              ),
              _Row(
                icon: Icons.autorenew_rounded,
                title: 'Auto-update engine',
                subtitle: 'Once a day, only when nothing is downloading',
                trailing: NxToggle(
                  label: 'Auto-update engine',
                  value: s.autoUpdateEngine,
                  onChanged: n.setAutoUpdateEngine,
                ),
              ),
              _Row(
                icon: Icons.system_update_rounded,
                title: 'Auto-check updates',
                subtitle: 'Look for a new version when the app opens',
                trailing: NxToggle(
                  label: 'Auto-check updates',
                  value: s.autoUpdateCheck,
                  onChanged: n.setAutoUpdateCheck,
                ),
              ),
              _Row(
                icon: Icons.code_rounded,
                title: 'Source code',
                subtitle: 'View the project on GitHub',
                onTap: () async {
                  try {
                    await ref.read(engineProvider).openUrl(AppConfig.repoUrl);
                  } catch (_) {
                    showToast('Could not open the link');
                  }
                },
              ),
              _Row(
                icon: Icons.delete_outline_rounded,
                title: 'Clear history',
                subtitle: 'Removes the lists, not your files',
                danger: true,
                divider: false,
                onTap: () => _clearHistory(context, ref),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _themeLabel(String mode) => switch (mode) {
      'system' => 'System',
      'light' => 'Light',
      _ => 'Dark',
    };

/// Second line of the cookies row: off, nothing imported yet, or what is imported.
String _cookiesSubtitle(CookiesState c) {
  if (!c.info.imported) return 'Optional. For age-restricted or login-only links';
  final at = c.info.savedAt;
  final when = at == null ? '' : ' · ${formatAgo(at)}';
  final sites = c.info.domains.take(2).join(', ');
  final more = c.info.domainCount > 2 ? ' +${c.info.domainCount - 2}' : '';
  final used = c.enabled ? 'In use' : 'Off';
  return '$used · ${c.info.count} cookies · $sites$more$when';
}

/// Second line of the engine row: result of the last check and when it happened.
String _engineStatus(EngineUpdateState e) {
  if (e.running) return 'Checking…';
  final at = e.checkedAt;
  final when = at == null ? '' : ' · ${formatAgo(at)}';
  return switch (e.last) {
    EngineCheck.updated => 'Updated$when',
    EngineCheck.upToDate => 'Up to date$when',
    EngineCheck.failed => 'Last check failed$when',
    _ => 'Tap to check for a newer version',
  };
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(text, style: AppText.sectionLabel),
    );
  }
}

/// Small pill in the header card: shows the update status, tap to check again.
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, required this.onTap});

  final UpdateStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      UpdateStatus.checking => 'Checking…',
      UpdateStatus.upToDate => 'Up to date',
      UpdateStatus.error => 'Retry',
      _ => 'Check update',
    };
    final good = status == UpdateStatus.upToDate;
    return Semantics(
      button: true,
      label: 'Check for app update',
      child: InkWell(
        onTap: status == UpdateStatus.checking ? null : onTap,
        borderRadius: BorderRadius.circular(999),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: good ? AppColors.limeSoft : AppColors.bg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: good ? const Color(0x00000000) : AppColors.border),
              ),
              child: Text(
                label,
                style: AppText.metaSmall.copyWith(
                  color: good ? AppColors.lime : AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.divider = true,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final accent = danger ? AppColors.error : AppColors.lime;
    final row = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: AppColors.border)) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: danger ? AppColors.error.withAlpha(0x1F) : AppColors.limeSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: danger ? AppText.body.copyWith(color: AppColors.error) : AppText.body),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AppText.metaSmall),
                ],
              ],
            ),
          ),
          if (value != null && value!.isNotEmpty) ...[
            const SizedBox(width: 8),
            Flexible(child: Text(value!, style: AppText.meta, textAlign: TextAlign.end, overflow: TextOverflow.ellipsis)),
          ],
          if (trailing != null) trailing!,
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: AppColors.radioOff, size: 20),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(button: true, child: InkWell(onTap: onTap, child: row));
  }
}
