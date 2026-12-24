import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod_clean_base/core/errors/failures.dart';
import 'package:riverpod_clean_base/features/home/domain/entities/movie.dart';
import 'package:riverpod_clean_base/features/search/domain/repositories/search_repository.dart';
import 'package:riverpod_clean_base/features/search/presentation/providers/search_providers.dart';

class _FakeSearchRepository implements SearchRepository {
  final queries = <String>[];

  @override
  Future<Either<Failure, List<Movie>>> searchMovies(
    String query, {
    int page = 1,
  }) async {
    queries.add(query);
    return Right([Movie(id: 1, title: query)]);
  }
}

void main() {
  test('only the last query reaches the API', () async {
    final repository = _FakeSearchRepository();
    final container = ProviderContainer(
      overrides: [searchRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    container.listen(searchResultsProvider, (_, __) {});

    for (final query in ['b', 'ba', 'bat']) {
      container.read(searchQueryProvider.notifier).update(query);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final movies = await container.read(searchResultsProvider.future);
    await Future<void>.delayed(const Duration(milliseconds: 600));

    expect(repository.queries, ['bat']);
    expect(movies.single.title, 'bat');
  });
}
