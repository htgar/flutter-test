import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:doc_vault/providers/app_provider.dart';
import 'package:doc_vault/models/models.dart';

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  String _searchQuery = '';
  String _filterType = 'all';

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        var documents = provider.documents;

        if (_searchQuery.isNotEmpty) {
          documents = documents
              .where((d) =>
                  d.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                  d.content.toLowerCase().contains(_searchQuery.toLowerCase()))
              .toList();
        }

        if (_filterType != 'all') {
          documents =
              documents.where((d) => d.fileType == _filterType).toList();
        }

        return Column(
          children: [
            _buildSearchAndFilter(),
            Expanded(
              child: documents.isEmpty
                  ? _buildEmptyState()
                  : _buildDocumentList(documents),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSearchAndFilter() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(
            decoration: InputDecoration(
              hintText: 'Search documents...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('All', 'all'),
                _buildFilterChip('PDF', 'pdf'),
                _buildFilterChip('Images', 'image'),
                _buildFilterChip('Text', 'txt'),
                _buildFilterChip('Audio', 'audio'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _filterType == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => setState(() => _filterType = value),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_open, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text('No documents yet',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text('Tap + to add your first document',
              style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }

  Widget _buildDocumentList(List<Document> documents) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: documents.length,
      itemBuilder: (context, index) {
        final doc = documents[index];
        return _buildDocumentCard(doc);
      },
    );
  }

  Widget _buildDocumentCard(Document doc) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: _buildFileTypeIcon(doc.fileType),
        title: Text(doc.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              doc.content.substring(0, (doc.content.length).clamp(0, 100)),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Added ${_formatDate(doc.createdAtDateTime)}',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.grey),
            ),
          ],
        ),
        isThreeLine: true,
        trailing: PopupMenuButton(
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'view', child: Text('View')),
            const PopupMenuItem(value: 'tags', child: Text('Manage Tags')),
            const PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
          onSelected: (value) => _handleAction(value, doc),
        ),
        onTap: () => _viewDocument(doc),
      ),
    );
  }

  Widget _buildFileTypeIcon(String fileType) {
    IconData icon;
    Color color;
    switch (fileType.toLowerCase()) {
      case 'pdf':
        icon = Icons.picture_as_pdf;
        color = Colors.red;
        break;
      case 'jpg':
      case 'jpeg':
      case 'png':
        icon = Icons.image;
        color = Colors.blue;
        break;
      case 'txt':
        icon = Icons.description;
        color = Colors.green;
        break;
      case 'audio':
      case 'm4a':
      case 'wav':
        icon = Icons.audiotrack;
        color = Colors.purple;
        break;
      default:
        icon = Icons.insert_drive_file;
        color = Colors.grey;
    }
    return CircleAvatar(
        backgroundColor: color.withOpacity(0.2),
        child: Icon(icon, color: color));
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  void _handleAction(String action, Document doc) async {
    switch (action) {
      case 'view':
        _viewDocument(doc);
        break;
      case 'tags':
        _showTagsDialog(doc);
        break;
      case 'delete':
        _deleteDocument(doc);
        break;
    }
  }

  void _viewDocument(Document doc) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(doc.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Type: ${doc.fileType.toUpperCase()}'),
              const SizedBox(height: 8),
              const Text('Content:',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Container(
                constraints: const BoxConstraints(maxHeight: 300),
                child: SingleChildScrollView(
                  child: Text(doc.content),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close')),
        ],
      ),
    );
  }

  void _showTagsDialog(Document doc) {
    showModalBottomSheet(
      context: context,
      builder: (context) => _TagsManager(document: doc),
    );
  }

  void _deleteDocument(Document doc) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Document'),
        content: Text('Are you sure you want to delete "${doc.title}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await context.read<AppProvider>().deleteDocument(doc);
    }
  }
}

class _TagsManager extends StatefulWidget {
  final Document document;
  const _TagsManager({required this.document});

  @override
  State<_TagsManager> createState() => _TagsManagerState();
}

class _TagsManagerState extends State<_TagsManager> {
  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Manage Tags',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: provider.tags.map((tag) {
                  final isSelected =
                      widget.document.tags.any((t) => t.id == tag.id);
                  return FilterChip(
                    label: Text(tag.name),
                    selected: isSelected,
                    onSelected: (_) async {
                      if (isSelected) {
                        await provider.removeTagFromDocument(
                            widget.document, tag);
                      } else {
                        await provider.addTagToDocument(widget.document, tag);
                      }
                      setState(() {});
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      decoration: const InputDecoration(
                        hintText: 'New tag name',
                        border: OutlineInputBorder(),
                      ),
                      onFieldSubmitted: (value) async {
                        if (value.isNotEmpty) {
                          await provider.createTag(value);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    icon: const Icon(Icons.add),
                    onPressed: () async {
                      final controller = TextEditingController();
                      final name = await showDialog<String>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('New Tag'),
                          content: TextField(
                              controller: controller, autofocus: true),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Cancel')),
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(context, controller.text),
                              child: const Text('Create'),
                            ),
                          ],
                        ),
                      );
                      if (name != null && name.isNotEmpty) {
                        await provider.createTag(name);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
