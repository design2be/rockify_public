class AppConfig {
  const AppConfig._();

  static const appName = 'Dashboard';

  static const openAiApiKey = '';

  static const openAiBaseUrl = 'https://api.openai.com/v1';

  static const openAiModel = 'gpt-4.1-mini';

  static bool get hasOpenAiApiKey => openAiApiKey.isNotEmpty;
}
