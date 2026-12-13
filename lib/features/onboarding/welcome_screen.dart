import 'package:material_ui/material_ui.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../shared/widgets/widgets.dart';

/// True once the user tapped "I understand". main.dart loads it at start and saves every change
/// (preferences key `first_run_accepted`).
final firstRunAccepted = ValueNotifier<bool>(false);

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  // The notice fades out on its own first. Only after that does the app switch to Home,
  // so the two screens are never on screen at the same time (that was the glitch).
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  late final CurvedAnimation _curve = CurvedAnimation(parent: _exit, curve: Curves.easeInCubic);
  bool _leaving = false;

  @override
  void dispose() {
    _curve.dispose();
    _exit.dispose();
    super.dispose();
  }

  Future<void> _accept() async {
    if (_leaving) return; // ignore a second tap while it is fading out
    _leaving = true;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!reduce) {
      try {
        await _exit.forward().orCancel;
      } catch (_) {
        // Disposed while animating: nothing left to do.
        return;
      }
    }
    firstRunAccepted.value = true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _curve,
          builder: (context, child) => Opacity(
            opacity: 1 - _curve.value,
            child: Transform.translate(offset: Offset(0, -14 * _curve.value), child: child),
          ),
          child: NxContentFrame(
            child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        const NxBrandMark(size: 56),
                        const SizedBox(height: 20),
                        Text('Before you start', style: AppText.title),
                        const SizedBox(height: 12),
                        Text(
                          'Download only content you own or have permission to download. '
                          'You are responsible for how you use Nexbyte.',
                          style: AppText.body,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Nexbyte does not host any content and does not collect your data. '
                          'Links are processed on your phone.',
                          style: AppText.meta,
                        ),
                        const SizedBox(height: 28),
                        Text('GET STARTED IN 4 STEPS', style: AppText.sectionLabel),
                        const SizedBox(height: 14),
                        const _StepTimeline(),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                NxButton(label: 'I understand', onPressed: _accept),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Numbered steps joined by a thin line (timeline), shown under the notice.
class _StepTimeline extends StatelessWidget {
  const _StepTimeline();

  static const _steps = [
    ('Copy a link', 'Or share it to Nexbyte from YouTube, Instagram, Facebook, Pinterest and more.'),
    ('Pick a format', 'Video, audio or image, in the quality you want.'),
    ('Follow the download', 'Progress and pause live in the Downloads tab.'),
    ('Open it from Library', 'Every finished file is saved there.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < _steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 32,
                  child: Column(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == 0 ? AppColors.lime : AppColors.limeSoft,
                          border: Border.all(color: AppColors.limeBorder),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: AppText.bodyStrong.copyWith(
                            fontSize: AppText.base,
                            color: i == 0 ? AppColors.onLime : AppColors.lime,
                          ),
                        ),
                      ),
                      if (i != _steps.length - 1)
                        Expanded(child: Container(width: 2, color: AppColors.limeBorder)),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: i == _steps.length - 1 ? 0 : 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(_steps[i].$1, style: AppText.bodyStrong),
                        ),
                        const SizedBox(height: 2),
                        Text(_steps[i].$2, style: AppText.metaSmall),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(Icons.lightbulb_outline_rounded, size: 18, color: AppColors.lime),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'YouTube playlists and channels work too. Choose Video or Audio once and pick the videos you want.',
                style: AppText.metaSmall,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
