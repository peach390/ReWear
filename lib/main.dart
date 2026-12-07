
import 'package:material_ui/material_ui.dart';
import 'screens/start_screen.dart';
import 'theme/app_theme.dart';
import 'database/database_helper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final db = await DatabaseHelper.instance.database;

  final tables = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table'",
  );

  debugPrint('Database initialized successfully!');
  debugPrint('Database path: ${db.path}');
  debugPrint('Database tables: $tables');

  runApp(const ReWearApp());
}

class ReWearApp extends StatelessWidget {
  const ReWearApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ReWear',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const StartScreen(),
    );
  }
}
