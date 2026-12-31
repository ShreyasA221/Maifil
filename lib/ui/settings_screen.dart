import 'package:material_ui/material_ui.dart';

import 'mini_player.dart';
import 'scope.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      bottomNavigationBar: const MiniPlayer(),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: const Text('Change song folder'),
              subtitle: Text(
                app.checking
                    ? 'Checking the folder'
                    : app.reachable
                    ? app.folder!.name
                    : '${app.folder!.name}\nCannot be opened right now',
              ),
              trailing: app.checking
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    )
                  : null,
              enabled: !app.checking,
              onTap: () => chooseFolder(context),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text('Theme'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                  ButtonSegment(value: ThemeMode.system, label: Text('System')),
                ],
                selected: {app.theme},
                onSelectionChanged: (v) => app.setTheme(v.single),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
