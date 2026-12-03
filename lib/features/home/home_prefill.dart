import 'package:flutter/foundation.dart';

/// Text that Home should put in its link field. Share intake sets it when something shared into
/// the app is not a usable link, so the person can fix or check it. Home takes the value and sets
/// it back to null; if Home is not built yet, the value waits here until it is.
final ValueNotifier<String?> homePrefill = ValueNotifier<String?>(null);
