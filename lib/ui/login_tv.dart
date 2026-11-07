import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../core/services/api_service.dart';
import '../main.dart';
import 'home_tv.dart';

class LoginTvScreen extends StatefulWidget {
  const LoginTvScreen({super.key});
  @override
  State<LoginTvScreen> createState() => _LoginTvScreenState();
}

class _LoginTvScreenState extends State<LoginTvScreen>
    with SingleTickerProviderStateMixin {
  // ── Controllers ──────────────────────────────────────────────────────────────
  final _urlCtrl   = TextEditingController(text: 'http://192.168.');
  final _emailCtrl = TextEditingController();
  final _pwdCtrl   = TextEditingController();
  late final TabController _tabCtrl;

  // ── État onglet 1 (login classique) ──────────────────────────────────────────
  bool    _loading       = false;
  bool    _testingServer = false;
  String? _error;
  String? _serverOk;

  // ── État onglet 2 (via mobile) ────────────────────────────────────────────────
  String?  _tvCode;
  Timer?   _pollTimer;
  Timer?   _countdownTimer;
  int      _secondsLeft  = 300; // 5 minutes
  bool     _codeLoading  = false;
  String?  _pairError;
  bool     _pairSuccess  = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _urlCtrl.text = SwingApiService().baseUrl;

    // Générer le code dès qu'on passe sur l'onglet 2
    _tabCtrl.addListener(() {
      if (_tabCtrl.index == 1 && _tvCode == null && !_codeLoading) {
        _generateCode();
      }
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _urlCtrl.dispose();
    _emailCtrl.dispose();
    _pwdCtrl.dispose();
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  // ────────────────────────────────────────────────────────────────────────────
  // Onglet 1 — Login classique
  // ────────────────────────────────────────────────────────────────────────────

  Future<void> _testServer() async {
    setState(() { _testingServer = true; _error = null; _serverOk = null; });
    final url = _urlCtrl.text.trim();
    if (url.isEmpty || !url.startsWith('http')) {
      setState(() {
        _error       = 'URL invalide. Exemple: http://192.168.1.10:7777';
        _testingServer = false;
      });
      return;
    }
    try {
      final cleanUrl = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
      final response = await http
          .get(Uri.parse('$cleanUrl/auth/users'))
          .timeout(const Duration(seconds: 8));
      setState(() => (response.statusCode == 200 || response.statusCode == 401)
          ? _serverOk = '✅ Serveur joignable !'
          : _error    = '⚠️ Serveur répond HTTP ${response.statusCode}');
    } on Exception catch (e) {
      setState(() => _error = 'Serveur inaccessible: $e');
    } finally {
      if (mounted) setState(() => _testingServer = false);
    }
  }

  Future<void> _login() async {
    setState(() { _loading = true; _error = null; _serverOk = null; });
    try {
      final api = SwingApiService();
      final valid = await api.saveUrl(_urlCtrl.text.trim());
      if (!valid) {
        setState(() {
          _loading = false;
          _error = "URL invalide. Exemple: http://192.168.1.10:7777";
        });
        return;
      }
      final ok = await api.login(_emailCtrl.text.trim(), _pwdCtrl.text.trim());
      if (ok && mounted) {
        Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const HomeTvScreen()));
      }
    } on Exception catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ────────────────────────────────────────────────────────────────────────────
  // Onglet 2 — Via Mobile (code 6 chiffres)
  // ────────────────────────────────────────────────────────────────────────────

  Future<void> _generateCode() async {
    // Annuler les timers précédents
    _pollTimer?.cancel();
    _countdownTimer?.cancel();

    setState(() {
      _codeLoading  = true;
      _pairError    = null;
      _pairSuccess  = false;
      _tvCode       = null;
      _secondsLeft  = 300;
    });

    try {
      // Sauvegarder l'URL si elle a changé
      final url = _urlCtrl.text.trim();
      if (url.isNotEmpty && url.startsWith('http')) {
        await SwingApiService().saveUrl(url);
      }

      final code = await SwingApiService().createTvPairCode();
      if (!mounted) return;

      setState(() {
        _tvCode      = code;
        _codeLoading = false;
      });

      _startPolling();
      _startCountdown();
    } on Exception catch (e) {
      if (mounted) {
        setState(() {
          _pairError   = e.toString().replaceFirst('Exception: ', '');
          _codeLoading = false;
        });
      }
    }
  }

  void _startPolling() {
    _pollTimer = Timer.periodic(const Duration(milliseconds: 2500), (_) async {
      if (_tvCode == null || !mounted) return;
      try {
        final result = await SwingApiService().pollTvPair(_tvCode!);
        if (result != null && mounted) {
          // Approuvé !
          _pollTimer?.cancel();
          _countdownTimer?.cancel();
          setState(() => _pairSuccess = true);
          await Future.delayed(const Duration(milliseconds: 800));
          if (mounted) {
            Navigator.pushReplacement(
              context, MaterialPageRoute(builder: (_) => const HomeTvScreen()));
          }
        }
      } on Exception catch (e) {
        // Code expiré ou erreur → arrêter le polling et afficher l'erreur
        _pollTimer?.cancel();
        _countdownTimer?.cancel();
        if (mounted) {
          setState(() {
            _pairError = e.toString().replaceFirst('Exception: ', '');
            _tvCode    = null;
          });
        }
      }
    });
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        _countdownTimer?.cancel();
        _pollTimer?.cancel();
        if (mounted) {
          setState(() {
            _pairError = 'Code expiré. Appuyez sur "Nouveau code".';
            _tvCode    = null;
          });
        }
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  String _fmtCode(String code) {
    // Affiche "482 619" pour plus de lisibilité sur TV
    if (code.length == 6) return '${code.substring(0, 3)} ${code.substring(3)}';
    return code;
  }

  String _fmtTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }


  // ── UI ────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Sp.bg,
      body: Row(
        children: [
          // ── GAUCHE : Panel Askaria ─────────────────────────────────────────
          Expanded(
            flex: 5,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1A0A0D), Color(0xFF0D0305)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Stack(
                children: [
                  // Cercle décoratif flou en arrière-plan
                  Positioned(
                    top: -80,
                    left: -80,
                    child: Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Sp.ac.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -60,
                    right: -60,
                    child: Container(
                      width: 250,
                      height: 250,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Sp.ac.withValues(alpha: 0.04),
                      ),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Logo
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            color: Sp.ac,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Sp.ac.withValues(alpha: 0.4),
                                blurRadius: 40,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.music_note_rounded,
                              size: 56, color: Colors.white),
                        ),
                        const SizedBox(height: 28),
                        const Text(
                          'Askaria',
                          style: TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: -2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Votre musique, partout',
                          style: TextStyle(
                            fontSize: 17,
                            color: Sp.t2,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 48),
                        // Indicateurs de fonctionnalités
                        ...[
                          (Icons.wifi_rounded, 'Votre musique à chaque instant'),
                          (Icons.cast_rounded, 'Contrôle depuis le mobile'),
                          (Icons.library_music_rounded, 'Bibliothèque complète'),
                        ].map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(item.$1, color: Sp.ac, size: 18),
                              const SizedBox(width: 10),
                              Text(
                                item.$2,
                                style: const TextStyle(color: Sp.t2, fontSize: 15),
                              ),
                            ],
                          ),
                        )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Séparateur ──────────────────────────────────────────────────────
          Container(width: 1, color: Sp.bd),

          // ── DROITE : Formulaire ──────────────────────────────────────────
          Expanded(
            flex: 6,
            child: Container(
              color: Sp.bg,
              child: Column(
                children: [
                  // Onglets
                  Container(
                    margin: const EdgeInsets.fromLTRB(52, 44, 52, 0),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Sp.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TabBar(
                      controller: _tabCtrl,
                      indicator: BoxDecoration(
                        color: Sp.ac,
                        borderRadius: BorderRadius.circular(7),
                        boxShadow: [
                          BoxShadow(
                            color: Sp.ac.withValues(alpha: 0.3),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      labelColor: Colors.white,
                      unselectedLabelColor: Sp.t2,
                      labelStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      tabs: const [
                        Tab(text: 'Email / Mot de passe'),
                        Tab(text: "Via l'app mobile"),
                      ],
                    ),
                  ),
                  // Contenu des onglets
                  Expanded(
                    child: TabBarView(
                      controller: _tabCtrl,
                      children: [
                        _buildClassicLogin(),
                        _buildMobilePair(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Onglet 1 : Login classique ───────────────────────────────────────────────
  Widget _buildClassicLogin() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 52),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 40),
          const Text(
            'Connexion',
            style: TextStyle(
              color: Sp.t1,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Connectez-vous à votre serveur Askaria',
            style: TextStyle(color: Sp.t2, fontSize: 14),
          ),
          const SizedBox(height: 32),

          // Bannières
          if (_error != null) ...[
            _ErrorBanner(_error!),
            const SizedBox(height: 16),
          ],
          if (_serverOk != null) ...[
            _SuccessBanner(_serverOk!),
            const SizedBox(height: 16),
          ],

          // URL + Tester
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _TvTextField(
                  label: 'URL du serveur',
                  controller: _urlCtrl,
                  icon: Icons.dns_rounded,
                  keyboardType: TextInputType.url,
                  autofocus: true,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 60,
                child: _TvButton(
                  label: _testingServer ? '...' : 'Tester',
                  isLoading: _testingServer,
                  isCompact: true,
                  onPressed: _testServer,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _TvTextField(
            label: 'Email ou nom d\'utilisateur',
            controller: _emailCtrl,
            icon: Icons.person_outline_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 20),
          _TvTextField(
            label: 'Mot de passe',
            controller: _pwdCtrl,
            icon: Icons.lock_outline_rounded,
            obscure: true,
          ),
          const SizedBox(height: 36),
          _TvButton(
            label: 'Se connecter',
            isLoading: _loading,
            onPressed: _login,
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ── Onglet 2 : Via Mobile ────────────────────────────────────────────────────
  Widget _buildMobilePair() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 52),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Connexion via mobile',
            style: TextStyle(
              color: Sp.t1,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Dans votre app Askaria : Paramètres → Connecter la TV',
            style: TextStyle(color: Sp.t2, fontSize: 14),
          ),
          const SizedBox(height: 36),

          // Chargement
          if (_codeLoading)
            const Center(
              child: Column(
                children: [
                  CircularProgressIndicator(color: Sp.ac, strokeWidth: 2),
                  SizedBox(height: 16),
                  Text('Génération du code…', style: TextStyle(color: Sp.t2, fontSize: 15)),
                ],
              ),
            )

          // Succès
          else if (_pairSuccess)
            Center(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_circle_rounded,
                        size: 64, color: Colors.green),
                  ),
                  const SizedBox(height: 16),
                  const Text('Connexion réussie !',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            )

          // Erreur sans code
          else if (_pairError != null && _tvCode == null)
            Column(
              children: [
                _ErrorBanner(_pairError!),
                const SizedBox(height: 24),
                _TvButton(
                  label: 'Nouveau code',
                  isLoading: false,
                  onPressed: _generateCode,
                ),
              ],
            )

          // Code affiché
          else if (_tvCode != null)
            Column(
              children: [
                // Code en grand
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
                  decoration: BoxDecoration(
                    color: Sp.ac.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Sp.ac.withValues(alpha: 0.35), width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Sp.ac.withValues(alpha: 0.12),
                        blurRadius: 24,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Text(
                    _fmtCode(_tvCode!),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 68,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 14,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Polling indicator
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Sp.ac.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text('En attente de validation…',
                        style: TextStyle(color: Sp.t2, fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 12),

                // Countdown
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      color: _secondsLeft < 60 ? Colors.orange : Sp.t3,
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Expire dans ${_fmtTime(_secondsLeft)}',
                      style: TextStyle(
                        color: _secondsLeft < 60 ? Colors.orange : Sp.t3,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Barre de progression
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _secondsLeft / 300,
                    backgroundColor: Sp.surface2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _secondsLeft < 60 ? Colors.orange : Sp.ac,
                    ),
                    minHeight: 3,
                  ),
                ),
                const SizedBox(height: 24),

                _TvButton(
                  label: 'Nouveau code',
                  isLoading: false,
                  isCompact: true,
                  onPressed: _generateCode,
                ),
              ],
            )

          // État initial
          else
            Center(
              child: _TvButton(
                label: 'Générer un code',
                isLoading: false,
                onPressed: _generateCode,
              ),
            ),
        ],
      ),
    );
  }
}

// ── Bannières ─────────────────────────────────────────────────────────────────

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner(this.message);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: Colors.red.withValues(alpha: 0.1),
      border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        const Icon(Icons.error_outline_rounded, color: Colors.red, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: Colors.red, fontSize: 14),
          ),
        ),
      ],
    ),
  );
}

class _SuccessBanner extends StatelessWidget {
  final String message;
  const _SuccessBanner(this.message);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: Colors.green.withValues(alpha: 0.1),
      border: Border.all(color: Colors.green.withValues(alpha: 0.4)),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        const Icon(Icons.check_circle_outline_rounded, color: Colors.green, size: 20),
        const SizedBox(width: 10),
        Text(
          message,
          style: const TextStyle(color: Colors.green, fontSize: 14),
        ),
      ],
    ),
  );
}

// ── TextField TV ──────────────────────────────────────────────────────────────

class _TvTextField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final bool obscure;
  final TextInputType? keyboardType;
  final bool autofocus;

  const _TvTextField({
    required this.label,
    required this.controller,
    required this.icon,
    this.obscure = false,
    this.keyboardType,
    this.autofocus = false,
  });

  @override
  State<_TvTextField> createState() => _TvTextFieldState();
}

class _TvTextFieldState extends State<_TvTextField> {
  late FocusNode _node;

  @override
  void initState() {
    super.initState();
    _node = FocusNode();
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.select ||
             event.logicalKey == LogicalKeyboardKey.enter)) {
          _node.requestFocus();
          SystemChannels.textInput.invokeMethod('TextInput.show');
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: TextField(
        focusNode: _node,
        autofocus: widget.autofocus,
        controller: widget.controller,
        obscureText: widget.obscure,
        keyboardType: widget.keyboardType,
        textInputAction: TextInputAction.next,
        style: const TextStyle(fontSize: 17, color: Sp.t1),
        decoration: InputDecoration(
          labelText: widget.label,
          labelStyle: const TextStyle(color: Sp.t2, fontSize: 14),
          prefixIcon: Icon(widget.icon, color: Sp.t3, size: 20),
          filled: true,
          fillColor: Sp.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Sp.bd),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Sp.bd),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Sp.ac, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        ),
      ),
    );
  }
}

// ── Bouton TV ─────────────────────────────────────────────────────────────────

class _TvButton extends StatefulWidget {
  final String label;
  final bool isLoading;
  final VoidCallback onPressed;
  final bool isCompact;

  const _TvButton({
    required this.label,
    required this.isLoading,
    required this.onPressed,
    this.isCompact = false,
  });

  @override
  State<_TvButton> createState() => _TvButtonState();
}

class _TvButtonState extends State<_TvButton> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onFocusChange: (focus) => setState(() => _hasFocus = focus),
      onTap: widget.isLoading ? null : widget.onPressed,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: widget.isCompact ? 60 : 56,
        padding: widget.isCompact
            ? const EdgeInsets.symmetric(horizontal: 20)
            : EdgeInsets.zero,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: _hasFocus ? Colors.white : Sp.ac,
          boxShadow: [
            BoxShadow(
              color: Sp.ac.withValues(alpha: _hasFocus ? 0.5 : 0.25),
              blurRadius: _hasFocus ? 20 : 8,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: widget.isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Text(
                widget.label,
                style: TextStyle(
                  fontSize: widget.isCompact ? 15 : 17,
                  fontWeight: FontWeight.w700,
                  color: _hasFocus ? Sp.bg : Colors.white,
                ),
              ),
      ),
    );
  }
}
