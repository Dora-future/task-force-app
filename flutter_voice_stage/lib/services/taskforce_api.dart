import 'dart:convert';
import 'package:http/http.dart' as http;
import 'local_auth_session.dart';

class TaskForceApi {
  TaskForceApi._();
  static final TaskForceApi instance = TaskForceApi._();
  static const String baseUrl = String.fromEnvironment('TASK_FORCE_API_URL', defaultValue: 'http://127.0.0.1:8000');

  Future<Map<String, dynamic>> authenticate(String username, String password, {required bool register}) async {
    late final http.Response response;
    try {
      response = await http.post(Uri.parse('$baseUrl/auth/${register ? 'register' : 'login'}'), headers: {'Content-Type': 'application/json'}, body: jsonEncode({'username': username, 'password': password}));
    } on http.ClientException {
      throw Exception('Could not reach the API. Check the server and TASK_FORCE_API_URL.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) throw Exception(data['detail'] ?? 'Could not sign in.');
    return data;
  }

  Future<void> syncTasks(List<Map<String, dynamic>> tasks) async {
    final token = LocalAuthSession.instance.token;
    if (token == null) return;
    final response = await http.put(Uri.parse('$baseUrl/tasks'), headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'}, body: jsonEncode(tasks));
    if (response.statusCode >= 400) throw Exception('Task sync failed.');
  }

  Future<List<Map<String, dynamic>>> loadTasks() async {
    final token = LocalAuthSession.instance.token;
    if (token == null) return [];
    final response = await http.get(Uri.parse('$baseUrl/tasks'), headers: {'Authorization': 'Bearer $token'});
    if (response.statusCode >= 400) throw Exception('Could not load account tasks.');
    return (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();
  }

  Future<void> saveMood(String mood, String note) async {
    final token = LocalAuthSession.instance.token;
    if (token == null) return;
    final response = await http.post(Uri.parse('$baseUrl/moods'), headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'}, body: jsonEncode({'mood': mood, 'note': note}));
    if (response.statusCode >= 400) throw Exception('Could not save mood.');
  }

  Future<Map<String, dynamic>> plan(String task) async {
    final token = LocalAuthSession.instance.token;
    final headers = {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'};
    final response = await http.post(Uri.parse('$baseUrl/planner/suggestions'), headers: headers, body: jsonEncode({'task': task}));
    if (response.statusCode >= 400) throw Exception('Could not get planner suggestions. Sign in and check the API connection.');
    return jsonDecode(response.body) as Map<String, dynamic>;
  }
}
