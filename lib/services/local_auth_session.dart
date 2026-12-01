import 'package:flutter/foundation.dart';

/// In-memory session state for the local developer authentication flow.
class LocalAuthSession {
  LocalAuthSession._();

  static final LocalAuthSession instance = LocalAuthSession._();
  final ValueNotifier<String?> username = ValueNotifier(null);

  void signIn(String value) => username.value = value;
  void signOut() => username.value = null;
}
