import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import '../../features/settings/update_provider.dart';
import 'nx_button.dart';
import 'nx_progress_bar.dart';

/// Card shown over a dimmed screen while a newer version exists.
/// Blocks the app until it is installed — or until the user taps "Later",
/// which remembers the choice for this release only. A running download carries on after that.
class UpdateGate extends StatelessWidget {
  const UpdateGate({
    super.key,
    required this.state,
    required this.current,
    required this.onUpdate,
    required this.onInstall,
    this.onDismiss,
  });

  final UpdateState state;
  final String current;
  final VoidCallback onUpdate;
  final VoidCallback onInstall;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final release = state.release;
    final notes = release?.whatsNew ?? const <String>[];
    final items = notes.isEmpty ? const ['Bug fixes and improvements'] : notes;
    final downloading = state.status == UpdateStatus.downloading;
    final isError = state.status == UpdateStatus.error;
    final percent = (state.progress * 100).round();

    final pill = switch (state.status) {
      UpdateStatus.downloading => 'DOWNLOADING',
      UpdateStatus.ready => 'READY TO INSTALL',
      UpdateStatus.error => 'UPDATE PROBLEM',
      _ => 'NEW VERSION',
    };
    final buttonLabel = switch (state.status) {
      UpdateStatus.ready => 'Install',
      UpdateStatus.error => 'Try again',
      _ => 'Update now',
    };
    // Always offered, also while downloading: a slow connection must not lock the app.
    final canDismiss = onDismiss != null;
    final later = TextButton(
      onPressed: onDismiss,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.muted,
        minimumSize: const Size(44, 44),
      ),
      child: Text(downloading ? 'Continue in background' : 'Later', style: AppText.meta),
    );

    return Stack(
      children: [
        // Fades in together with the card (it used to pop in instantly).
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: nxMotion(context, 320),
          curve: Curves.easeOutCubic,
          builder: (context, v, child) => Opacity(opacity: v, child: child),
          child: ModalBarrier(dismissible: false, color: AppColors.scrim),
        ),
        SafeArea(
          child: Center(
            // The whole card scrolls when the screen is too short for it (small phones, landscape).
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: nxMotion(context, 320),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, child) => Opacity(
                    opacity: v,
                    child: Transform.scale(scale: 0.94 + 0.06 * v, child: child),
                  ),
                  child: Material(
                    color: AppColors.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.sheet),
                      side: BorderSide(color: AppColors.border),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Header(pill: pill, version: release?.version ?? '', current: current),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text("WHAT'S NEW", style: AppText.sectionLabel),
                              const SizedBox(height: 12),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxHeight: 220),
                                child: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [for (final t in items) _Item(t)],
                                  ),
                                ),
                              ),
                              if ((isError || state.status == UpdateStatus.ready) && state.message != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  state.message!,
                                  style: AppText.metaSmall.copyWith(color: isError ? AppColors.error : AppColors.muted),
                                ),
                              ],
                              const SizedBox(height: 16),
                              if (downloading) ...[
                                Row(
                                  children: [
                                    Text('Downloading…', style: AppText.metaSmall),
                                    const Spacer(),
                                    Text(
                                      '$percent%',
                                      style: AppText.metaSmall.copyWith(color: AppColors.lime, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                NxProgressBar(value: state.progress),
                                if (canDismiss) ...[
                                  const SizedBox(height: 10),
                                  later,
                                ],
                              ] else ...[
                                NxButton(
                                  label: buttonLabel,
                                  onPressed: state.status == UpdateStatus.ready ? onInstall : onUpdate,
                                ),
                                if (canDismiss) ...[
                                  const SizedBox(height: 6),
                                  later,
                                ],
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.pill, required this.version, required this.current});

  final String pill;
  final String version;
  final String current;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.lime,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Takes the room the icon leaves, so a long label wraps instead of overflowing.
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
                    child: Text(
                      pill,
                      style: AppText.metaSmall.copyWith(color: AppColors.lime, fontWeight: FontWeight.w600, letterSpacing: 0.8),
                    ),
                  ),
                ),
              ),
              Icon(Icons.rocket_launch_rounded, color: AppColors.onLime, size: 26),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'v$version',
            style: AppText.title.copyWith(color: AppColors.onLime, fontSize: AppText.hero, fontWeight: FontWeight.w600, height: 1.1),
          ),
          const SizedBox(height: 2),
          Opacity(
            opacity: 0.7,
            child: Text('Current: v$current', style: AppText.meta.copyWith(color: AppColors.onLime)),
          ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.check_rounded, color: AppColors.lime, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.body)),
        ],
      ),
    );
  }
}
