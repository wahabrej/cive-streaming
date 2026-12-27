import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livestreaming/features/auth/data/auth_repository.dart';
import 'package:livestreaming/features/call_and_live/data/livekit_service.dart';
import 'package:livestreaming/features/home/data/room_repository.dart';
import 'package:livestreaming/core/network/api_client.dart';
import 'package:livestreaming/main.dart';

void main() {
  testWidgets('validates credentials before signing in', (
    WidgetTester tester,
  ) async {
    final repository = _FakeAuthRepository();
    await tester.pumpWidget(_testApp(repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(repository.authenticationCalls, 0);
  });

  testWidgets('registers and opens the signed-in screen', (
    WidgetTester tester,
  ) async {
    final repository = _FakeAuthRepository();
    await tester.pumpWidget(_testApp(repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('emailField')),
      'person@example.com',
    );
    await tester.enterText(find.byKey(const Key('passwordField')), 'password1');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(repository.authenticationCalls, 1);
    expect(repository.lastRegistration, isTrue);
    expect(find.text('person@example.com'), findsOneWidget);
  });

  testWidgets('start a call opens the room dialog with call types', (
    WidgetTester tester,
  ) async {
    final repository = _FakeAuthRepository()
      ..authenticatedUser = const AuthUser(
        id: 'user-id',
        email: 'person@example.com',
      );
    await tester.pumpWidget(_testApp(repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start a call'));
    await tester.pumpAndSettle();
    expect(find.text('Video call'), findsOneWidget);

    await tester.tap(find.text('Video call'));
    await tester.pumpAndSettle();
    expect(find.text('Live stream'), findsOneWidget);
    expect(find.text('Audio call'), findsOneWidget);
    expect(find.text('Group call'), findsOneWidget);
  });
}

Widget _testApp(AuthRepository repository) {
  final roomRepository = _FakeRoomRepository();
  return LiveConnectApp(
    repository: repository,
    roomRepository: roomRepository,
    liveKitService: LiveKitService(roomRepository),
    apiClient: ApiClient(storage: const FlutterSecureStorage()),
  );
}

class _FakeAuthRepository implements AuthRepository {
  int authenticationCalls = 0;
  bool? lastRegistration;
  AuthUser? authenticatedUser;

  @override
  Future<AuthUser?> restoreSession() async => authenticatedUser;

  @override
  Future<AuthUser> signIn(String email, String password) async {
    authenticationCalls++;
    lastRegistration = false;
    return authenticatedUser = AuthUser(id: 'user-id', email: email);
  }

  @override
  Future<AuthUser> register(String email, String password) async {
    authenticationCalls++;
    lastRegistration = true;
    return authenticatedUser = AuthUser(id: 'user-id', email: email);
  }

  @override
  Future<void> signOut() async {}
}

class _FakeRoomRepository implements RoomRepository {
  @override
  Future<List<RoomInfo>> activeRooms() async => const [];

  @override
  Future<RoomInfo> createRoom(RoomType type, String title) async {
    throw UnimplementedError();
  }

  @override
  Future<void> endRoom(String roomId) async {}

  @override
  Future<void> joinRoom(String roomId) async {}

  @override
  Future<void> leaveRoom(String roomId) async {}

  @override
  Future<LiveKitCredentials> liveKitToken(String roomId, String role) async {
    throw UnimplementedError();
  }
}
