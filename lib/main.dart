import 'package:flutter/material.dart';

import 'nav.dart';
import 'screens/generator_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/opening_screen.dart';
import 'screens/play_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/subjects_screen.dart';
import 'storage.dart';
import 'sync/cloud_sync.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(SrishtiApp(home: OpeningScreen(ready: _load(), child: const LoginGate(child: SetupGate(child: HomeShell())))));
}

Future<void> _load() async {
  await store.load();
  await cloud.load();
}

class SrishtiApp extends StatelessWidget {
  const SrishtiApp({super.key, this.home = const HomeShell()});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Srishti Papers',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeMode: ThemeMode.light,
      home: home,
    );
  }
}

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  static const _tabs = [
    (AppTab.home, Icons.home_outlined, Icons.home_rounded, 'Home'),
    (AppTab.subjects, Icons.menu_book_outlined, Icons.menu_book_rounded, 'Subjects'),
    (AppTab.make, Icons.add_circle_outline_rounded, Icons.add_circle_rounded, 'Make'),
    (AppTab.play, Icons.sports_esports_outlined, Icons.sports_esports_rounded, 'Play'),
    (AppTab.papers, Icons.description_outlined, Icons.description_rounded, 'My papers'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([store, appTab]),
      builder: (context, _) {
        final tab = appTab.value;
        final page = switch (tab) {
          AppTab.home => const HomeScreen(),
          AppTab.subjects => const SubjectsScreen(),
          AppTab.make => GeneratorScreen(onGenerated: () => appTab.value = AppTab.papers),
          AppTab.play => const PlayScreen(),
          AppTab.papers => const HistoryScreen(),
        };
        return Scaffold(
          body: page,
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab.index,
            onDestinationSelected: (i) => appTab.value = AppTab.values[i],
            destinations: [
              for (final (_, icon, selectedIcon, label) in _tabs)
                NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selectedIcon), label: label),
            ],
          ),
        );
      },
    );
  }
}
