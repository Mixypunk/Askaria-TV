import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'core/providers/player_provider.dart';
import 'core/services/api_service.dart';
import 'ui/login_tv.dart';
import 'ui/home_tv.dart';
import 'core/services/theme_notifier.dart';

// ── Système de design Askaria TV (cohérent avec l'app PC) ────────────────────
class Sp {
  // Fonds (Thème OLED pur)
  static const bg       = Color(0xFF000000); // Noir OLED pur
  static const surface  = Color(0xFF0A0A0A); // Sidebar, surface principale
  static const surface2 = Color(0xFF121212); // Cards, zone contenu
  static const surface3 = Color(0xFF1A1A1A); // Éléments interactifs
  static const surface4 = Color(0xFF242424); // Hover léger
  static const surface5 = Color(0xFF333333); // Bordures visibles

  // Accent Askaria
  static const ac  = Color(0xFFE8375A); // Rose/rouge principal
  static const ac2 = Color(0xFFC92D4A); // Hover/pressé

  // Texte
  static const t1 = Color(0xFFF0F0F0); // Texte principal
  static const t2 = Color(0xFF909090); // Texte secondaire
  static const t3 = Color(0xFF525252); // Texte dim

  // Bordures
  static final bd  = Colors.white.withValues(alpha: 0.07);
  static final bd2 = Colors.white.withValues(alpha: 0.13);

  // Focus TV — border blanche nette
  static const focusBorder = Colors.white;

  // ── Aliases de compatibilité (anciens tokens) ───────────────────────────
  // Permettent aux fichiers non encore redesignés de compiler sans modification
  static const focus   = ac;       // ancien accent bleu → rose Askaria
  static const text    = t1;       // ancien Sp.text
  static const textDim = t2;       // ancien Sp.textDim
  static const g1      = ac;       // anciens gradient tokens
  static const g2      = ac;
  static const g3      = ac2;
}

// Gradient de marque Askaria
const kGrad = LinearGradient(
  colors: [Color(0xFFE8375A), Color(0xFFC92D4A)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

// Gradient hero pour la home
const kHeroGrad = LinearGradient(
  colors: [Color(0xFF3A0F18), Color(0xFF080808)],
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
);


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Capture les erreurs Flutter avant runApp (évite l'écran blanc)
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };

  // Bloquer en mode paysage pour la TV
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // Initialiser just_audio_background AVANT runApp
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.mixypunk.askaria_tv.channel.audio',
      androidNotificationChannelName: 'Askaria TV — Lecture',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: true,
      notificationColor: const Color(0xFF1C1C24),
      androidNotificationIcon: 'mipmap/ic_launcher',
    );
  } catch (e) {
    debugPrint('JustAudioBackground init error: $e');
  }

  runApp(const AskariaTvWrapper());
}

class AskariaTvWrapper extends StatefulWidget {
  const AskariaTvWrapper({super.key});

  @override
  State<AskariaTvWrapper> createState() => _AskariaTvWrapperState();
}

class _AskariaTvWrapperState extends State<AskariaTvWrapper> {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  bool _ready = false;
  bool _logged = false;

  @override
  void initState() {
    super.initState();
    SwingApiService.sessionExpired.addListener(_onSessionExpired);
    _initApp();
  }

  @override
  void dispose() {
    SwingApiService.sessionExpired.removeListener(_onSessionExpired);
    super.dispose();
  }

  void _onSessionExpired() {
    if (!mounted) return;
    setState(() => _logged = false);
    final nav = _navKey.currentState;
    if (nav != null) {
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginTvScreen()),
        (_) => false,
      );
    }
  }

  Future<void> _initApp() async {
    try {
      final api = SwingApiService();
      await api.loadSettings();
      await ThemeNotifier.instance.load();
      _logged = await api.checkAuth();
    } catch (_) {
      _logged = false;
    }
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: Sp.bg),
        home: Scaffold(
          backgroundColor: Sp.bg,
          body: Center(
            child: CircularProgressIndicator(
              color: Sp.ac,
              strokeWidth: 2,
            ),
          ),
        ),
      );
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => PlayerProvider()),
        ChangeNotifierProvider.value(value: ThemeNotifier.instance),
      ],
      child: MaterialApp(
        title: 'Askaria TV',
        navigatorKey: _navKey,
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.dark,
        darkTheme: ThemeData(
          useMaterial3: false,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: Sp.bg,
          fontFamily: 'Roboto',
          colorScheme: ColorScheme.dark(
            primary: Sp.ac,
            secondary: Sp.ac2,
            surface: Sp.surface,
          ),
          focusColor: Sp.ac.withValues(alpha: 0.25),
          highlightColor: Sp.ac.withValues(alpha: 0.15),
          splashColor: Sp.ac.withValues(alpha: 0.1),
          textTheme: const TextTheme(
            bodyLarge:  TextStyle(color: Sp.t1, fontSize: 18),
            bodyMedium: TextStyle(color: Sp.t2, fontSize: 15),
            bodySmall:  TextStyle(color: Sp.t3, fontSize: 13),
          ),
        ),
        home: _logged ? const HomeTvScreen() : const LoginTvScreen(),
      ),
    );
  }
}
