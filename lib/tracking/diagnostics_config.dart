import 'dart:io';

import 'package:flutter/foundation.dart';

/// Compile-time switch. Off unless the build passes
/// `--dart-define=TRACKING_DIAGNOSTICS=true`.
const bool diagnosticsEnabled = bool.fromEnvironment(
  'TRACKING_DIAGNOSTICS',
  defaultValue: false,
);

/// Production diagnostics require the compile-time flag and iOS.
bool get diagnosticsActive {
  if (!diagnosticsEnabled || kIsWeb) {
    return false;
  }

  return Platform.isIOS;
}
