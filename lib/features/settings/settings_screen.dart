import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_config.dart';
import '../../core/app_log.dart';
import '../../core/backup.dart';
import '../../core/messenger.dart';
import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/file_names.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/languages.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/repositories/docs_repository.dart';
import '../../data/repositories/prefs.dart';
import '../../shared/widgets/widgets.dart';
import '../downloads/downloads_provider.dart';
import '../library/library_provider.dart';
import 'app_icon.dart';
import 'app_icon_picker.dart';
import 'app_info_provider.dart';
import 'engine_update_provider.dart';
import 'error_log_dialog.dart';
import 'settings_provider.dart';
import 'update_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _checkUpdate(WidgetRef ref) async {
    await ref.read(updateProvider.notifier).check();
    final u = ref.read(updateProvider);
    if (u.status == UpdateStatus.error) {
      showToast(u.message ?? 'Could not check for updates');
    }
  }

  Future<void> _chooseAppIcon(BuildContext context, WidgetRef ref) async {
    final picked = await showNxPopup<String>(
      context,
      builder: (_) => AppIconPicker(selected: ref.read(appIconProvider)),
    );
    if (picked == null) return;
    final ok = await ref.read(appIconProvider.notifier).select(picked);
    showToast(ok ? 'Icon changed. Your home screen can take a few seconds to show it' : 'Could not change the icon');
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
        showToast('New downloads are saved in Downloads/Nexbyte again');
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
    // The popup does not accept an empty name; this keeps the setting safe even so.
    if (t != null && t.trim().isNotEmpty) ref.read(settingsProvider.notifier).setFileNameTemplate(t);
  }

  Future<void> _chooseSubLangs(BuildContext context, WidgetRef ref) async {
    final current = ref.read(settingsProvider).subLangs;
    final known = {for (final l in kSubtitleLanguages) l.$1};
    final picked = await showLanguageSheet(
      context,
      title: 'Subtitle languages',
      note: 'These are preselected when you turn on Subtitles on the Format screen, if the video has them.',
      options: [
        for (final l in kSubtitleLanguages) (l.$1, l.$2),
        for (final c in current) if (!known.contains(c)) (c, c),
      ],
      selected: current.toSet(),
    );
    if (picked != null) ref.read(settingsProvider.notifier).setSubLangs(picked.toList()..sort());
  }

  Future<void> _checkEngine(BuildContext context, WidgetRef ref, {bool allowMobileData = false}) async {
    final r = await ref.read(engineUpdateProvider.notifier).check(auto: false, allowMobileData: allowMobileData);
    if (r == EngineCheck.needsMobileData) {
      if (!context.mounted) return;
      final ok = await showNxConfirm(
        context,
        title: 'Use mobile data?',
        message: 'You are not on Wi-Fi. Updating yt-dlp downloads a file over mobile data.',
        confirmLabel: 'Update',
      );
      if (ok && context.mounted) await _checkEngine(context, ref, allowMobileData: true);
      return;
    }
    if (r == EngineCheck.updated) {
      showToast('yt-dlp updated');
    } else if (r == EngineCheck.upToDate) {
      showToast('yt-dlp is up to date');
    } else if (r == EngineCheck.busy) {
      showToast('Wait until your downloads finish, then try again');
    } else if (r == EngineCheck.failed) {
      showToast(ref.read(engineUpdateProvider).error ?? 'Could not update yt-dlp');
    }
  }

  Future<void> _clearHistory(BuildContext context, WidgetRef ref) async {
    final ok = await showNxConfirm(
      context,
      title: 'Clear history?',
      message: 'This removes the lists. Downloaded files stay on your phone.',
      confirmLabel: 'Clear',
      destructive: true,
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
      final st = ref.read(settingsProvider);
      final folder = st.saveTreeUri == null ? 'Downloads/Nexbyte' : (st.saveFolderName ?? 'the chosen folder');
      final savedUri = saved['uri']?.toString();
      showToast(
        'Backup saved in $folder: ${saved['name'] ?? Backup.fileName()}',
        // Keeping a copy somewhere else is the usual next step for a backup.
        actionLabel: savedUri == null || savedUri.isEmpty ? null : 'Share',
        onAction: savedUri == null || savedUri.isEmpty
            ? null
            : () async {
                try {
                  await ref.read(engineProvider).shareFile(savedUri, 'application/json');
                } catch (_) {
                  showToast('Could not share the backup');
                }
              },
      );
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
          '• Settings in the file replace your current settings, including newer ones the backup does not contain.\n'
          '• Downloads from the file are added to your Library. Nothing is removed.\n'
          '• The download folder is not part of a backup.\n'
          '• Files from another phone will show as missing until you download them again.',
      confirmLabel: 'Choose file',
    );
    if (!ok) return;
    try {
      final text = await ref.read(engineProvider).pickTextFile();
      if (text == null) return; // cancelled
      final backup = Backup.parse(text);
      final prefs = ref.read(sharedPrefsProvider);
      // The dialog promises a replace. An older backup has no key for a setting added
      // later, so put those back to their defaults instead of leaving a hybrid state.
      const defaults = SettingsState();
      final defaultValues = <String, Object>{
        'quality': defaults.quality,
        'wifi_only': defaults.wifiOnly,
        'max_downloads': defaults.maxDownloads,
        'auto_update': defaults.autoUpdateCheck,
        'auto_update_engine': defaults.autoUpdateEngine,
        'theme_mode': defaults.themeMode,
        'name_template': defaults.fileNameTemplate,
        'sub_langs': defaults.subLangs,
        'clipboard_suggest': defaults.clipboardSuggest,
        'auto_retry': defaults.autoRetry,
      };
      for (final key in Backup.backupSettingKeys) {
        if (backup.settings.containsKey(key)) continue;
        final v = defaultValues[key]!;
        if (v is bool) {
          await prefs.setBool(key, v);
        } else if (v is int) {
          await prefs.setInt(key, v);
        } else if (v is String) {
          await prefs.setString(key, v);
        } else if (v is List<String>) {
          await prefs.setStringList(key, v);
        }
      }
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

  Future<void> _openLink(WidgetRef ref, String url) async {
    try {
      await ref.read(engineProvider).openUrl(url);
    } catch (_) {
      showToast('Could not open the link');
    }
  }

  /// A row that opens one of the pages under About.
  Widget _docRow(BuildContext context, AppDoc doc, IconData icon, String subtitle) => _Row(
        icon: icon,
        title: doc.title,
        subtitle: subtitle,
        onTap: () => context.push('/about/${doc.slug}'),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final appIcon = ref.watch(appIconProvider);
    final update = ref.watch(updateProvider);
    final engineUpdate = ref.watch(engineUpdateProvider);
    final version = ref.watch(appVersionProvider).value ?? AppConfig.fallbackVersion;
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
          child: Builder(
            builder: (context) {
              final chip = _StatusChip(status: update.status, onTap: () => _checkUpdate(ref));
              // With large text the chip gets its own line, so the name keeps the full width.
              final chipBelow = MediaQuery.textScalerOf(context).scale(14) / 14 > 1.2;
              final head = Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: AppColors.limeSoft, borderRadius: BorderRadius.circular(AppRadius.card)),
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
                  if (!chipBelow) chip,
                ],
              );
              if (!chipBelow) return head;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [head, const SizedBox(height: 8), chip],
              );
            },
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
                subtitle: 'Preselected when you turn on Subtitles',
                value: s.subLangs.isEmpty
                    ? 'None'
                    : s.subLangs.length > 2
                        ? '${s.subLangs.length} languages'
                        : s.subLangs.map(languageName).join(', '),
                onTap: () => _chooseSubLangs(context, ref),
              ),
              _Row(
                icon: Icons.tune_rounded,
                title: 'Video quality',
                subtitle: 'Preferred for new videos. Best = highest available',
                value: s.quality,
                onTap: () async {
                  final v = await showChoiceSheet<String>(
                    context,
                    title: 'Video quality',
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
                subtitle: 'Applies to new downloads',
                trailing: NxToggle(label: 'Wi-Fi only', value: s.wifiOnly, onChanged: n.setWifiOnly),
                onTap: () => n.setWifiOnly(!s.wifiOnly),
                showChevron: false,
              ),
              _Row(
                icon: Icons.replay_rounded,
                title: 'Retry automatically',
                subtitle: 'Up to 3 times when the connection drops',
                trailing: NxToggle(label: 'Retry automatically', value: s.autoRetry, onChanged: n.setAutoRetry),
                onTap: () => n.setAutoRetry(!s.autoRetry),
                showChevron: false,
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
                icon: Icons.apps_rounded,
                title: 'App icon',
                subtitle: 'Choose the icon on your home screen',
                value: appIconById(appIcon).label,
                onTap: () => _chooseAppIcon(context, ref),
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
                onTap: () => n.setClipboardSuggest(!s.clipboardSuggest),
                showChevron: false,
              ),
              _Row(
                icon: Icons.system_update_rounded,
                title: 'Check for app updates',
                subtitle: 'When the app opens or comes back. A new version shows the update screen',
                trailing: NxToggle(
                  label: 'Check for app updates',
                  value: s.autoUpdateCheck,
                  onChanged: n.setAutoUpdateCheck,
                ),
                onTap: () => n.setAutoUpdateCheck(!s.autoUpdateCheck),
                showChevron: false,
                divider: false,
              ),
            ],
          ),
        ),
        const _SectionLabel('ENGINE'),
        NxCard(
          child: Column(
            children: [
              _Row(
                icon: Icons.memory_rounded,
                title: 'Update yt-dlp',
                subtitle: _engineStatus(engineUpdate),
                value: engineVersion,
                busy: engineUpdate.running,
                onTap: engineUpdate.running ? null : () => _checkEngine(context, ref),
              ),
              _Row(
                icon: Icons.autorenew_rounded,
                title: 'Update yt-dlp automatically',
                subtitle: 'Once a day, on Wi-Fi, when nothing is downloading',
                trailing: NxToggle(
                  label: 'Update yt-dlp automatically',
                  value: s.autoUpdateEngine,
                  onChanged: n.setAutoUpdateEngine,
                ),
                onTap: () => n.setAutoUpdateEngine(!s.autoUpdateEngine),
                showChevron: false,
                divider: false,
              ),
            ],
          ),
        ),
        const _SectionLabel('DATA'),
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
              ValueListenableBuilder<int>(
                valueListenable: AppLog.revision,
                builder: (context, _, __) => _Row(
                  icon: Icons.bug_report_rounded,
                  title: 'Error log',
                  subtitle: 'Stays on this phone',
                  value: AppLog.isEmpty ? 'Empty' : '${AppLog.length} ${AppLog.length == 1 ? 'entry' : 'entries'}',
                  onTap: () => showErrorLogDialog(
                    context,
                    appVersion: version,
                    engineVersion: engineVersion,
                    openUrl: ref.read(engineProvider).openUrl,
                  ),
                ),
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
        const _SectionLabel('ABOUT'),
        NxCard(
          child: Column(
            children: [
              _docRow(context, AppDoc.help, Icons.help_outline_rounded, 'Fix common problems'),
              _docRow(context, AppDoc.privacy, Icons.shield_outlined, 'What stays on your phone'),
              _docRow(context, AppDoc.licenses, Icons.balance_rounded, 'Nexbyte and the software it uses'),
              _Row(
                icon: Icons.code_rounded,
                title: 'Source code',
                subtitle: 'View the project on GitHub',
                divider: false,
                onTap: () => _openLink(ref, AppConfig.repoUrl),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('${AppConfig.appName} $version · GPL-3.0', style: AppText.metaSmall, textAlign: TextAlign.center),
      ],
    );
  }
}

String _themeLabel(String mode) => switch (mode) {
      'system' => 'System default',
      'light' => 'Light',
      _ => 'Dark',
    };

/// Second line of the engine row: result of the last check and when it happened.
String _engineStatus(EngineUpdateState e) {
  if (e.running) return 'Updating…';
  final at = e.checkedAt;
  final when = at == null ? '' : ' · ${formatAgo(at)}';
  return switch (e.last) {
    EngineCheck.updated => 'Updated$when',
    EngineCheck.upToDate => 'Up to date$when',
    EngineCheck.failed => 'Last update failed$when',
    _ => 'Tap to update to the newest version',
  };
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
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
      UpdateStatus.downloading => 'Downloading…',
      UpdateStatus.ready => 'Install update',
      _ => 'Check update',
    };
    final good = status == UpdateStatus.upToDate;
    final checking = status == UpdateStatus.checking;
    return NxRowSemantics(
      button: true,
      enabled: !checking, // a disabled button while the check runs
      label: switch (status) {
        UpdateStatus.checking => 'Checking for app update',
        UpdateStatus.downloading => 'Downloading app update',
        UpdateStatus.ready => 'Install app update',
        _ => 'Check for app update',
      },
      excludeSemantics: true,
      child: InkWell(
        onTap: checking ? null : onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: AnimatedContainer(
              duration: nxMotion(context, 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: good ? AppColors.limeSoft : AppColors.bg,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: good ? const Color(0x00000000) : AppColors.border, width: 0.5),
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
    this.showChevron = true,
    this.busy = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;
  final bool danger;

  /// False for a switch row: tapping anywhere on the row flips the switch, so there is no arrow.
  final bool showChevron;

  /// The row's action is running: a small spinner takes the place of the arrow.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    // iOS-style list row: plain monochrome icon, title and a smaller grey subtitle, and a hairline
    // divider that starts at the text (not at the card edge).
    final accent = danger ? AppColors.error : AppColors.muted;
    final row = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: (danger ? AppText.body.copyWith(color: AppColors.error) : AppText.body).copyWith(fontWeight: FontWeight.w600)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AppText.metaSmall.copyWith(fontSize: AppText.small)),
                ],
              ],
            ),
          ),
          if (value != null && value!.isNotEmpty) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(value!, style: AppText.meta, textAlign: TextAlign.end, overflow: TextOverflow.ellipsis),
            ),
          ],
          if (trailing != null) trailing!,
          if (busy) ...[
            const SizedBox(width: 8),
            Semantics(
              label: 'Working',
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.lime),
              ),
            ),
          ] else if (onTap != null && showChevron) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: AppColors.radioOff, size: 20),
          ],
        ],
      ),
    );
    // A switch row keeps only the switch's own accessibility node (no second "button" for the row).
    // A tap on a switch row flips the switch, so it gives the same light tick as the switch itself.
    final tappable = onTap == null
        ? row
        : NxRowSemantics(
            button: showChevron,
            child: InkWell(
              onTap: () {
                if (!showChevron) nxHaptic(NxHaptic.selection);
                onTap!();
              },
              excludeFromSemantics: !showChevron,
              child: row,
            ),
          );
    if (!divider) return tappable;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        tappable,
        Padding(
          padding: const EdgeInsets.only(left: 50),
          child: Container(height: 0.5, color: AppColors.border),
        ),
      ],
    );
  }
}
