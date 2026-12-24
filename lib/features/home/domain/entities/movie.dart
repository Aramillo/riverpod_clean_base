import 'package:freezed_annotation/freezed_annotation.dart';

part 'movie.freezed.dart';

@freezed
class Movie with _$Movie {
  const factory Movie({
    required int id,
    required String title,
    String? overview,
    String? posterPath,
    String? backdropPath,
    @Default(0.0) double voteAverage,
    String? releaseDate,
  }) = _Movie;
}
