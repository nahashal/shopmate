import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/features/addresses/domain/entities/saved_address.dart';
import 'package:shopmate/features/addresses/domain/repositories/address_repository.dart';
import 'package:shopmate/features/addresses/presentation/bloc/address_bloc.dart';
import 'package:shopmate/features/addresses/presentation/bloc/address_event.dart';
import 'package:shopmate/features/addresses/presentation/bloc/address_state.dart';

import '../../../../helpers/test_data.dart';

class MockAddressRepository extends Mock implements AddressRepository {}

void main() {
  late MockAddressRepository repository;

  const userId = 'user-1';

  setUpAll(() {
    registerFallbackValue(makeSavedAddress());
  });

  setUp(() {
    repository = MockAddressRepository();
    when(() => repository.saveAddress(any(), any())).thenAnswer((_) async {});
    when(() => repository.deleteAddress(any(), any())).thenAnswer((_) async {});
    when(() => repository.setDefault(any(), any())).thenAnswer((_) async {});
  });

  void addressesInFirestore(List<SavedAddress> addresses) {
    when(
      () => repository.watchAddresses(userId),
    ).thenAnswer((_) => Stream.value(addresses));
  }

  Future<void> start(AddressBloc bloc) async {
    bloc.add(const AddressesStarted(userId));
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }

  group('AddressState.defaultAddress', () {
    test('is the one marked default', () {
      final home = makeSavedAddress(id: 'a1', label: 'Home');
      final work = makeSavedAddress(id: 'a2', label: 'Work', isDefault: true);

      expect(AddressState(addresses: [home, work]).defaultAddress, work);
    });

    test('falls back to the first address when none is marked', () {
      final home = makeSavedAddress(id: 'a1', label: 'Home');
      final work = makeSavedAddress(id: 'a2', label: 'Work');

      expect(AddressState(addresses: [home, work]).defaultAddress, home);
    });

    test('is null when there are no addresses', () {
      expect(const AddressState().defaultAddress, isNull);
    });
  });

  group('AddressBloc', () {
    final home = makeSavedAddress(id: 'a1', label: 'Home', isDefault: true);

    blocTest<AddressBloc, AddressState>(
      'AddressesStarted → loading, then the saved addresses',
      setUp: () => addressesInFirestore([home]),
      build: () => AddressBloc(repository),
      act: (bloc) => bloc.add(const AddressesStarted(userId)),
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const AddressState(isLoading: true),
        AddressState(addresses: [home]),
      ],
    );

    blocTest<AddressBloc, AddressState>(
      'a Firestore error stops the spinner and shows a message',
      setUp: () {
        when(
          () => repository.watchAddresses(userId),
        ).thenAnswer((_) => Stream.error(Exception('offline')));
      },
      build: () => AddressBloc(repository),
      act: (bloc) => bloc.add(const AddressesStarted(userId)),
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const AddressState(isLoading: true),
        const AddressState(errorMessage: 'Could not load your addresses.'),
      ],
    );

    blocTest<AddressBloc, AddressState>(
      'before login, nothing is written',
      build: () => AddressBloc(repository),
      act: (bloc) {
        bloc.add(AddressSaved(makeSavedAddress()));
        bloc.add(const AddressDeleted('a1'));
        bloc.add(const AddressDefaultSet('a1'));
      },
      expect: () => <AddressState>[],
      verify: (_) => verifyZeroInteractions(repository),
    );

    group('saving', () {
      blocTest<AddressBloc, AddressState>(
        'the very first address becomes the default',
        setUp: () => addressesInFirestore([]),
        build: () => AddressBloc(repository),
        act: (bloc) async {
          await start(bloc);
          bloc.add(AddressSaved(makeSavedAddress(label: 'Home')));
        },
        wait: const Duration(milliseconds: 50),
        verify: (_) {
          verify(
            () => repository.saveAddress(
              userId,
              makeSavedAddress(label: 'Home', isDefault: true),
            ),
          ).called(1);
        },
      );

      blocTest<AddressBloc, AddressState>(
        'a new address is NOT made default when another one already is',
        setUp: () => addressesInFirestore([home]),
        build: () => AddressBloc(repository),
        act: (bloc) async {
          await start(bloc);
          bloc.add(AddressSaved(makeSavedAddress(label: 'Work')));
        },
        wait: const Duration(milliseconds: 50),
        verify: (_) {
          verify(
            () => repository.saveAddress(userId, makeSavedAddress(label: 'Work')),
          ).called(1);
        },
      );

      blocTest<AddressBloc, AddressState>(
        'editing the default address keeps it default (there is always one)',
        setUp: () => addressesInFirestore([home]),
        build: () => AddressBloc(repository),
        act: (bloc) async {
          await start(bloc);
          // The edit form sends it back with isDefault false
          bloc.add(AddressSaved(makeSavedAddress(id: 'a1', label: 'Home')));
        },
        wait: const Duration(milliseconds: 50),
        verify: (_) {
          verify(() => repository.saveAddress(userId, home)).called(1);
        },
      );
    });

    blocTest<AddressBloc, AddressState>(
      'deleting → deleteAddress',
      setUp: () => addressesInFirestore([home]),
      build: () => AddressBloc(repository),
      act: (bloc) async {
        await start(bloc);
        bloc.add(const AddressDeleted('a1'));
      },
      wait: const Duration(milliseconds: 50),
      verify: (_) =>
          verify(() => repository.deleteAddress(userId, 'a1')).called(1),
    );

    blocTest<AddressBloc, AddressState>(
      'choosing a default → setDefault',
      setUp: () => addressesInFirestore([home]),
      build: () => AddressBloc(repository),
      act: (bloc) async {
        await start(bloc);
        bloc.add(const AddressDefaultSet('a2'));
      },
      wait: const Duration(milliseconds: 50),
      verify: (_) => verify(() => repository.setDefault(userId, 'a2')).called(1),
    );

    blocTest<AddressBloc, AddressState>(
      'a failed write shows a friendly error and keeps the list',
      setUp: () {
        addressesInFirestore([home]);
        when(
          () => repository.deleteAddress(any(), any()),
        ).thenThrow(Exception('offline'));
      },
      build: () => AddressBloc(repository),
      act: (bloc) async {
        await start(bloc);
        bloc.add(const AddressDeleted('a1'));
      },
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const AddressState(isLoading: true),
        AddressState(addresses: [home]),
        AddressState(
          addresses: [home],
          errorMessage: 'Could not update your addresses. Check your connection.',
        ),
      ],
    );

    blocTest<AddressBloc, AddressState>(
      'AddressesStopped (logout) clears the list',
      setUp: () => addressesInFirestore([home]),
      build: () => AddressBloc(repository),
      act: (bloc) async {
        await start(bloc);
        bloc.add(const AddressesStopped());
      },
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const AddressState(isLoading: true),
        AddressState(addresses: [home]),
        const AddressState(),
      ],
    );
  });
}
