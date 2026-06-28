import 'package:flutter/material.dart';

import '../config/app_config.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const routeName = '/settings';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _SettingsTile(
              icon: Icons.app_settings_alt_outlined,
              title: 'App name',
              subtitle: AppConfig.appName,
            ),
            _SettingsTile(
              icon: Icons.smart_toy_outlined,
              title: 'OpenAI model',
              subtitle: AppConfig.openAiModel,
            ),
            _SettingsTile(
              icon: Icons.link_outlined,
              title: 'OpenAI base URL',
              subtitle: AppConfig.openAiBaseUrl,
            ),
            _SettingsTile(
              icon: AppConfig.hasOpenAiApiKey
                  ? Icons.check_circle_outline
                  : Icons.warning_amber_outlined,
              title: 'OpenAI API key',
              subtitle: AppConfig.hasOpenAiApiKey
                  ? 'Configured'
                  : 'Missing. Add it to AppConfig.openAiApiKey.',
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
      ),
    );
  }
}
