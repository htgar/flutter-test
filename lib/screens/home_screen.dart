import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:doc_vault/providers/app_provider.dart';
import 'package:doc_vault/screens/documents_screen.dart';
import 'package:doc_vault/screens/chat_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:doc_vault/screens/voice_note_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: const [
          DocumentsScreen(),
          ChatScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.folder), label: 'Documents'),
          NavigationDestination(icon: Icon(Icons.chat), label: 'Ask AI'),
        ],
      ),
      floatingActionButton: _buildFAB(),
    );
  }

  Widget? _buildFAB() {
    if (_selectedIndex != 0) return null;

    return FloatingActionButton.extended(
      onPressed: _showAddOptions,
      icon: const Icon(Icons.add),
      label: const Text('Add Document'),
    );
  }

  void _showAddOptions() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.picture_as_pdf, color: Colors.red),
                title: const Text('Upload PDF'),
                onTap: () {
                  Navigator.pop(context);
                  _pickPDF();
                },
              ),
              ListTile(
                leading: const Icon(Icons.image, color: Colors.blue),
                title: const Text('Upload Image'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage();
                },
              ),
              ListTile(
                leading: const Icon(Icons.description, color: Colors.green),
                title: const Text('Upload Text File'),
                onTap: () {
                  Navigator.pop(context);
                  _pickTextFile();
                },
              ),
              ListTile(
                leading: const Icon(Icons.mic, color: Colors.purple),
                title: const Text('Record Voice Note'),
                onTap: () {
                  Navigator.pop(context);
                  _recordVoiceNote();
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit, color: Colors.orange),
                title: const Text('Create Text Note'),
                onTap: () {
                  Navigator.pop(context);
                  _createTextNote();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickPDF() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null && result.files.single.path != null) {
      final file = result.files.single;
      await context.read<AppProvider>().addDocumentFromFile(
            file.path!,
            file.name,
            'pdf',
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added: ${file.name}')),
        );
      }
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      await context.read<AppProvider>().addDocumentFromFile(
            image.path,
            image.name,
            'image',
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image added')),
        );
      }
    }
  }

  Future<void> _pickTextFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'md'],
    );

    if (result != null && result.files.single.path != null) {
      final file = result.files.single;
      await context.read<AppProvider>().addDocumentFromFile(
            file.path!,
            file.name,
            'txt',
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added: ${file.name}')),
        );
      }
    }
  }

  Future<void> _recordVoiceNote() async {
    final path = await showDialog<String>(
      context: context,
      builder: (context) => const VoiceNoteDialog(),
    );

    if (path != null) {
      await context.read<AppProvider>().addVoiceNote(path);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Voice note added')),
        );
      }
    }
  }

  Future<void> _createTextNote() async {
    final controller = TextEditingController();
    final titleController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Text Note'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Content',
                border: OutlineInputBorder(),
              ),
              maxLines: 5,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result == true && controller.text.isNotEmpty) {
      await context.read<AppProvider>().addTextNote(
            titleController.text.isEmpty
                ? 'Untitled Note'
                : titleController.text,
            controller.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Note saved')),
        );
      }
    }
  }
}
