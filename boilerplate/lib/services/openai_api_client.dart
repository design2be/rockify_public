import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

class OpenAiApiException implements Exception {
  const OpenAiApiException(this.message);

  final String message;

  @override
  String toString() => 'OpenAiApiException: $message';
}

class OpenAiApiClient {
  OpenAiApiClient({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  Future<String> createChatCompletion({
    required String prompt,
    String model = AppConfig.openAiModel,
  }) async {
    if (!AppConfig.hasOpenAiApiKey) {
      throw const OpenAiApiException(
        'Missing OpenAI API key. Add it to AppConfig.openAiApiKey.',
      );
    }

    final uri = Uri.parse('${AppConfig.openAiBaseUrl}/chat/completions');
    final response = await _httpClient.post(
      uri,
      headers: const {
        'Authorization': 'Bearer ${AppConfig.openAiApiKey}',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': model,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
      }),
    );

    final decoded = jsonDecode(response.body) as Map<String, Object?>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decoded['error'];
      if (error is Map<String, Object?> && error['message'] is String) {
        throw OpenAiApiException(error['message']! as String);
      }
      throw OpenAiApiException(
        'OpenAI request failed with ${response.statusCode}.',
      );
    }

    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const OpenAiApiException(
        'OpenAI response did not include choices.',
      );
    }

    final firstChoice = choices.first;
    if (firstChoice is! Map<String, Object?>) {
      throw const OpenAiApiException('OpenAI response choice was malformed.');
    }

    final message = firstChoice['message'];
    if (message is! Map<String, Object?> || message['content'] is! String) {
      throw const OpenAiApiException('OpenAI response message was malformed.');
    }

    return message['content']! as String;
  }

  void close() {
    _httpClient.close();
  }
}
