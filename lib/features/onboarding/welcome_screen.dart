import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_text.dart';
import '../../shared/widgets/widgets.dart';

/// True once the user tapped "I understand". Phase 6 stores this on disk.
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(),
                const NxBrandMark(size: 64),
                const SizedBox(height: 24),
                const Text('Before you start', style: AppText.title),
                const SizedBox(height: 12),
                const Text(
                  'Download only content you own or have permission to download. '
                  'You are responsible for how you use Nexbyte.',
                  style: AppText.body,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Nexbyte does not host any content and does not collect your data. '
                  'Links are processed on your phone.',
                  style: AppText.meta,
                ),
                const Spacer(),
                NxButton(label: 'I understand', onPressed: _accept),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
