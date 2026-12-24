import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod_clean_base/core/errors/failures.dart';
import 'package:riverpod_clean_base/features/home/domain/entities/movie.dart';
import 'package:riverpod_clean_base/features/home/domain/repositories/home_repository.dart';
import 'package:riverpod_clean_base/features/home/presentation/pages/home_page.dart';
import 'package:riverpod_clean_base/features/home/presentation/providers/home_providers.dart';
import 'package:riverpod_clean_base/shared/presentation/widgets/movie_card.dart';

class _FakeHomeRepository implements HomeRepository {
  final pages = <int>[];
  bool fail = false;

  @override
  Future<Either<Failure, List<Movie>>> getPopularMovies({int page = 1}) async {
    pages.add(page);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (fail) return const Left(Failure.network());
    return Right([
      for (var i = 0; i < 20; i++)
        Movie(id: page * 100 + i, title: 'Movie $page-$i'),
    ]);
  }

  @override
  Future<Either<Failure, List<Movie>>> getTrendingMovies({
    int page = 1,
  }) async => const Right([]);
}

void main() {
  late _FakeHomeRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _FakeHomeRepository();
    container = ProviderContainer(
      overrides: [homeRepositoryProvider.overrideWithValue(repository)],
    );
  });

  PopularMoviesNotifier notifier() =>
      container.read(popularMoviesNotifierProvider.notifier);
  AsyncValue<List<Movie>> state() =>
      container.read(popularMoviesNotifierProvider);

  group('PopularMoviesNotifier', () {
    setUp(() async {
      addTearDown(container.dispose);
      container.listen(popularMoviesNotifierProvider, (_, __) {});
      await container.read(popularMoviesNotifierProvider.future);
    });

    test('appends the next page', () async {
      await notifier().fetchNextPage();
      expect(state().requireValue, hasLength(40));
    });

    test('ignores a second call while a page is loading', () async {
      await Future.wait([
        notifier().fetchNextPage(),
        notifier().fetchNextPage(),
      ]);
      expect(repository.pages, [1, 2]);
    });

    test('keeps the movies after an error and retries the same page', () async {
      repository.fail = true;
      await notifier().fetchNextPage();
      expect(state().hasError, isTrue);
      expect(state().valueOrNull, hasLength(20));

      repository.fail = false;
      await notifier().fetchNextPage();
      expect(repository.pages, [1, 2, 2]);
      expect(state().requireValue, hasLength(40));
    });

    test('a refresh discards the page that was loading', () async {
      final pending = notifier().fetchNextPage();
      container.invalidate(popularMoviesNotifierProvider);
      await container.read(popularMoviesNotifierProvider.future);
      await pending;
      expect(state().requireValue, hasLength(20));

      await notifier().fetchNextPage();
      expect(repository.pages, [1, 2, 1, 2]);
    });
  });

  group('HomePage', () {
    Future<void> pumpHome(WidgetTester tester) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: HomePage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
    }

    Future<void> scrollToEnd(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -600),
        );
        await tester.pump();
      }
    }

    // Unmounts the page and disposes the container before the test ends.
    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('loads the next page near the end of the scroll', (
      tester,
    ) async {
      await pumpHome(tester);
      expect(repository.pages, [1]);

      await scrollToEnd(tester);
      expect(repository.pages, [1, 2]);
      // The loaded movies stay on screen while page 2 is loading.
      expect(find.byType(MovieCard), findsWidgets);

      await tester.pump(const Duration(milliseconds: 100));
      expect(state().requireValue, hasLength(40));
      await close(tester);
    });

    testWidgets('offers a retry when the next page fails', (tester) async {
      await pumpHome(tester);
      repository.fail = true;
      await scrollToEnd(tester);
      await tester.pump(const Duration(milliseconds: 100));
      await scrollToEnd(tester);
      expect(repository.pages, [1, 2]);

      repository.fail = false;
      await tester.tap(find.text('Could not load more. Retry'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(state().requireValue, hasLength(40));
      await close(tester);
    });
  });
}
