import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'library_screen.dart';
import 'mini_player.dart';
import 'scope.dart';

/// Choose a library, or add a folder as a new one.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Scope.of(context).app.addFolder();
    } on PlatformException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not add this folder.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    return Scaffold(
      appBar: AppBar(title: const Text('Maifil')),
      bottomNavigationBar: const MiniPlayer(),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          if (!app.ready) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (app.libraries.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 24, 4, 24),
                  child: Text(
                    'Choose a folder of songs. Each folder you add becomes its own library.',
                  ),
                ),
              for (final library in app.libraries) _LibraryCard(library),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: () => _add(context),
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: const Text('Add music folder'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard(this.library);

  final MusicLibrary library;

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    final colors = Theme.of(context).colorScheme;
    final status = [
      if (library.loaded) songCount(library.songs.length),
      ?library.progress,
    ].join(' · ');
    return Card(
      elevation: 0,
      color: colors.surface,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
        leading: Icon(
          Icons.library_music_outlined,
          color: colors.primary,
          size: 32,
        ),
        title: Text(
          library.name,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        subtitle: Text(
          [if (status.isNotEmpty) status, ?library.problem].join('\n'),
        ),
        onTap: () => open(context, LibraryScreen(library)),
        trailing: PopupMenuButton<VoidCallback>(
          tooltip: 'Library options',
          onSelected: (run) => run(),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: () => _rename(context, app),
              child: const Text('Rename'),
            ),
            PopupMenuItem(
              value: () => app.rescan(library),
              child: const Text('Look for new songs'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _rename(BuildContext context, AppState app) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(library.name),
    );
    if (name != null && name.trim().isNotEmpty) {
      await app.rename(library, name.trim());
    }
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog(this.name);

  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _text = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rename library'),
    content: TextField(
      controller: _text,
      autofocus: true,
      decoration: const InputDecoration(
        helperText: 'Only changes the name shown here.',
      ),
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _text.text),
        child: const Text('Rename'),
      ),
    ],
  );
}
