import 'package:material_ui/material_ui.dart';

import 'scope.dart';

/// Shown once, until the song folder has been chosen.
class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Maifil', style: theme.textTheme.headlineLarge),
                  const SizedBox(height: 16),
                  Text(
                    'Choose your main song folder, the one that contains ARTIST and GEETMALA.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => chooseFolder(context),
                    icon: const Icon(Icons.folder_open),
                    label: const Text('Choose song folder'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
