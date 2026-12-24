import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_clean_base/features/home/presentation/providers/home_providers.dart';
import 'package:riverpod_clean_base/features/home/presentation/widgets/popular_movies_section.dart';
import 'package:riverpod_clean_base/features/home/presentation/widgets/trending_carousel.dart';
import 'package:riverpod_clean_base/shared/presentation/widgets/section_header.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  static const _loadMoreThreshold = 200.0;

  bool _onScroll(ScrollNotification notification, WidgetRef ref) {
    // depth 0 is the page itself; the carousel scrolls at a deeper level.
    if (notification.depth != 0) return false;
    if (notification.metrics.extentAfter > _loadMoreThreshold) return false;

    // After an error the user retries with the button, not by scrolling.
    if (ref.read(popularMoviesNotifierProvider).hasError) return false;
    ref.read(popularMoviesNotifierProvider.notifier).fetchNextPage();
    return false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('MovieDB')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(trendingMoviesProvider);
          ref.invalidate(popularMoviesNotifierProvider);
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) => _onScroll(notification, ref),
          child: const CustomScrollView(
            physics: AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: SectionHeader(title: 'Trending This Week'),
              ),
              SliverToBoxAdapter(child: TrendingCarousel()),
              SliverToBoxAdapter(child: SizedBox(height: 24)),
              SliverToBoxAdapter(child: SectionHeader(title: 'Popular')),
              PopularMoviesSection(),
              SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        ),
      ),
    );
  }
}
