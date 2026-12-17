import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/supabase_config.dart';
import 'screens/main_navigation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Połączenie z Supabase musi być gotowe przed pokazaniem pierwszego ekranu
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.anonKey,
  );

  runApp(const FirstAidApp());
}

class FirstAidApp extends StatelessWidget {
  const FirstAidApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ABC Pierwszej Pomocy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.redAccent,
          primary: Colors.red.shade700,
        ),
        useMaterial3: true,
      ),
      // W przeglądarce aplikacja ma szerokość telefonu (max 450 px), a boki są szare
      builder: (context, child) {
        return Container(
          color: const Color(0xFFE2E8F0),
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: ClipRect(child: child!),
          ),
        );
      },
      home: const MainNavigationScreen(),
    );
  }
}