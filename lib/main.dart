import 'package:flutter/material.dart';

import 'screens/generator_screen.dart';
import 'screens/history_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/vault_screen.dart';
import 'storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  runApp(const SrishtiApp());
}

class SrishtiApp extends StatelessWidget {
  const SrishtiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Srishti Papers',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF3F51B5), useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF3F51B5),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  static const _titles = ['Knowledge vault', 'New paper', 'History'];

  void _openSettings() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final pages = [
          const VaultScreen(),
          GeneratorScreen(onGenerated: () => setState(() => _tab = 2)),
          const HistoryScreen(),
        ];
        return Scaffold(
          appBar: AppBar(
            title: Text(_titles[_tab]),
            actions: [
              IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: _openSettings,
              ),
            ],
          ),
          body: Column(
            children: [
              if (store.apiKey.isEmpty)
                MaterialBanner(
                  content: const Text('Add your free Gemini API key so the app can read pages and write papers.'),
                  leading: const Icon(Icons.key_outlined),
                  actions: [TextButton(onPressed: _openSettings, child: const Text('Open settings'))],
                ),
              Expanded(child: pages[_tab]),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.menu_book_outlined), label: 'Vault'),
              NavigationDestination(icon: Icon(Icons.edit_document), label: 'Generate'),
              NavigationDestination(icon: Icon(Icons.history), label: 'History'),
            ],
          ),
        );
      },
    );
  }
}
