import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:doc_vault/providers/app_provider.dart';
import 'package:doc_vault/models/models.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final Set<String> _expandedThoughtMessages = <String>{};
  bool _isLoading = false;
  bool _thinkingExpanded = false;
  Timer? _thinkingTicker;
  int _thinkingTick = 0;
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        return Column(
          children: [
            _buildFilterBar(provider),
            Expanded(
              child: provider.chatHistory.isEmpty
                  ? _buildEmptyState()
                  : _buildChatList(provider.chatHistory),
            ),
            _buildInputArea(provider),
          ],
        );
      },
    );
  }

  Widget _buildFilterBar(AppProvider provider) {
    return Container(
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            FilterChip(
              label: const Text('All Documents'),
              selected: _filter.isEmpty,
              onSelected: (_) => setState(() => _filter = ''),
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('PDFs Only'),
              selected: _filter == 'pdf',
              onSelected: (_) => setState(() => _filter = 'pdf'),
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('Images Only'),
              selected: _filter == 'image',
              onSelected: (_) => setState(() => _filter = 'image'),
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('Text Only'),
              selected: _filter == 'txt',
              onSelected: (_) => setState(() => _filter = 'txt'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text('Ask a question', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'I can help you find information\nfrom your documents',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildSuggestion('What documents do I have?'),
              _buildSuggestion('Summarize my PDFs'),
              _buildSuggestion('Find information about...'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestion(String text) {
    return ActionChip(
      label: Text(text),
      onPressed: () {
        _controller.text = text;
        _sendMessage();
      },
    );
  }

  Widget _buildChatList(List<ChatMessage> messages) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: messages.length + (_isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (_isLoading && index == messages.length) {
          return _buildThinkingBubble();
        }
        final msg = messages[index];
        return _buildMessageBubble(msg);
      },
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    final isUser = msg.role == 'user';
    final parsed = isUser
        ? (visibleText: msg.content, thinkingText: null as String?)
        : _parseAssistantContent(msg.content);
    final messageKey = '${msg.id}:${msg.createdAt}';
    final thinkingExpanded = _expandedThoughtMessages.contains(messageKey);
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        decoration: BoxDecoration(
          color: isUser
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser &&
                parsed.thinkingText != null &&
                parsed.thinkingText!.trim().isNotEmpty) ...[
              InkWell(
                onTap: () {
                  setState(() {
                    if (thinkingExpanded) {
                      _expandedThoughtMessages.remove(messageKey);
                    } else {
                      _expandedThoughtMessages.add(messageKey);
                    }
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      const Icon(Icons.psychology_alt_outlined, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        'Thought process',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const Spacer(),
                      Icon(thinkingExpanded
                          ? Icons.expand_less
                          : Icons.expand_more),
                    ],
                  ),
                ),
              ),
              if (thinkingExpanded) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    parsed.thinkingText!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
            if (parsed.visibleText.trim().isNotEmpty)
              Text(
                parsed.visibleText,
                style: TextStyle(color: isUser ? Colors.white : null),
              ),
            const SizedBox(height: 4),
            Text(
              _formatTime(msg.createdAtDateTime),
              style: TextStyle(
                fontSize: 10,
                color: isUser ? Colors.white70 : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  ({String visibleText, String? thinkingText}) _parseAssistantContent(
      String content) {
    final thinkPattern =
        RegExp(r'<think>([\s\S]*?)</think>', caseSensitive: false);
    final matches = thinkPattern.allMatches(content).toList();

    final thoughts = matches
        .map((m) => (m.group(1) ?? '').trim())
        .where((s) => s.isNotEmpty)
        .join('\n\n')
        .trim();

    final visibleText = content
        .replaceAll(thinkPattern, '')
        .replaceAll(RegExp(r'<\|[^>]+?\|>'), '')
        .trim();

    return (
      visibleText: visibleText,
      thinkingText: thoughts.isEmpty ? null : thoughts,
    );
  }

  Widget _buildThinkingBubble() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () =>
                  setState(() => _thinkingExpanded = !_thinkingExpanded),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Text('Thinking${'.' * ((_thinkingTick % 3) + 1)}'),
                    const Spacer(),
                    Icon(_thinkingExpanded
                        ? Icons.expand_less
                        : Icons.expand_more),
                  ],
                ),
              ),
            ),
            if (_thinkingExpanded) ...[
              const SizedBox(height: 8),
              Text(
                _filter.isEmpty
                    ? 'Searching all documents and composing an answer.'
                    : 'Searching "$_filter" documents and composing an answer.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInputArea(AppProvider provider) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              decoration: InputDecoration(
                hintText: 'Ask about your documents...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              maxLines: null,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            child: IconButton(
              icon: _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              onPressed: _isLoading ? null : _sendMessage,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    return '${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _sendMessage() async {
    if (_controller.text.trim().isEmpty) return;

    final question = _controller.text.trim();
    _controller.clear();

    final provider = context.read<AppProvider>();

    await provider.addChatMessage(ChatMessage(role: 'user', content: question));

    setState(() {
      _isLoading = true;
      _thinkingExpanded = false;
      _thinkingTick = 0;
    });
    _startThinkingTicker();

    try {
      final answer = await provider.askQuestion(question,
          filter: _filter.isEmpty ? null : _filter);
      await provider
          .addChatMessage(ChatMessage(role: 'assistant', content: answer));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }

    _stopThinkingTicker();
    setState(() => _isLoading = false);
    _scrollToBottom();
  }

  void _startThinkingTicker() {
    _thinkingTicker?.cancel();
    _thinkingTicker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted || !_isLoading) return;
      setState(() => _thinkingTick++);
    });
  }

  void _stopThinkingTicker() {
    _thinkingTicker?.cancel();
    _thinkingTicker = null;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _stopThinkingTicker();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}
