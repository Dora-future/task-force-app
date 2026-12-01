import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'taskforce_api.dart';
import 'taskforce_data_store.dart';

/// Keeps the signed-in account for this install and exposes its API token.
class LocalAuthSession {
  LocalAuthSession._();
  static final LocalAuthSession instance = LocalAuthSession._();

  final ValueNotifier<String?> username = ValueNotifier<String?>(null);
  final SharedPreferencesAsync _storage = SharedPreferencesAsync();
  String? _token;
  String? get token => _token;

  Future<void> load() async {
    username.value = await _storage.getString('account_username');
    _token = await _storage.getString('account_token');
  }

  Future<void> signIn(String name, String value) async {
    username.value = name;
    _token = value;
    await _storage.setString('account_username', name);
    await _storage.setString('account_token', value);
    try {
      final tasks = await TaskForceApi.instance.loadTasks();
      await TaskForceDataStore.instance.saveTasks(tasks);
    } catch (_) { /* sign-in remains valid if task sync is temporarily unavailable */ }
  }

  Future<void> signOut() async {
    username.value = null;
    _token = null;
    await _storage.remove('account_username');
    await _storage.remove('account_token');
    await TaskForceDataStore.instance.saveTasks([]);
  }

  Future<void> login(String name, String password) async {
    final account = await TaskForceApi.instance.authenticate(name, password, register: false);
    await signIn(account['username'] as String, account['token'] as String);
  }

  Future<void> register(String name, String password) async {
    final account = await TaskForceApi.instance.authenticate(name, password, register: true);
    await signIn(account['username'] as String, account['token'] as String);
  }
}
