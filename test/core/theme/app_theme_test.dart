import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:riverpod_clean_base/core/theme/app_color_scheme.dart';
import 'package:riverpod_clean_base/core/theme/app_theme.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('text uses the onSurface color in light and dark mode', (
    tester,
  ) async {
    for (final scheme in AppColorScheme.values) {
      for (final theme in [AppTheme.light(scheme), AppTheme.dark(scheme)]) {
        expect(theme.textTheme.bodyMedium?.color, theme.colorScheme.onSurface);
        expect(theme.textTheme.titleMedium?.color, theme.colorScheme.onSurface);
      }
    }
  });
}
