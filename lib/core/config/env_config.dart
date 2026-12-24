import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvConfig {
  static String get tmdbAccessToken => dotenv.env['TMDB_ACCESS_TOKEN'] ?? '';
}
