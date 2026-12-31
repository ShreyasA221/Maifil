import 'package:material_ui/material_ui.dart';

import '../core/catalogue.dart';
import '../core/library.dart';
import 'library_screen.dart' show languages;
import 'scope.dart';

/// Corrects a song's details in the app. The file itself is never changed.
class EditScreen extends StatefulWidget {
  const EditScreen(this.song, {super.key});

  final Song song;

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  final _title = TextEditingController();
  final _film = TextEditingController();
  final _singers = TextEditingController();
  final _music = TextEditingController();
  String? _lang;
  String? _year;
  bool _instrumental = false;

  @override
  void initState() {
    super.initState();
    _fill(widget.song.details);
  }

  void _fill(SongDetails d) {
    _title.text = d.title;
    _film.text = d.film ?? '';
    _singers.text = d.singers.join(', ');
    _music.text = d.music ?? '';
    _lang = d.lang;
    _year = d.year;
    _instrumental = d.kind == SongKind.instrumental;
  }

  @override
  void dispose() {
    for (final c in [_title, _film, _singers, _music]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final scope = Scope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final old = widget.song.details;
    String? text(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final sortable =
        old.kind == SongKind.song || old.kind == SongKind.instrumental;

    try {
      await scope.app.correct(
        widget.song,
        SongDetails(
          title: text(_title) ?? old.title,
          film: text(_film),
          singers: [
            for (final s in _singers.text.split(','))
              if (s.trim().isNotEmpty) s.trim(),
          ],
          music: text(_music),
          lang: _lang,
          kind: !sortable
              ? old.kind
              : _instrumental
              ? SongKind.instrumental
              : SongKind.song,
          folder: old.folder,
          order: old.order,
          author: old.author,
          year: _year,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not save. Check free space.')),
      );
      return;
    }
    scope.player.refresh((s) => scope.app.songByKey(s.key) ?? s);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.song;
    final d = song.details;
    final inLanguage =
        d.folder == null &&
        (d.kind == SongKind.song || d.kind == SongKind.instrumental);
    Widget field(TextEditingController c, String label, {String? help}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: TextField(
            controller: c,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: label,
              helperText: help,
              border: const OutlineInputBorder(),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit details'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Save')),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(song.path, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            if (song.candidates.isNotEmpty) ...[
              const Text('This title fits more than one song. Which is it?'),
              const SizedBox(height: 8),
              for (final c in song.candidates)
                Card(
                  child: ListTile(
                    title: Text(c.title),
                    subtitle: Text(
                      [
                        ?c.film,
                        if (c.singers.isNotEmpty) c.singers.join(', '),
                      ].join(' · '),
                    ),
                    onTap: () => setState(() => _fill(c)),
                  ),
                ),
              const SizedBox(height: 16),
            ],
            field(_title, 'Song'),
            field(_film, 'Film or album'),
            field(_singers, 'Singers', help: 'Separate names with commas'),
            field(_music, 'Music director'),
            if (inLanguage) ...[
              SegmentedButton<String>(
                emptySelectionAllowed: true,
                segments: [
                  for (final e in languages.entries)
                    ButtonSegment(value: e.key, label: Text(e.value)),
                ],
                selected: {?_lang},
                onSelectionChanged: (v) =>
                    setState(() => _lang = v.firstOrNull),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Instrumental'),
                value: _instrumental,
                onChanged: (v) => setState(() => _instrumental = v),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Your song file is not changed.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
