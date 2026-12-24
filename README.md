# Riverpod Clean Base

> **In English:** a Flutter starter template built with Clean Architecture and Riverpod. It ships with a small movie catalog (TMDB API) that shows each pattern in use: async providers, infinite pagination, debounced search, local persistence, typed errors with `Either`, and guarded navigation with GoRouter. The rest of this document is in Spanish.

Base arquitectónica para proyectos Flutter que implementa **Clean Architecture** con **Riverpod** como sistema de gestión de estado e inyección de dependencias. Incluye una app de demostración (catálogo de películas con TMDB API) que ejemplifica cada patrón.

## Objetivo

Servir como punto de partida para nuevos proyectos Flutter, proporcionando:

- Estructura de carpetas escalable por features
- Patrones de estado probados (async, paginación, debounce, persistencia local)
- Manejo de errores funcional con `Either` y `Failure` sealed classes
- Configuración de red (Dio + interceptores) lista para producción
- Sistema de temas con Material 3 y persistencia de preferencias
- Navegación declarativa con GoRouter y guards de autenticación

## Arquitectura

```
lib/
├── core/                  # Infraestructura compartida
│   ├── config/            # Variables de entorno (.env)
│   ├── constants/         # Constantes de API y rutas
│   ├── errors/            # Failure sealed class (server, network, cache, validation)
│   ├── network/           # Dio client + interceptores (auth, logging) + mapeo de errores
│   ├── providers/         # Providers raíz (SharedPreferences)
│   ├── router/            # GoRouter + guards + route names
│   └── theme/             # Temas light/dark, color schemes, tipografía
│
├── features/              # Módulos por feature
│   └── <feature>/
│       ├── data/          # Datasources, models, repository impl
│       ├── domain/        # Entities, repository contracts, usecases
│       └── presentation/  # Pages, providers, widgets
│
├── shared/                # Código compartido entre features
│   ├── domain/            # UseCase base class, NoParams
│   └── presentation/      # Widgets reutilizables (AppImage, ErrorView, etc.)
│
├── app.dart               # MaterialApp.router raíz
└── main.dart              # Entry point con ProviderScope
```

### Capas

| Capa | Responsabilidad | Ejemplo |
|------|----------------|---------|
| **Data** | Comunicación con APIs y almacenamiento local. Transforma JSON en modelos y modelos en entidades del dominio. | `HomeRemoteDatasource` → `HomeRepositoryImpl` |
| **Domain** | Lógica de negocio pura. Define contratos (repositories abstractos), entidades inmutables y casos de uso. | `GetTrendingMoviesUseCase` → `Either<Failure, List<Movie>>` |
| **Presentation** | UI y gestión de estado. Providers de Riverpod consumen usecases y exponen estado reactivo. | `trendingMoviesProvider` → `HomePage` |

### Flujo de datos

```
UI (Consumer) → Provider → UseCase → Repository (impl) → Datasource → API/Local
                                         ↓
                              Either<Failure, Entity>
```

## Patrones de Riverpod incluidos

### 1. Async simple (lectura única)

```dart
@riverpod
Future<List<Movie>> trendingMovies(TrendingMoviesRef ref) async {
  final useCase = ref.watch(getTrendingMoviesUseCaseProvider);
  final result = await useCase(const NoParams());
  return result.fold((failure) => throw failure, (movies) => movies);
}
```

### 2. AsyncNotifier con paginación

```dart
@riverpod
class PopularMoviesNotifier extends _$PopularMoviesNotifier {
  int _page = 1;
  bool _hasMore = true;

  @override
  Future<List<Movie>> build() async {
    final movies = await _fetchPage(1);
    _page = 1;
    return movies;
  }

  Future<List<Movie>> _fetchPage(int page) async {
    final useCase = ref.read(getPopularMoviesUseCaseProvider);
    final result = await useCase(page);
    return result.fold(
      (failure) => throw failure,
      (movies) {
        _hasMore = movies.isNotEmpty;
        return movies;
      },
    );
  }

  Future<void> fetchNextPage() async {
    if (!_hasMore || state.isLoading || !state.hasValue) return;

    // Un refresh (o salir de la pantalla) deja obsoleta esta petición.
    var cancelled = false;
    ref.onDispose(() => cancelled = true);

    final current = state.requireValue;
    state = const AsyncLoading();
    try {
      final newMovies = await _fetchPage(_page + 1);
      if (cancelled) return;
      _page++;
      state = AsyncData([...current, ...newMovies]);
    } on Failure catch (e, st) {
      if (cancelled) return;
      state = AsyncError(e, st);
    }
  }
}
```

Riverpod conserva el valor anterior durante la carga y el error, así que la UI mantiene la lista visible con `skipLoadingOnReload` y `skipError`.

### 3. Búsqueda con debounce

```dart
@riverpod
Future<List<Movie>> searchResults(SearchResultsRef ref) async {
  final query = ref.watch(searchQueryProvider);
  if (query.trim().isEmpty) return [];

  final useCase = ref.watch(searchMoviesUseCaseProvider);

  // Un query nuevo descarta esta ejecución antes de llamar a la API.
  var cancelled = false;
  ref.onDispose(() => cancelled = true);
  await Future<void>.delayed(const Duration(milliseconds: 500));
  if (cancelled) return [];

  final result = await useCase(query);
  return result.fold((failure) => throw failure, (movies) => movies);
}
```

### 4. Providers parametrizados

```dart
@riverpod
Future<List<Movie>> similarMovies(SimilarMoviesRef ref, int movieId) async {
  final useCase = ref.watch(getSimilarMoviesUseCaseProvider);
  final result = await useCase(movieId);
  return result.fold((failure) => throw failure, (movies) => movies);
}

// Uso: ref.watch(similarMoviesProvider(movieId))
```

### 5. Estado local con persistencia

```dart
@riverpod
class ThemeModeNotifier extends _$ThemeModeNotifier {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final index = prefs.getInt(_key) ?? 0;
    return ThemeMode.values[index];
  }

  void setThemeMode(ThemeMode mode) {
    final prefs = ref.read(sharedPreferencesProvider);
    prefs.setInt(_key, mode.index);
    state = mode;
  }
}
```

## Manejo de errores

Enfoque funcional con `dartz` (`Either<Failure, T>`):

```dart
@freezed
sealed class Failure with _$Failure {
  const factory Failure.server({required String message, int? statusCode}) = ServerFailure;
  const factory Failure.network({String? message}) = NetworkFailure;
  const factory Failure.cache({String? message}) = CacheFailure;
  const factory Failure.validation({required String message}) = ValidationFailure;
  const factory Failure.unknown({String? message}) = UnknownFailure;
}
```

Los repositorios capturan excepciones y retornan `Left(Failure)`; `mapDioException` traduce los errores HTTP en un solo lugar. Los providers hacen `fold` y lanzan el `Failure` como excepción para que la UI lo maneje con `.when(loading, error, data)`.

## Features de demostración

| Feature | Patrón demostrado |
|---------|-------------------|
| **Home** | Carrusel + grid con paginación infinita, shimmer loading |
| **Search** | Debounce de 500ms, estados vacío/loading/resultados |
| **Favorites** | Persistencia local con SharedPreferences, estado compartido |
| **Movie Detail** | Providers parametrizados; cast y similares se cargan de forma independiente tras el detalle |
| **Settings** | Selector de tema (light/dark/system), 6 color schemes persistentes |
| **Auth** | Sesión guest con expiración, guard de rutas |

## Stack técnico

| Categoría | Tecnología |
|-----------|-----------|
| Estado | `flutter_riverpod` + `riverpod_annotation` |
| Navegación | `go_router` |
| HTTP | `dio` con interceptores |
| Modelos | `freezed` + `json_serializable` |
| Errores | `dartz` (Either) + Failure sealed class |
| Persistencia | `shared_preferences` |
| Env | `flutter_dotenv` |
| Imágenes | `cached_network_image` + `shimmer` |
| Tipografía | `google_fonts` |

## Setup

Verificado con **Flutter 3.41.8**.

Requiere un token gratuito de TMDB: crea una cuenta y copia el **API Read Access Token** desde [Settings → API](https://www.themoviedb.org/settings/api).

```bash
# 1. Clonar el repositorio
git clone https://github.com/Aramillo/riverpod_clean_base.git
cd riverpod_clean_base

# 2. Crear el .env y poner tu token en TMDB_ACCESS_TOKEN
cp .env.example .env

# 3. Instalar dependencias
flutter pub get

# 4. Ejecutar
flutter run
```

El archivo `.env` es obligatorio: está declarado como asset, y sin él no compilan ni la app ni los tests. Git lo ignora, pero **se empaqueta dentro de la app**, así que cualquiera puede extraerlo del binario. No guardes ahí secretos de producción; esos van en un backend.

El código generado (freezed, json_serializable, riverpod) está versionado. Tras cambiar modelos o providers, regenéralo:

```bash
dart run build_runner build --delete-conflicting-outputs
```

Con Flutter 3.50 la app y los tests funcionan, pero el generador falla: Riverpod 2 depende de una versión de `analyzer` que no entiende el SDK nuevo. Para regenerar, usa Flutter 3.41.

## Tests

```bash
flutter analyze --no-fatal-infos
flutter test
```

Cubren la paginación, el debounce de la búsqueda, el mapeo de errores HTTP y los colores de texto del tema. GitHub Actions ejecuta ambos comandos en cada push a `master` y en cada pull request.

## Cómo usar como base para un nuevo proyecto

1. **Clonar y renombrar** el proyecto.
2. **Conservar `core/` y `shared/`** — contienen la infraestructura reutilizable.
3. **Reemplazar los features de demo** por los tuyos, con la misma estructura `data/domain/presentation`. `core/router/app_router.dart` importa las páginas y `authNotifierProvider`, y `app.dart` usa los providers de tema de `features/settings`: actualiza esos archivos al quitar cada feature.
4. **Ajustar `core/constants/`** con las URLs y endpoints de tu API.
5. **Modificar `core/theme/`** con tu paleta de colores y tipografía.
6. **Actualizar `core/router/`** con las rutas de tu app.

Cada feature nuevo debe seguir esta estructura:

```
features/mi_feature/
├── data/
│   ├── datasources/       # Llamadas a API o almacenamiento local
│   ├── models/            # Modelos JSON con toEntity()
│   └── repositories/      # Implementación del contrato del dominio
├── domain/
│   ├── entities/          # Entidades inmutables (freezed)
│   ├── repositories/      # Contrato abstracto
│   └── usecases/          # Casos de uso con Either<Failure, T>
└── presentation/
    ├── pages/             # Páginas (ConsumerWidget)
    ├── providers/         # Providers de Riverpod (@riverpod)
    └── widgets/           # Widgets específicos del feature
```

## Licencia

[MIT](LICENSE)
