import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.status = 0, this.body});

  final String message;
  final int status;
  final Object? body;

  @override
  String toString() => message;
}

class Api {
  Api._();

  static final instance = Api._();
  static const _storage = FlutterSecureStorage();

  // Emulators reach the laptop through these addresses. A phone needs the laptop's LAN address,
  // set from the login screen or with --dart-define=API_URL=http://192.168.x.x:8000.
  static final defaultServer =
      const String.fromEnvironment('API_URL').isNotEmpty
      ? const String.fromEnvironment('API_URL')
      : Platform.isAndroid
      ? 'http://10.0.2.2:8000'
      : 'http://127.0.0.1:8000';

  String server = defaultServer;
  User? user;
  String? _token;
  VoidCallback? onSignedOut;

  Future<void> load() async {
    try {
      final values = await _storage.readAll();
      server = values['server'] ?? defaultServer;
      _token = values['token'];
      user = values['user'] == null ? null : User(jsonDecode(values['user']!));
    } on Exception {
      _token = null;
      user = null;
    }
  }

  Future<void> setServer(String value) async {
    var address = value.trim().replaceAll(RegExp(r'/+$'), '');
    if (!address.contains('://')) address = 'http://$address';
    server = address;
    await _storage.write(key: 'server', value: address);
  }

  Future<void> logIn(String email, String password) async {
    final data = await post('login', {
      'email': email,
      'password': password,
      'device_name': 'MyHadir app (${Platform.operatingSystem})',
    });
    _token = data['token'];
    user = User(data['user']);
    await _storage.write(key: 'token', value: _token);
    await _storage.write(key: 'user', value: jsonEncode(data['user']));
  }

  Future<void> logOut() async {
    try {
      await post('logout');
    } on ApiException {
      // The token is dropped on this phone either way.
    }
    await _forget();
  }

  Future<dynamic> get(String path, [Map<String, String>? query]) =>
      _send('GET', path, query: query);

  Future<dynamic> post(String path, [Map<String, Object?>? body]) =>
      _send('POST', path, body: body);

  Future<void> _forget() async {
    _token = null;
    user = null;
    await _storage.delete(key: 'token');
    await _storage.delete(key: 'user');
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
  }) async {
    final request = http.Request(
      method,
      Uri.parse('$server/api/$path').replace(queryParameters: query),
    )..headers['Accept'] = 'application/json';
    if (_token != null) request.headers['Authorization'] = 'Bearer $_token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await request.send().timeout(const Duration(seconds: 10)),
      );
    } on Exception {
      throw ApiException(
        "Can't reach the school server at $server. Check the Wi-Fi and the server address.",
      );
    }

    final Object? data;
    try {
      data = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        '$server is not the MyHadir server. Check the server address.',
        status: response.statusCode,
      );
    }

    if (response.statusCode < 300) return data;

    if (response.statusCode == 401 && _token != null) {
      await _forget();
      onSignedOut?.call();
    }

    throw ApiException(
      _message(data, response.statusCode),
      status: response.statusCode,
      body: data,
    );
  }

  static String _message(Object? data, int status) {
    if (data case {'errors': Map errors} when errors.isNotEmpty) {
      if (errors.values.first case [String message, ...]) return message;
    }
    if (data case {'message': String message} when message.isNotEmpty) {
      return message;
    }
    return 'Something went wrong on the server (error $status). Try again.';
  }
}
