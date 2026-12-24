import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_clean_base/features/home/presentation/providers/home_providers.dart';
import 'package:riverpod_clean_base/shared/presentation/widgets/movie_card.dart';
import 'package:shimmer/shimmer.dart';

/// Sliver with the popular movies grid. It must be placed in a
/// [CustomScrollView]; the page that owns the scroll asks for more pages.
class PopularMoviesSection extends ConsumerWidget {
  const PopularMoviesSection({super.key});

  static const _gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 3,
    childAspectRatio: 0.55,
    crossAxisSpacing: 12,
    mainAxisSpacing: 12,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final popularAsync = ref.watch(popularMoviesNotifierProvider);

    return popularAsync.when(
      // Keep the loaded movies on screen while the next page loads or fails.
      skipLoadingOnReload: true,
      skipError: true,
      loading: () => SliverToBoxAdapter(child: _buildShimmerGrid(context)),
      error: (_, __) => const SliverToBoxAdapter(
        child: Center(child: Text('Failed to load popular movies')),
      ),
      data: (movies) => SliverMainAxisGroup(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid.builder(
              gridDelegate: _gridDelegate,
              itemCount: movies.length,
              itemBuilder: (context, index) {
                final movie = movies[index];
                return MovieCard(
                  id: movie.id,
                  posterPath: movie.posterPath,
                  title: movie.title,
                  voteAverage: movie.voteAverage,
                  width: double.infinity,
                  height: 160,
                );
              },
            ),
          ),
          if (popularAsync.isLoading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (popularAsync.hasError)
            SliverToBoxAdapter(
              child: Center(
                child: TextButton.icon(
                  onPressed: () => ref
                      .read(popularMoviesNotifierProvider.notifier)
                      .fetchNextPage(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Could not load more. Retry'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildShimmerGrid(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      highlightColor: Theme.of(context).colorScheme.surface,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        gridDelegate: _gridDelegate,
        itemCount: 6,
        itemBuilder: (_, __) => Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
