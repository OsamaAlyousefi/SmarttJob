import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:smart_job/navigation/app_router.dart';
import 'package:smart_job/services/ai_service.dart';
import 'package:smart_job/services/profile_controller.dart';
import 'package:smart_job/services/supabase_service.dart';
import 'package:smart_job/theme/theme.dart';
import 'package:smart_job/theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  await SupabaseService.init();
  await ThemeController.instance.load();

  // Diagnostic: confirm each provider key was loaded at boot so the dual
  // AI fallback can actually fire.
  // ignore: avoid_print
  print('[SmartJob] Gemini key loaded: '
      '${(dotenv.env['GEMINI_API_KEY'] ?? '').isNotEmpty}');
  // ignore: avoid_print
  print('[SmartJob] OpenRouter key loaded: '
      '${(dotenv.env['OPENROUTER_API_KEY'] ?? '').isNotEmpty}');
  // ignore: avoid_print
  print('[SmartJob] Cerebras key loaded: '
      '${(dotenv.env['CEREBRAS_API_KEY'] ?? '').isNotEmpty}');

  // One-shot diagnostic: print the Cerebras model IDs this account has
  // access to so we stop guessing at slugs.
  // ignore: discarded_futures
  AiService.instance.printCerebrasModels();

  // If we already have a Supabase session, hydrate CvStore from the user's
  // saved cv_data before first frame so the dashboard/templates have real
  // content immediately.
  if (SupabaseService.instance.isSignedIn) {
    await CvStore.hydrate();
    await ProfileController.instance.hydrate();
  }

  runApp(SmartJobApp(
    startAtHome: SupabaseService.instance.isSignedIn &&
        SupabaseService.instance.currentUser?.email != null,
  ));
}

class SmartJobApp extends StatelessWidget {
  final bool startAtHome;
  const SmartJobApp({super.key, this.startAtHome = false});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance.mode,
      builder: (_, mode, __) {
        return MaterialApp(
          title: 'SmartJob',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: smartJobLight(),
          darkTheme: smartJobDark(),
          initialRoute: startAtHome ? Routes.shell : Routes.login,
          onGenerateRoute: onGenerateRoute,
        );
      },
    );
  }
}
