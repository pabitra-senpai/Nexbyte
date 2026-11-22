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

  Future<void> _checkUpdate(WidgetRef ref) async {
    await ref.read(updateProvider.notifier).check();
    final u = ref.read(updateProvider);
    if (u.status == UpdateStatus.upToDate && !AppConfig.repoConfigured) {
      showToast('Set repoOwner in app_config.dart to enable updates');
    } else if (u.status == UpdateStatus.error) {
      showToast(u.message ?? 'Could not check for updates');
    }
  }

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
                decoration: BoxDecoration(color: const Color(0x1FC6FF3D), borderRadius: BorderRadius.circular(14)),
                child: const Center(child: NxBrandMark(size: 28)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(AppConfig.appName, style: AppText.bodyStrong),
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
              const _Row(
                icon: Icons.folder_rounded,
                title: 'Download folder',
                subtitle: 'Downloads/Nexbyte',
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
                icon: Icons.memory_rounded,
                title: 'Download engine',
                subtitle: 'Update if downloads stop working',
                value: 'yt-dlp $engineVersion',
                onTap: () => _updateEngine(ref),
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
                color: good ? const Color(0x1FC6FF3D) : AppColors.bg,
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
        border: divider ? const Border(bottom: BorderSide(color: AppColors.border)) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Color(danger ? 0x1FFF6B6B : 0x1FC6FF3D),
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
            const Icon(Icons.chevron_right_rounded, color: AppColors.radioOff, size: 20),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(button: true, child: InkWell(onTap: onTap, child: row));
  }
}
