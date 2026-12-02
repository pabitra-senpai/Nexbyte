import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';

/// A number that counts to its new value instead of jumping ("4.2" -> "5.1", "41" -> "42").
/// Text that is not a plain number (a dash, "—") is shown as it is. The first value is shown
/// at once; only later changes animate. [suffix] is part of the same text ("42%").
class NxAnimatedNumber extends StatelessWidget {
  const NxAnimatedNumber({super.key, required this.text, this.suffix = '', this.style});

  final String text;
  final String suffix;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final value = double.tryParse(text);
    if (value == null) return Text('$text$suffix', style: style);
    final dot = text.indexOf('.');
    final decimals = dot < 0 ? 0 : text.length - dot - 1;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: nxMotion(context, 350),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.toStringAsFixed(decimals)}$suffix', style: style),
    );
  }
}
