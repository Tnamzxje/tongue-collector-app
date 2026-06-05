import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tongue_collect_mobile/main.dart';
import 'package:tongue_collect_mobile/models/auth_session.dart';
import 'package:tongue_collect_mobile/services/auth_session_store.dart';
import 'package:tongue_collect_mobile/state/app_state.dart';

void main() {
  testWidgets('starts at login screen when no token is available',
      (tester) async {
    final appState = AppState(authStore: const _EmptyAuthSessionStore());

    await tester.pumpWidget(TongueCollectApp(state: appState));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(appState.isLoggedIn, isFalse);
    expect(find.byIcon(Icons.login), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });
}

class _EmptyAuthSessionStore extends AuthSessionStore {
  const _EmptyAuthSessionStore();

  @override
  Future<AuthSession?> loadSession() async => null;

  @override
  Future<void> saveSession(AuthSession session) async {}

  @override
  Future<void> clearSession() async {}
}
