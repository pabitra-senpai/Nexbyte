import 'package:material_ui/material_ui.dart';

/// Length of an animation, or zero when the phone asks for no animations
/// (Android "Remove animations" / "Reduce motion"). Every new animation in the app uses this.
Duration nxMotion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: milliseconds);
