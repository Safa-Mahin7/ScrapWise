import 'dart:ui_web' as ui_web;

void useReadableCaptureFonts() {
  ui_web.TestEnvironment.setUp(const ui_web.TestEnvironment(
    ignorePlatformMessages: true,
    disableFontFallbacks: true,
    keepSemanticsDisabledOnUpdate: true,
    defaultToTestUrlStrategy: true,
  ));
}
