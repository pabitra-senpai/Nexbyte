import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../shared/widgets/widgets.dart';
import '../downloads/downloads_provider.dart';
import '../library/library_provider.dart';
import 'app_info_provider.dart';
import 'settings_provider.dart';
import 'update_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _updateLabel(UpdateState u) => switch (u.status) {
        UpdateStatus.checking => 'Checking…',
        UpdateStatus.upToDate => 'Up to date',
        UpdateStatus.available => 'v${u.release?.version ?? ''} available',
        UpdateStatus.error => u.message ?? 'Failed',
        _ => '',
      };

  Future<void> _updateEngine(WidgetRef ref) async {
    showToast('Updating download engine…');
    try {
      final r = await ref.read(engineProvider).updateEngine();
      ref.invalidate(engineVersionProvider);
      showToast(r['status'] == 'ALREADY_UP_TO_DATE' ? 'Download engine is up to date' : 'Download engine updated');
    } catch (e) {
      showToast(friendlyError(e));
    }
  }

  Future<void> _clearHistory(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Clear history?', style: AppText.itemTitle),
        content: const Text('This removes the lists. Downloaded files stay on your phone.', style: AppText.meta),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel', style: TextStyle(color: AppColors.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear', style: TextStyle(color: AppColors.lime)),
          ),
        ],
      ),
    );
    if (ok == true) {
      ref.read(libraryProvider.notifier).clear();
      ref.read(downloadsProvider.notifier).clearFinished();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final update = ref.watch(updateProvider);
    final version = ref.watch(appVersionProvider).valueOrNull ?? AppConfig.fallbackVersion;
    final engineVersion = ref.watch(engineVersionProvider).when(
          data: (v) => v,
          loading: () => '…',
          error: (_, __) => '—',
        );

    final showUpdateCard = update.release != null &&
        (update.status == UpdateStatus.available ||
            update.status == UpdateStatus.downloading ||
            update.status == UpdateStatus.ready ||
            update.status == UpdateStatus.error);

    return ScreenScaffold(
      title: 'Settings',
      children: [
        if (showUpdateCard) ...[
          _UpdateCard(
            state: update,
            current: version,
            onUpdate: () => ref.read(updateProvider.notifier).startUpdate(),
            onInstall: () => ref.read(updateProvider.notifier).install(),
          ),
          const SizedBox(height: 8),
        ],
        const _SectionLabel('DOWNLOADS'),
        NxCard(
          child: Column(
            children: [
              const _Row(icon: Icons.folder_rounded, title: 'Download folder', value: 'Downloads/Nexbyte'),
              _Row(
                icon: Icons.tune_rounded,
                title: 'Default quality',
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
                trailing: NxToggle(label: 'Wi-Fi only', value: s.wifiOnly, onChanged: n.setWifiOnly),
              ),
              _Row(
                icon: Icons.layers_rounded,
                title: 'Max downloads',
                value: '${s.maxDownloads}',
                divider: false,
                onTap: () async {
                  final v = await showChoiceSheet<int>(
                    context,
                    title: 'Max simultaneous downloads',
                    selected: s.maxDownloads,
                    options: const [('1', 1), ('2', 2), ('3', 3)],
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
                icon: Icons.autorenew_rounded,
                title: 'Check for updates',
                value: s.autoUpdateCheck ? 'Automatic' : 'Manual',
                onTap: () async {
                  final v = await showChoiceSheet<bool>(
                    context,
                    title: 'Check for updates',
                    selected: s.autoUpdateCheck,
                    options: const [('Automatic', true), ('Manual', false)],
                  );
                  if (v != null) n.setAutoUpdateCheck(v);
                },
              ),
              _Row(
                icon: Icons.system_update_rounded,
                title: 'Check for app update',
                value: _updateLabel(update),
                onTap: update.status == UpdateStatus.checking
                    ? null
                    : () async {
                        await ref.read(updateProvider.notifier).check();
                        final st = ref.read(updateProvider).status;
                        if (st == UpdateStatus.upToDate && !AppConfig.repoConfigured) {
                          showToast('Set repoOwner in app_config.dart to enable updates');
                        }
                      },
              ),
              _Row(
                icon: Icons.memory_rounded,
                title: 'Download engine',
                value: 'yt-dlp $engineVersion',
                onTap: () => _updateEngine(ref),
              ),
              _Row(
                icon: Icons.delete_outline_rounded,
                title: 'Clear history',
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
              _Row(
                icon: Icons.code_rounded,
                title: 'Source code',
                value: 'GitHub',
                onTap: () async {
                  try {
                    await ref.read(engineProvider).openUrl(AppConfig.repoUrl);
                  } catch (_) {
                    showToast('Could not open the link');
                  }
                },
              ),
              const _Row(icon: Icons.gavel_rounded, title: 'License', value: 'GPL-3.0'),
              _Row(icon: Icons.info_outline_rounded, title: 'Version', value: version, divider: false),
            ],
          ),
        ),
      ],
    );
  }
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

class _UpdateCard extends StatelessWidget {
  const _UpdateCard({required this.state, required this.current, required this.onUpdate, required this.onInstall});

  final UpdateState state;
  final String current;
  final VoidCallback onUpdate;
  final VoidCallback onInstall;

  @override
  Widget build(BuildContext context) {
    const dark = AppColors.onLime;
    final label = switch (state.status) {
      UpdateStatus.downloading => 'DOWNLOADING UPDATE',
      UpdateStatus.ready => 'READY TO INSTALL',
      UpdateStatus.error => 'UPDATE PROBLEM',
      _ => 'UPDATE AVAILABLE',
    };
    final sub = switch (state.status) {
      UpdateStatus.ready => state.message ?? 'Tap Install to continue.',
      UpdateStatus.error => state.message ?? 'Something went wrong.',
      UpdateStatus.downloading => '${(state.progress * 100).round()}%',
      _ => 'From GitHub Releases. You have v$current.',
    };
    final buttonLabel = switch (state.status) {
      UpdateStatus.ready => 'Install',
      UpdateStatus.error => 'Try again',
      UpdateStatus.downloading => null,
      _ => 'Update now',
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.lime, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.sectionLabel.copyWith(color: dark)),
          const SizedBox(height: 4),
          Text('Nexbyte v${state.release?.version ?? ''}', style: AppText.appName.copyWith(color: dark, fontSize: 18)),
          const SizedBox(height: 2),
          Text(sub, style: AppText.metaSmall.copyWith(color: dark)),
          if (state.status == UpdateStatus.downloading) ...[
            const SizedBox(height: 12),
            Container(
              height: 6,
              decoration: BoxDecoration(color: const Color(0x33090C10), borderRadius: BorderRadius.circular(3)),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: state.progress.clamp(0.0, 1.0),
                  child: Container(decoration: BoxDecoration(color: dark, borderRadius: BorderRadius.circular(3))),
                ),
              ),
            ),
          ],
          if (buttonLabel != null) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: state.status == UpdateStatus.ready ? onInstall : onUpdate,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                backgroundColor: AppColors.bg,
                foregroundColor: AppColors.lime,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: AppText.chip.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              child: Text(buttonLabel),
            ),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.value,
    this.trailing,
    this.onTap,
    this.divider = true,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final accent = danger ? AppColors.error : AppColors.lime;
    final row = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        border: divider ? const Border(bottom: BorderSide(color: AppColors.border)) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Color(danger ? 0x1FFF6B6B : 0x1FC6FF3D),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: danger ? AppText.body.copyWith(color: AppColors.error) : AppText.body),
          ),
          if (value != null && value!.isNotEmpty)
            Flexible(child: Text(value!, style: AppText.meta, textAlign: TextAlign.end, overflow: TextOverflow.ellipsis)),
          if (trailing != null) trailing!,
          if (onTap != null) ...[
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: AppColors.radioOff, size: 20),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(button: true, child: InkWell(onTap: onTap, child: row));
  }
}
