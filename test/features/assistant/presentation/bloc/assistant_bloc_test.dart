import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/core/crash/crash_reporter.dart';
import 'package:shopmate/features/assistant/domain/entities/chat_message.dart';
import 'package:shopmate/features/assistant/domain/failures/assistant_failure.dart';
import 'package:shopmate/features/assistant/domain/repositories/assistant_repository.dart';
import 'package:shopmate/features/assistant/presentation/bloc/assistant_bloc.dart';
import 'package:shopmate/features/assistant/presentation/bloc/assistant_event.dart';
import 'package:shopmate/features/assistant/presentation/bloc/assistant_state.dart';

class MockAssistantRepository extends Mock implements AssistantRepository {}

ChatMessage userSays(String text) =>
    ChatMessage(role: ChatRole.user, text: text);

ChatMessage assistantSays(String text) =>
    ChatMessage(role: ChatRole.assistant, text: text);

/// A reply that streams one word, then the connection breaks.
Stream<ChatMessage> brokenReply() async* {
  yield assistantSays('Hal');
  throw Exception('connection lost');
}

void main() {
  late MockAssistantRepository repository;

  const busyMessage =
      'The assistant is busy right now. Please try again in a moment.';

  setUpAll(() {
    // The bloc logs breadcrumbs and errors; tests have no Firebase.
    CrashReporter.disableForTests();
  });

  setUp(() {
    repository = MockAssistantRepository();
    when(() => repository.warmUp()).thenAnswer((_) async {});
  });

  group('AssistantBloc', () {
    test('starts with an empty chat', () {
      expect(AssistantBloc(repository).state, const AssistantState());
    });

    blocTest<AssistantBloc, AssistantState>(
      'AssistantStarted warms up the catalogue in the background',
      build: () => AssistantBloc(repository),
      act: (bloc) => bloc.add(const AssistantStarted()),
      expect: () => <AssistantState>[],
      verify: (_) => verify(() => repository.warmUp()).called(1),
    );

    blocTest<AssistantBloc, AssistantState>(
      'a reply streams in word by word, replacing itself each time',
      setUp: () {
        when(() => repository.sendMessage('hello')).thenAnswer(
          (_) => Stream.fromIterable([
            assistantSays('Hi'),
            assistantSays('Hi there'),
          ]),
        );
      },
      build: () => AssistantBloc(repository),
      act: (bloc) => bloc.add(const AssistantMessageSent('hello')),
      expect: () => [
        AssistantState(messages: [userSays('hello')], isSending: true),
        AssistantState(
          messages: [userSays('hello'), assistantSays('Hi')],
          isSending: true,
        ),
        AssistantState(
          messages: [userSays('hello'), assistantSays('Hi there')],
          isSending: true,
        ),
        AssistantState(
          messages: [userSays('hello'), assistantSays('Hi there')],
        ),
      ],
    );

    blocTest<AssistantBloc, AssistantState>(
      'the message is trimmed before sending',
      setUp: () {
        when(
          () => repository.sendMessage('hello'),
        ).thenAnswer((_) => const Stream.empty());
      },
      build: () => AssistantBloc(repository),
      act: (bloc) => bloc.add(const AssistantMessageSent('   hello  ')),
      verify: (_) => verify(() => repository.sendMessage('hello')).called(1),
    );

    blocTest<AssistantBloc, AssistantState>(
      'an empty or spaces-only message is ignored',
      build: () => AssistantBloc(repository),
      act: (bloc) {
        bloc.add(const AssistantMessageSent(''));
        bloc.add(const AssistantMessageSent('    '));
      },
      expect: () => <AssistantState>[],
      verify: (_) => verifyNever(() => repository.sendMessage(any())),
    );

    blocTest<AssistantBloc, AssistantState>(
      'a new message is ignored while a reply is still coming',
      build: () => AssistantBloc(repository),
      seed: () => AssistantState(messages: [userSays('first')], isSending: true),
      act: (bloc) => bloc.add(const AssistantMessageSent('second')),
      expect: () => <AssistantState>[],
      verify: (_) => verifyNever(() => repository.sendMessage(any())),
    );

    blocTest<AssistantBloc, AssistantState>(
      'Gemini busy → the friendly "busy" message',
      setUp: () {
        when(
          () => repository.sendMessage(any()),
        ).thenAnswer((_) => Stream.error(const AssistantBusyFailure()));
      },
      build: () => AssistantBloc(repository),
      act: (bloc) => bloc.add(const AssistantMessageSent('hello')),
      expect: () => [
        AssistantState(messages: [userSays('hello')], isSending: true),
        AssistantState(messages: [userSays('hello')], errorMessage: busyMessage),
      ],
    );

    blocTest<AssistantBloc, AssistantState>(
      'any other error → an error message, and sending stops',
      setUp: () {
        when(
          () => repository.sendMessage(any()),
        ).thenAnswer((_) => Stream.error(Exception('App Check failed')));
      },
      build: () => AssistantBloc(repository),
      act: (bloc) => bloc.add(const AssistantMessageSent('hello')),
      expect: () => [
        AssistantState(messages: [userSays('hello')], isSending: true),
        isA<AssistantState>()
            .having((s) => s.messages, 'messages', [userSays('hello')])
            .having((s) => s.isSending, 'isSending', isFalse)
            .having((s) => s.errorMessage, 'errorMessage', isNotNull)
            .having((s) => s.errorMessage, 'errorMessage', isNot(busyMessage)),
      ],
    );

    blocTest<AssistantBloc, AssistantState>(
      'a reply that breaks halfway is removed (no half sentence left)',
      setUp: () {
        when(
          () => repository.sendMessage(any()),
        ).thenAnswer((_) => brokenReply());
      },
      build: () => AssistantBloc(repository),
      act: (bloc) => bloc.add(const AssistantMessageSent('hello')),
      expect: () => [
        AssistantState(messages: [userSays('hello')], isSending: true),
        AssistantState(
          messages: [userSays('hello'), assistantSays('Hal')],
          isSending: true,
        ),
        isA<AssistantState>()
            .having((s) => s.messages, 'messages', [userSays('hello')])
            .having((s) => s.isSending, 'isSending', isFalse)
            .having((s) => s.errorMessage, 'errorMessage', isNotNull),
      ],
    );

    blocTest<AssistantBloc, AssistantState>(
      '"New chat" clears everything and resets the repository',
      build: () => AssistantBloc(repository),
      seed: () => AssistantState(
        messages: [userSays('hello'), assistantSays('Hi there')],
      ),
      act: (bloc) => bloc.add(const AssistantReset()),
      expect: () => [const AssistantState()],
      verify: (_) => verify(() => repository.reset()).called(1),
    );

    final lateReply = StreamController<ChatMessage>();

    blocTest<AssistantBloc, AssistantState>(
      'a reply that arrives after "New chat" is ignored',
      setUp: () {
        when(
          () => repository.sendMessage(any()),
        ).thenAnswer((_) => lateReply.stream);
      },
      build: () => AssistantBloc(repository),
      act: (bloc) async {
        bloc.add(const AssistantMessageSent('hello'));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const AssistantReset());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        lateReply.add(assistantSays('Old answer'));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      },
      expect: () => [
        AssistantState(messages: [userSays('hello')], isSending: true),
        const AssistantState(),
      ],
    );
  });
}
