import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../services/openai_api_client.dart';
import 'settings_screen.dart';

class MainView extends StatefulWidget {
  const MainView({super.key});

  static const routeName = '/main';

  @override
  State<MainView> createState() => _MainViewState();
}

class _MainViewState extends State<MainView> {
  final _openAiClient = OpenAiApiClient();
  bool _isCheckingOpenAi = false;
  String? _openAiResult;

  @override
  void dispose() {
    _openAiClient.close();
    super.dispose();
  }

  Future<void> _checkOpenAiConnection() async {
    setState(() {
      _isCheckingOpenAi = true;
      _openAiResult = null;
    });

    try {
      final response = await _openAiClient.createChatCompletion(
        prompt:
            'Reply with one short sentence confirming the mobile app is connected.',
      );
      setState(() => _openAiResult = response);
    } on Exception catch (error) {
      setState(() => _openAiResult = error.toString());
    } finally {
      if (mounted) {
        setState(() => _isCheckingOpenAi = false);
      }
    }
  }

  void _openSettings() {
    Navigator.of(context).pushNamed(SettingsScreen.routeName);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppConfig.appName),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.inbox_outlined,
                        size: 72,
                        color: colorScheme.outline,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Main view',
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'This area is intentionally empty and ready for product content.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'OpenAI',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppConfig.hasOpenAiApiKey
                            ? 'Configured with model ${AppConfig.openAiModel}.'
                            : 'Add an API key to AppConfig.openAiApiKey to enable requests.',
                        style: textTheme.bodyMedium,
                      ),
                      if (_openAiResult != null) ...[
                        const SizedBox(height: 12),
                        Text(_openAiResult!),
                      ],
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _isCheckingOpenAi
                            ? null
                            : _checkOpenAiConnection,
                        icon: _isCheckingOpenAi
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.bolt_outlined),
                        label: Text(
                          _isCheckingOpenAi ? 'Checking...' : 'Test OpenAI',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
