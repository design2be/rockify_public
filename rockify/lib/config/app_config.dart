class AppConfig {
  const AppConfig._();

  static const appName = 'Rockify';

  static String get openAiApiKey => 'sk-proj-';

  static const openAiBaseUrl = 'https://api.openai.com/v1';

  static const openAiModel = 'gpt-4.1-mini';

  static const openAiImageModel = 'gpt-image-1';
}
