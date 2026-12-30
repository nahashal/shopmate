import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:shopmate/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:shopmate/features/favorites/presentation/bloc/favorites_event.dart';
import 'package:shopmate/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:shopmate/features/products/domain/entities/product.dart';

import '../../../../helpers/test_data.dart';

class MockFavoritesRepository extends Mock implements FavoritesRepository {}

void main() {
  late MockFavoritesRepository repository;

  const userId = 'user-1';
  final saved = makeProduct(id: 7, title: 'Saved product');
  final other = makeProduct(id: 8, title: 'Other product');

  setUpAll(() {
    registerFallbackValue(makeProduct());
  });

  setUp(() {
    repository = MockFavoritesRepository();
    when(() => repository.addFavorite(any(), any())).thenAnswer((_) async {});
    when(
      () => repository.removeFavorite(any(), any()),
    ).thenAnswer((_) async {});
  });

  void favouritesInFirestore(List<Product> favourites) {
    when(
      () => repository.watchFavorites(userId),
    ).thenAnswer((_) => Stream.value(favourites));
  }

  Future<void> start(FavoritesBloc bloc) async {
    bloc.add(const FavoritesStarted(userId));
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }

  group('FavoritesState', () {
    test('isFavorite and count', () {
      final state = FavoritesState(favorites: [saved]);

      expect(state.isFavorite(7), isTrue);
      expect(state.isFavorite(8), isFalse);
      expect(state.count, 1);
    });
  });

  group('FavoritesBloc', () {
    blocTest<FavoritesBloc, FavoritesState>(
      'FavoritesStarted → loading, then the saved favourites',
      setUp: () => favouritesInFirestore([saved]),
      build: () => FavoritesBloc(repository),
      act: (bloc) => bloc.add(const FavoritesStarted(userId)),
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const FavoritesState(isLoading: true),
        FavoritesState(favorites: [saved]),
      ],
    );

    blocTest<FavoritesBloc, FavoritesState>(
      'a Firestore error stops the spinner and shows a message',
      setUp: () {
        when(
          () => repository.watchFavorites(userId),
        ).thenAnswer((_) => Stream.error(Exception('offline')));
      },
      build: () => FavoritesBloc(repository),
      act: (bloc) => bloc.add(const FavoritesStarted(userId)),
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const FavoritesState(isLoading: true),
        const FavoritesState(errorMessage: 'Could not load your favourites.'),
      ],
    );

    blocTest<FavoritesBloc, FavoritesState>(
      'tapping the heart on a new product adds it',
      setUp: () => favouritesInFirestore([saved]),
      build: () => FavoritesBloc(repository),
      act: (bloc) async {
        await start(bloc);
        bloc.add(FavoriteToggled(other));
      },
      wait: const Duration(milliseconds: 50),
      verify: (_) {
        verify(() => repository.addFavorite(userId, other)).called(1);
        verifyNever(() => repository.removeFavorite(any(), any()));
      },
    );

    blocTest<FavoritesBloc, FavoritesState>(
      'tapping the heart on a saved product removes it',
      setUp: () => favouritesInFirestore([saved]),
      build: () => FavoritesBloc(repository),
      act: (bloc) async {
        await start(bloc);
        bloc.add(FavoriteToggled(saved));
      },
      wait: const Duration(milliseconds: 50),
      verify: (_) {
        verify(() => repository.removeFavorite(userId, 7)).called(1);
        verifyNever(() => repository.addFavorite(any(), any()));
      },
    );

    blocTest<FavoritesBloc, FavoritesState>(
      'before login, the heart does nothing',
      build: () => FavoritesBloc(repository),
      act: (bloc) => bloc.add(FavoriteToggled(saved)),
      expect: () => <FavoritesState>[],
      verify: (_) => verifyZeroInteractions(repository),
    );

    blocTest<FavoritesBloc, FavoritesState>(
      'a failed write shows a friendly error and keeps the list',
      setUp: () {
        favouritesInFirestore([saved]);
        when(
          () => repository.addFavorite(any(), any()),
        ).thenThrow(Exception('offline'));
      },
      build: () => FavoritesBloc(repository),
      act: (bloc) async {
        await start(bloc);
        bloc.add(FavoriteToggled(other));
      },
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const FavoritesState(isLoading: true),
        FavoritesState(favorites: [saved]),
        FavoritesState(
          favorites: [saved],
          errorMessage: 'Could not update favourites. Check your connection.',
        ),
      ],
    );

    blocTest<FavoritesBloc, FavoritesState>(
      'FavoritesStopped (logout) clears the list',
      setUp: () => favouritesInFirestore([saved]),
      build: () => FavoritesBloc(repository),
      act: (bloc) async {
        await start(bloc);
        bloc.add(const FavoritesStopped());
      },
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const FavoritesState(isLoading: true),
        FavoritesState(favorites: [saved]),
        const FavoritesState(),
      ],
    );
  });
}
