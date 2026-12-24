import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTypography {
  /// Without a base theme, google_fonts uses the light one and the text stays
  /// dark in dark mode, so the base is built from the active [colorScheme].
  static TextTheme textTheme(ColorScheme colorScheme) =>
      GoogleFonts.interTextTheme(ThemeData(colorScheme: colorScheme).textTheme);
}
