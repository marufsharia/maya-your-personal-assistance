import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/config/app_config.dart';

class AiApiClient {
  AiApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  String _baseUrl = AppConfig.aiApiBaseUrl;

  void setBaseUrl(String baseUrl) {
    final normalized = baseUrl.trim();
    if (normalized.isNotEmpty) {
      _baseUrl = normalized;
    }
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Uri _wsUri() {
    final base = Uri.parse(_baseUrl);
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '/ws/ai',
    );
  }

  Future<Map<String, dynamic>> getRuntimeSettings() async {
    final response = await _client.get(_uri('/runtime-settings'));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
          'AI service error ${response.statusCode}: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> setRuntimeSettings({
    required String provider,
    required String model,
    String? geminiApiKey,
  }) async {
    final payload = <String, dynamic>{
      'provider': provider,
      'model': model,
    };
    if (geminiApiKey != null) {
      payload['gemini_api_key'] = geminiApiKey;
    }

    final response = await _client.post(
      _uri('/runtime-settings'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
          'AI service error ${response.statusCode}: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<bool> checkHealth() async {
    final response = await _client.get(_uri('/health'));
    return response.statusCode == 200;
  }

  Future<String> rewrite({required String text, required String tone}) async {
    final response = await _client.post(
      _uri('/rewrite'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'text': text, 'tone': tone}),
    );
    return _extractResult(response);
  }

  Future<String> summarize({required String text}) async {
    final response = await _client.post(
      _uri('/summarize'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'text': text}),
    );
    return _extractResult(response);
  }

  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final response = await _client.post(
      _uri('/translate'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'text': text,
        'source_language': sourceLanguage,
        'target_language': targetLanguage,
      }),
    );
    return _extractResult(response);
  }

  Stream<String> streamRewrite({
    required String text,
    required String tone,
  }) {
    return _streamOperation({
      'operation': 'rewrite',
      'text': text,
      'tone': tone,
    });
  }

  Stream<String> streamSummarize({required String text}) {
    return _streamOperation({
      'operation': 'summarize',
      'text': text,
    });
  }

  Stream<String> streamTranslate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) {
    return _streamOperation({
      'operation': 'translate',
      'text': text,
      'source_language': sourceLanguage,
      'target_language': targetLanguage,
    });
  }

  Stream<String> _streamOperation(Map<String, dynamic> payload) {
    final channel = WebSocketChannel.connect(_wsUri());
    channel.sink.add(jsonEncode(payload));

    return channel.stream.map((message) {
      final decoded = jsonDecode(message as String) as Map<String, dynamic>;
      final event = decoded['event'] as String?;
      if (event == 'chunk') {
        return decoded['data'] as String? ?? '';
      }
      if (event == 'done') {
        channel.sink.close();
      }
      return '';
    }).where((chunk) => chunk.isNotEmpty);
  }

  String _extractResult(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
          'AI service error ${response.statusCode}: ${response.body}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final result = body['result'] as String?;
    if (result == null) {
      throw Exception('Invalid AI response payload.');
    }
    return result;
  }
}
