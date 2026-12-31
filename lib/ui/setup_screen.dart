import 'package:material_ui/material_ui.dart';

import 'logo.dart';
import 'scope.dart';

/// Shown once, until the song folder has been chosen.
class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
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
                  AppName(logoSize: 48, style: theme.textTheme.headlineLarge),
                  const SizedBox(height: 16),
                  Text(
                    'Choose your main song folder, the one that contains ARTIST and GEETMALA.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  ListenableBuilder(
                    listenable: app,
                    builder: (context, _) => app.checking
                        ? const Row(
                            children: [
                              SizedBox.square(
                                dimension: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                ),
                              ),
                              SizedBox(width: 16),
                              Expanded(
                                child: Text(
                                  'Checking your song folder. This can take a few seconds.',
                                ),
                              ),
                            ],
                          )
                        : FilledButton.icon(
                            onPressed: () => chooseFolder(context),
                            icon: const Icon(Icons.folder_open),
                            label: const Text('Choose song folder'),
                          ),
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
