// LotteryMigo — stats-only lottery data and number tools.
// No ticket sales, no real-money play, no win guarantees.
// Data: live lotterymigo.com JSON, bundled sample fallback (see data_service.dart).
// Ads: disabled by design in this scaffold (see ads.dart).

import 'package:material_ui/material_ui.dart';

import 'notifications.dart';
import 'screens/checker_screen.dart';
import 'screens/drum_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/generator_screen.dart';
import 'screens/heatmap_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Local draw-night reminders only — no server, no Firebase yet.
  await NotificationService.init();
  await NotificationService.rescheduleIfEnabled();
  runApp(const LotteryMigoApp());
}

class LotteryMigoApp extends StatelessWidget {
  const LotteryMigoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LotteryMigo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const MainNav(),
    );
  }
}

class MainNav extends StatefulWidget {
  const MainNav({super.key});

  @override
  State<MainNav> createState() => _MainNavState();
}

class _MainNavState extends State<MainNav> {
  int _index = 0;

  static const _screens = [
    HomeScreen(),
    GeneratorScreen(),
    DrumScreen(),
    HeatmapScreen(),
    CheckerScreen(),
    HistoryScreen(),
    FavoritesScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.indigo,
        unselectedItemColor: Colors.grey,
        onTap: (i) => setState(() => _index = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.casino), label: 'Generate'),
          BottomNavigationBarItem(icon: Icon(Icons.circle), label: 'Drum'),
          BottomNavigationBarItem(icon: Icon(Icons.grid_on), label: 'Heatmap'),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: 'Checker'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'History'),
          BottomNavigationBarItem(icon: Icon(Icons.favorite), label: 'Saved'),
        ],
      ),
    );
  }
}
