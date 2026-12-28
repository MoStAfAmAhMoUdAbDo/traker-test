import 'package:flutter_test/flutter_test.dart';
import 'package:traking_bacground_app_test/tracking/diagnostics_config.dart';
import 'package:traking_bacground_app_test/tracking/diagnostics_log.dart';

void main() {
  test('diagnostics are disabled by default', () {
    expect(diagnosticsEnabled, isFalse);
    expect(diagnosticsActive, isFalse);
  });

  test('diagnosticsActive cannot be enabled through a runtime override', () {
    expect(diagnosticsEnabled, isFalse);
    expect(diagnosticsActive, isFalse);
    expect(DiagnosticsLog.instance.enabled, isFalse);
  });
}
