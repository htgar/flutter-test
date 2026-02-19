import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:doc_vault/providers/app_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Settings'),
          ),
          body: ListView(
            children: [
              _buildSection('AI Model', [
                ListTile(
                  leading: Icon(
                    provider.aiStatus == 'Ready'
                        ? Icons.check_circle
                        : Icons.hourglass_empty,
                    color: provider.aiStatus == 'Ready'
                        ? Colors.green
                        : Colors.orange,
                  ),
                  title: Text('Status: ${provider.aiStatus}'),
                  subtitle: provider.aiIsLoading
                      ? LinearProgressIndicator(
                          value: provider.aiDownloadProgress)
                      : Text(provider.aiIsInitialized
                          ? 'Running locally with Qwen3 0.6B'
                          : 'Model not loaded'),
                ),
                if (!provider.aiIsInitialized && !provider.aiIsLoading)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: FilledButton.icon(
                      onPressed: () => _initAI(provider),
                      icon: const Icon(Icons.download),
                      label: const Text('Download & Initialize Model'),
                    ),
                  ),
                const SizedBox(height: 8),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'All AI processing happens locally on your device using Cactus Compute. '
                    'No data is sent to external servers.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ]),
              _buildSection('Data', [
                ListTile(
                  leading: const Icon(Icons.storage),
                  title: Text('Documents: ${provider.documents.length}'),
                ),
                ListTile(
                  leading: const Icon(Icons.tag),
                  title: Text('Tags: ${provider.tags.length}'),
                ),
                ListTile(
                  leading: const Icon(Icons.chat),
                  title: Text('Chat messages: ${provider.chatHistory.length}'),
                  trailing: TextButton(
                    onPressed: () => _clearChatHistory(provider),
                    child: const Text('Clear'),
                  ),
                ),
              ]),
              _buildSection('About', [
                const ListTile(
                  leading: Icon(Icons.info),
                  title: Text('DocVault'),
                  subtitle: Text('AI-Powered Document Storage\nVersion 1.0.0'),
                ),
                const ListTile(
                  leading: Icon(Icons.privacy_tip),
                  title: Text('Privacy First'),
                  subtitle: Text(
                      'All documents, embeddings, and AI processing happen locally on your device.'),
                ),
                const ListTile(
                  leading: Icon(Icons.memory),
                  title: Text('Powered by Cactus'),
                  subtitle: Text('High-performance on-device AI inference'),
                ),
              ]),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ),
        ...children,
        const Divider(),
      ],
    );
  }

  Future<void> _initAI(AppProvider provider) async {
    try {
      await provider.initAI();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to initialize AI: $e')),
        );
      }
    }
  }

  Future<void> _clearChatHistory(AppProvider provider) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Chat History'),
        content:
            const Text('Are you sure you want to clear all chat messages?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await provider.clearChatHistory();
    }
  }
}
