import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../core/services/api_service.dart';
import '../core/models/album.dart';
import '../core/models/song.dart';
import '../core/models/playlist.dart';
import '../core/providers/player_provider.dart';
import '../main.dart';

import 'widgets_tv.dart';
import 'settings_tv.dart';
import 'album_tv.dart';
import 'library_tv.dart';
import 'search_tv.dart';
import 'player_tv.dart';
import 'artists_tv.dart';
import 'favourites_tv.dart';
import 'genres_tv.dart';
import 'decades_tv.dart';
import 'history_tv.dart';
import 'stats_tv.dart';
import 'profile_tv.dart';
import 'playlist_tv.dart';

// ══════════════════════════════════════════════════════════════════════════════
// Sections de navigation (simplifiées Spotify-style)
// ══════════════════════════════════════════════════════════════════════════════
enum _TvSection {
  home,
  search,
  library,        // sous-section : albums, artistes, genres, playlists, favoris
  settings,
  // sous-sections de bibliothèque
  albums,
  artists,
  genres,
  decades,
  playlists,
  favourites,
  history,
}

// ══════════════════════════════════════════════════════════════════════════════
// HomeTvScreen — écran racine avec shell Spotify
// ══════════════════════════════════════════════════════════════════════════════
class HomeTvScreen extends StatefulWidget {
  const HomeTvScreen({super.key});
  @override
  State<HomeTvScreen> createState() => _HomeTvScreenState();
}

class _HomeTvScreenState extends State<HomeTvScreen> {
  _TvSection _section = _TvSection.home;
  final _rootFocus = FocusNode(debugLabel: 'HomeTvRoot');

  // Données home
  List<Album>    _recentAlbums    = [];
  List<Song>     _recentHistory   = [];
  List<Artist>   _topArtists      = [];
  List<Playlist> _recentPlaylists = [];
  List<Song>     _favourites      = [];
  String         _username        = '';
  bool _loadingHome = true;

  @override
  void dispose() {
    _rootFocus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadHomeData();
  }

  Future<void> _loadHomeData() async {
    setState(() => _loadingHome = true);
    final playerRef = context.read<PlayerProvider>();
    try {
      final api = SwingApiService();
      final results = await Future.wait([
        api.getAlbums(limit: 20),
        api.getArtists(limit: 12),
        api.getPlaylists(),
        api.getFavourites(),
        api.getMyProfile(),
      ]);
      if (mounted) {
        final profile = results[4] as Map<String, dynamic>;
        setState(() {
          _recentAlbums    = results[0] as List<Album>;
          _topArtists      = results[1] as List<Artist>;
          _recentPlaylists = results[2] as List<Playlist>;
          _favourites      = results[3] as List<Song>;
          _username        = (profile['username'] ?? profile['name'] ?? '').toString();
          _recentHistory   = playerRef.history.take(8).toList();
          _loadingHome     = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadingHome = false);
    }
  }

  Widget _buildContent() {
    switch (_section) {
      case _TvSection.home:
        return _HomeContent(
          recentAlbums:    _recentAlbums,
          topArtists:      _topArtists,
          recentPlaylists: _recentPlaylists,
          favourites:      _favourites,
          recentHistory:   _recentHistory,
          username:        _username,
          loading:         _loadingHome,
          onRefresh:       _loadHomeData,
          onGoSection:     (s) => setState(() => _section = s),
        );
      case _TvSection.search:     return const SearchTvScreen();
      case _TvSection.library:    return _LibraryHub(onGoSection: (s) => setState(() => _section = s));
      case _TvSection.albums:     return const AlbumsTvSection();
      case _TvSection.artists:    return const ArtistsTvSection();
      case _TvSection.genres:     return const GenresTvScreen();
      case _TvSection.decades:    return const DecadesTvScreen();
      case _TvSection.playlists:  return const LibraryTvScreen();
      case _TvSection.favourites: return const FavouritesTvSection();
      case _TvSection.history:    return const HistoryTvScreen();
      case _TvSection.settings:   return const SettingsTvScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Retour vers home ou vers library si sous-section
        if ([_TvSection.albums, _TvSection.artists, _TvSection.genres,
             _TvSection.decades, _TvSection.playlists, _TvSection.favourites,
             _TvSection.history].contains(_section)) {
          setState(() => _section = _TvSection.library);
        } else if (_section != _TvSection.home) {
          setState(() => _section = _TvSection.home);
        }
      },
      child: Scaffold(
        backgroundColor: Sp.bg,
        body: Focus(
          focusNode: _rootFocus,
          autofocus: true,
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            if (event.logicalKey == LogicalKeyboardKey.goBack ||
                event.logicalKey == LogicalKeyboardKey.escape  ||
                event.logicalKey == LogicalKeyboardKey.browserBack) {
              if ([_TvSection.albums, _TvSection.artists, _TvSection.genres,
                   _TvSection.decades, _TvSection.playlists, _TvSection.favourites,
                   _TvSection.history].contains(_section)) {
                setState(() => _section = _TvSection.library);
                return KeyEventResult.handled;
              } else if (_section != _TvSection.home) {
                setState(() => _section = _TvSection.home);
                return KeyEventResult.handled;
              }
            }
            return KeyEventResult.ignored;
          },
        child: Row(
          children: [
            // ── Sidebar Spotify-style (fixe 220px) ─────────────────────────
            _SpotifySidebar(
              current: _section,
              onSelect: (s) => setState(() => _section = s),
            ),
            // ── Zone contenu ────────────────────────────────────────────────
            Expanded(
              child: Column(
                children: [
                  Expanded(child: ClipRect(child: _buildContent())),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _SpotifySidebar — sidebar fixe 220px style Spotify
// ══════════════════════════════════════════════════════════════════════════════
class _SpotifySidebar extends StatelessWidget {
  final _TvSection current;
  final ValueChanged<_TvSection> onSelect;

  const _SpotifySidebar({required this.current, required this.onSelect});

  bool _isLibrarySection(_TvSection s) =>
      s == _TvSection.library || s == _TvSection.albums ||
      s == _TvSection.artists || s == _TvSection.genres ||
      s == _TvSection.decades || s == _TvSection.playlists ||
      s == _TvSection.favourites || s == _TvSection.history;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: Sp.surface,
        border: Border(right: BorderSide(color: Sp.bd)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Logo Askaria ────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Sp.ac,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Askaria',
                  style: TextStyle(
                    color: Sp.t1,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),

          // ── Navigation principale ───────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: [
                _SidebarNavItem(
                  icon: Icons.home_rounded,
                  label: 'Accueil',
                  active: current == _TvSection.home,
                  autoFocus: true,
                  onSelect: () => onSelect(_TvSection.home),
                ),
                _SidebarNavItem(
                  icon: Icons.search_rounded,
                  label: 'Recherche',
                  active: current == _TvSection.search,
                  onSelect: () => onSelect(_TvSection.search),
                ),
                _SidebarNavItem(
                  icon: Icons.library_music_rounded,
                  label: 'Bibliothèque',
                  active: _isLibrarySection(current),
                  onSelect: () => onSelect(_TvSection.library),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Divider(color: Sp.bd, height: 1),
          ),
          const SizedBox(height: 12),

          // ── Navigation secondaire ───────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: [
                _SidebarNavItem(
                  icon: Icons.settings_rounded,
                  label: 'Paramètres',
                  active: current == _TvSection.settings,
                  onSelect: () => onSelect(_TvSection.settings),
                ),
              ],
            ),
          ),

          const Spacer(),

          // ── Mini-player en bas de sidebar ───────────────────────────────
          const _SidebarMiniPlayer(),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// ── Item de navigation sidebar ─────────────────────────────────────────────────
class _SidebarNavItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool autoFocus;
  final VoidCallback onSelect;

  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onSelect,
    this.autoFocus = false,
  });

  @override
  State<_SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<_SidebarNavItem> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    final textColor = widget.active
        ? Colors.white
        : (_hasFocus ? Colors.white : Sp.t2);

    return Focus(
      autofocus: widget.autoFocus,
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, event) => handleDpadSelect(event, widget.onSelect),
      child: GestureDetector(
        onTap: widget.onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: widget.active
                ? Sp.ac.withValues(alpha: 0.12)
                : (_hasFocus ? Colors.white.withValues(alpha: 0.06) : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
            border: Border(
              left: BorderSide(
                color: widget.active ? Sp.ac : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 22,
                color: widget.active ? Sp.ac : textColor,
              ),
              const SizedBox(width: 14),
              Text(
                widget.label,
                style: TextStyle(
                  color: textColor,
                  fontSize: 15,
                  fontWeight: widget.active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Mini-player sidebar compact ────────────────────────────────────────────────
class _SidebarMiniPlayer extends StatefulWidget {
  const _SidebarMiniPlayer();
  @override
  State<_SidebarMiniPlayer> createState() => _SidebarMiniPlayerState();
}

class _SidebarMiniPlayerState extends State<_SidebarMiniPlayer> {
  bool _hasFocus = false;

  void _openPlayer() {
    Navigator.of(context).push(PageRouteBuilder(
      pageBuilder: (_, __, ___) => const PlayerTvScreen(),
      transitionsBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final song = player.currentSong;
    if (song == null) return const SizedBox.shrink();

    final artwork = '${SwingApiService().baseUrl}/img/thumbnail/${song.image ?? song.hash}';

    return Focus(
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, event) => handleDpadSelect(event, _openPlayer),
      child: GestureDetector(
        onTap: _openPlayer,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _hasFocus ? Sp.surface3 : Sp.surface2,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _hasFocus ? Colors.white : Colors.transparent,
              width: 2,
            ),
            boxShadow: _hasFocus
                ? [BoxShadow(color: Sp.ac.withValues(alpha: 0.25), blurRadius: 16)]
                : [],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: TvArtworkImage(url: artwork, size: 42),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Sp.t1,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          song.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Sp.t2, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.open_in_full_rounded,
                    color: _hasFocus ? Colors.white : Sp.t3,
                    size: 16,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Barre de progression
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: player.progress.clamp(0.0, 1.0),
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  valueColor: AlwaysStoppedAnimation<Color>(Sp.ac),
                  minHeight: 2,
                ),
              ),
              const SizedBox(height: 8),
              // Contrôles
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TvIconButton(
                    icon: Icons.skip_previous_rounded,
                    onTap: player.previous,
                    size: 18,
                    color: Sp.t2,
                  ),
                  TvPlayButton(
                    isPlaying: player.isPlaying,
                    onTap: player.playPause,
                    size: 34,
                  ),
                  TvIconButton(
                    icon: Icons.skip_next_rounded,
                    onTap: player.next,
                    size: 18,
                    color: Sp.t2,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _BottomMiniPlayer — barre de lecture fixe en bas du contenu
// ══════════════════════════════════════════════════════════════════════════════
class _BottomMiniPlayer extends StatefulWidget {
  const _BottomMiniPlayer();
  @override
  State<_BottomMiniPlayer> createState() => _BottomMiniPlayerState();
}

class _BottomMiniPlayerState extends State<_BottomMiniPlayer> {
  bool _hasFocus = false;

  void _openPlayer() {
    Navigator.of(context).push(PageRouteBuilder(
      pageBuilder: (_, __, ___) => const PlayerTvScreen(),
      transitionsBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final song = player.currentSong;
    if (song == null) return const SizedBox.shrink();

    final artwork = '${SwingApiService().baseUrl}/img/thumbnail/${song.image ?? song.hash}';

    return Focus(
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, event) => handleDpadSelect(event, _openPlayer),
      child: GestureDetector(
        onTap: _openPlayer,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 70,
          decoration: BoxDecoration(
            color: _hasFocus ? Sp.surface3 : Sp.surface2,
            border: Border(
              top: BorderSide(
                color: _hasFocus ? Colors.white.withValues(alpha: 0.25) : Sp.bd,
                width: _hasFocus ? 2 : 1,
              ),
            ),
            boxShadow: _hasFocus
                ? [BoxShadow(color: Sp.ac.withValues(alpha: 0.2), blurRadius: 20, offset: const Offset(0, -4))]
                : [],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                // Artwork
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TvArtworkImage(url: artwork, size: 46),
                ),
                const SizedBox(width: 14),
                // Titre + artiste
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Sp.t1,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Sp.t2, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                // Contrôles
                TvIconButton(icon: Icons.skip_previous_rounded, onTap: player.previous, size: 22),
                const SizedBox(width: 4),
                TvPlayButton(isPlaying: player.isPlaying, onTap: player.playPause, size: 38),
                const SizedBox(width: 4),
                TvIconButton(icon: Icons.skip_next_rounded, onTap: player.next, size: 22),
                const SizedBox(width: 20),
                // Barre de progression
                SizedBox(
                  width: 180,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: player.progress.clamp(0.0, 1.0),
                      backgroundColor: Colors.white.withValues(alpha: 0.1),
                      valueColor: AlwaysStoppedAnimation<Color>(Sp.ac),
                      minHeight: 3,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Icon(
                  Icons.keyboard_arrow_up_rounded,
                  color: _hasFocus ? Colors.white : Sp.t3,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _HomeContent — page d'accueil avec sections horizontales
// ══════════════════════════════════════════════════════════════════════════════
class _HomeContent extends StatelessWidget {
  final List<Album>    recentAlbums;
  final List<Artist>   topArtists;
  final List<Playlist> recentPlaylists;
  final List<Song>     favourites;
  final List<Song>     recentHistory;
  final bool loading;
  final VoidCallback onRefresh;
  final void Function(_TvSection) onGoSection;

  const _HomeContent({
    required this.recentAlbums,
    required this.topArtists,
    required this.recentPlaylists,
    required this.favourites,
    required this.recentHistory,
    required this.username,
    required this.loading,
    required this.onRefresh,
    required this.onGoSection,
  });

  final String username;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: Sp.ac, strokeWidth: 2),
            const SizedBox(height: 16),
            Text('Chargement...', style: TextStyle(color: Sp.t2, fontSize: 14)),
          ],
        ),
      );
    }

    final api = SwingApiService();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 32, 32, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── En-tête ──────────────────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: Text(
                  username.isEmpty ? 'Bonjour 👋' : 'Bonjour $username',
                  style: const TextStyle(
                    color: Sp.t1,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                  ),
                ),
              ),
              _RefreshBtn(onTap: onRefresh),
            ],
          ),
          const SizedBox(height: 32),

          // ── Récemment écouté (chips 2 colonnes) ─────────────────────────
          if (recentHistory.isNotEmpty) ...[
            const TvSectionHeader(title: 'Récemment écouté'),
            _RecentGrid(songs: recentHistory),
            const SizedBox(height: 40),
          ],

          // ── Albums ───────────────────────────────────────────────────────
          if (recentAlbums.isNotEmpty)
            TvHorizontalSection(
              title: 'Vos albums',
              onViewAll: () => onGoSection(_TvSection.albums),
              items: recentAlbums.take(10).map((album) {
                final url = '${api.baseUrl}/img/thumbnail/${album.image}';
                return TvCard(
                  imageUrl: url,
                  title: album.title,
                  subtitle: album.artist,
                  size: 160,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AlbumTvScreen(album: album)),
                  ),
                );
              }).toList(),
            ),

          // ── Artistes ─────────────────────────────────────────────────────
          if (topArtists.isNotEmpty)
            TvHorizontalSection(
              title: 'Artistes populaires',
              onViewAll: () => onGoSection(_TvSection.artists),
              items: topArtists.take(10).map((artist) {
                final url = '${api.baseUrl}/img/artist/small/${artist.hash}.webp';
                return TvCard(
                  imageUrl: url,
                  title: artist.name,
                  subtitle: '',
                  size: 140,
                  circular: true,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ArtistDetailTvScreen(artist: artist)),
                  ),
                );
              }).toList(),
            ),

          // ── Playlists + Favoris ───────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (recentPlaylists.isNotEmpty)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TvSectionHeader(
                        title: 'Playlists',
                        onViewAll: () => onGoSection(_TvSection.playlists),
                      ),
                      ...recentPlaylists.take(5).map((pl) => _PlaylistTile(playlist: pl)),
                    ],
                  ),
                ),
              if (recentPlaylists.isNotEmpty && favourites.isNotEmpty)
                const SizedBox(width: 28),
              if (favourites.isNotEmpty)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TvSectionHeader(
                        title: 'Favoris',
                        onViewAll: () => onGoSection(_TvSection.favourites),
                      ),
                      ...favourites.take(5).toList().asMap().entries.map((e) {
                        return _FavTile(song: e.value, queue: favourites, index: e.key);
                      }),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// ── Grille récemment écouté ────────────────────────────────────────────────────
class _RecentGrid extends StatelessWidget {
  final List<Song> songs;
  const _RecentGrid({required this.songs});

  @override
  Widget build(BuildContext context) {
    final items = songs.take(8).toList();
    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: items.asMap().entries.map((entry) {
        return SizedBox(
          width: (MediaQuery.of(context).size.width - 220 - 64 - 16) / 2,
          child: _RecentChip(song: entry.value, autoFocus: entry.key == 0),
        );
      }).toList(),
    );
  }
}

class _RecentChip extends StatefulWidget {
  final Song song;
  final bool autoFocus;
  const _RecentChip({required this.song, this.autoFocus = false});
  @override
  State<_RecentChip> createState() => _RecentChipState();
}

class _RecentChipState extends State<_RecentChip> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    final api = SwingApiService();
    final artwork = '${api.baseUrl}/img/thumbnail/${widget.song.image ?? widget.song.hash}';
    final player = context.read<PlayerProvider>();
    final isPlaying = context.watch<PlayerProvider>().currentSong?.hash == widget.song.hash;

    return Focus(
      autofocus: widget.autoFocus,
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, event) => handleDpadSelect(event, () => player.playSong(widget.song)),
      child: GestureDetector(
        onTap: () => player.playSong(widget.song),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: _hasFocus
                ? Sp.surface4
                : (isPlaying ? Sp.ac.withValues(alpha: 0.12) : Sp.surface2),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _hasFocus ? Colors.white : (isPlaying ? Sp.ac : Colors.transparent),
              width: 2,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(6)),
                child: TvArtworkImage(url: artwork, size: 52),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isPlaying ? Sp.ac : Sp.t1,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      widget.song.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Sp.t2, fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (isPlaying)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Icon(Icons.graphic_eq_rounded, color: Sp.ac, size: 16),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Tuile playlist ─────────────────────────────────────────────────────────────
class _PlaylistTile extends StatefulWidget {
  final Playlist playlist;
  const _PlaylistTile({required this.playlist});
  @override
  State<_PlaylistTile> createState() => _PlaylistTileState();
}

class _PlaylistTileState extends State<_PlaylistTile> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, event) => handleDpadSelect(event, () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PlaylistDetailTvScreen(playlist: widget.playlist)),
      )),
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PlaylistDetailTvScreen(playlist: widget.playlist)),
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: _hasFocus ? Sp.surface3 : Sp.surface2,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _hasFocus ? Colors.white : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Sp.ac.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.queue_music_rounded, color: Sp.ac, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Sp.t1, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${widget.playlist.trackCount} titres',
                      style: const TextStyle(color: Sp.t2, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: _hasFocus ? Colors.white : Sp.t3,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Tuile favori ───────────────────────────────────────────────────────────────
class _FavTile extends StatefulWidget {
  final Song song;
  final List<Song> queue;
  final int index;
  const _FavTile({required this.song, required this.queue, required this.index});
  @override
  State<_FavTile> createState() => _FavTileState();
}

class _FavTileState extends State<_FavTile> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    final player = context.read<PlayerProvider>();
    final isPlaying = context.watch<PlayerProvider>().currentSong?.hash == widget.song.hash;

    return Focus(
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, event) => handleDpadSelect(event,
          () => player.playSong(widget.song, queue: widget.queue, index: widget.index)),
      child: GestureDetector(
        onTap: () => player.playSong(widget.song, queue: widget.queue, index: widget.index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: _hasFocus ? Sp.surface3 : (isPlaying ? Sp.ac.withValues(alpha: 0.08) : Sp.surface2),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _hasFocus ? Colors.white : (isPlaying ? Sp.ac : Colors.transparent),
              width: 2,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: isPlaying
                    ? Icon(Icons.graphic_eq_rounded, color: Sp.ac, size: 18)
                    : Text(
                        '${widget.index + 1}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _hasFocus ? Colors.white : Sp.t3,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isPlaying ? Sp.ac : Sp.t1,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      widget.song.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Sp.t2, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Text(
                widget.song.formattedDuration,
                style: TextStyle(
                  color: _hasFocus ? Sp.t2 : Sp.t3,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Bouton refresh ─────────────────────────────────────────────────────────────
class _RefreshBtn extends StatefulWidget {
  final VoidCallback onTap;
  const _RefreshBtn({required this.onTap});
  @override
  State<_RefreshBtn> createState() => _RefreshBtnState();
}

class _RefreshBtnState extends State<_RefreshBtn> {
  bool _hasFocus = false;
  @override
  Widget build(BuildContext context) => Focus(
    onFocusChange: (f) => setState(() => _hasFocus = f),
    onKeyEvent: (_, event) => handleDpadSelect(event, widget.onTap),
    child: GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _hasFocus ? Sp.surface3 : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _hasFocus ? Colors.white : Sp.bd,
            width: 1.5,
          ),
        ),
        child: Icon(Icons.refresh_rounded,
            color: _hasFocus ? Colors.white : Sp.t2, size: 22),
      ),
    ),
  );
}

// ══════════════════════════════════════════════════════════════════════════════
// _LibraryHub — hub de la bibliothèque avec sous-sections
// ══════════════════════════════════════════════════════════════════════════════
class _LibraryHub extends StatelessWidget {
  final void Function(_TvSection) onGoSection;
  const _LibraryHub({required this.onGoSection});

  @override
  Widget build(BuildContext context) {
    final items = [
      (_TvSection.albums,     Icons.album_rounded,         'Albums',      'Votre discothèque'),
      (_TvSection.artists,    Icons.person_rounded,         'Artistes',    'Vos artistes favoris'),
      (_TvSection.genres,     Icons.category_rounded,       'Genres',      'Par genre musical'),
      (_TvSection.decades,    Icons.date_range_rounded,     'Décennies',   'Par époque'),
      (_TvSection.playlists,  Icons.queue_music_rounded,    'Playlists',   'Vos playlists'),
      (_TvSection.favourites, Icons.favorite_rounded,       'Favoris',     'Vos coups de cœur'),
      (_TvSection.history,    Icons.history_rounded,        'Historique',  'Récemment écouté'),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 32, 32, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bibliothèque',
            style: TextStyle(
              color: Sp.t1,
              fontSize: 32,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Explorez votre musique',
            style: TextStyle(color: Sp.t2, fontSize: 15),
          ),
          const SizedBox(height: 32),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: items.asMap().entries.map((entry) {
              final i = entry.key;
              final item = entry.value;
              return SizedBox(
                width: (MediaQuery.of(context).size.width - 220 - 64 - 32) / 3,
                child: _LibraryHubCard(
                  icon: item.$2,
                  title: item.$3,
                  subtitle: item.$4,
                  autoFocus: i == 0,
                  onTap: () => onGoSection(item.$1),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _LibraryHubCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool autoFocus;
  final VoidCallback onTap;
  const _LibraryHubCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.autoFocus = false,
  });
  @override
  State<_LibraryHubCard> createState() => _LibraryHubCardState();
}

class _LibraryHubCardState extends State<_LibraryHubCard>
    with SingleTickerProviderStateMixin {
  bool _hasFocus = false;
  late AnimationController _anim;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 150));
    _scale = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.autoFocus,
      onFocusChange: (f) {
        setState(() => _hasFocus = f);
        if (f) _anim.forward();
        else    _anim.reverse();
      },
      onKeyEvent: (_, event) => handleDpadSelect(event, widget.onTap),
      child: GestureDetector(
        onTap: widget.onTap,
        child: ScaleTransition(
          scale: _scale,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: _hasFocus ? Sp.surface3 : Sp.surface2,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _hasFocus ? Colors.white : Sp.bd,
                width: _hasFocus ? 2 : 1,
              ),
              boxShadow: _hasFocus
                  ? [BoxShadow(color: Sp.ac.withValues(alpha: 0.2), blurRadius: 16)]
                  : [],
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _hasFocus ? Sp.ac.withValues(alpha: 0.2) : Sp.surface3,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    widget.icon,
                    color: _hasFocus ? Sp.ac : Sp.t2,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          color: _hasFocus ? Colors.white : Sp.t1,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Sp.t2, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: _hasFocus ? Colors.white : Sp.t3,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// AlbumsTvSection — grille complète des albums
// ══════════════════════════════════════════════════════════════════════════════
class AlbumsTvSection extends StatefulWidget {
  const AlbumsTvSection({super.key});
  @override
  State<AlbumsTvSection> createState() => _AlbumsTvSectionState();
}

class _AlbumsTvSectionState extends State<AlbumsTvSection> {
  List<Album> _albums  = [];
  bool        _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await SwingApiService().getAlbums(limit: 200);
      if (mounted) setState(() { _albums = res; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = SwingApiService();
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TvSectionHeader(title: 'Albums'),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: Sp.ac, strokeWidth: 2))
                : _albums.isEmpty
                    ? Center(child: Text('Aucun album', style: TextStyle(color: Sp.t2, fontSize: 18)))
                    : GridView.builder(
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 20,
                          childAspectRatio: 0.75,
                        ),
                        itemCount: _albums.length,
                        itemBuilder: (ctx, i) {
                          final album = _albums[i];
                          final url = '${api.baseUrl}/img/thumbnail/${album.image}';
                          return TvCard(
                            imageUrl: url,
                            title: album.title,
                            subtitle: album.artist,
                            size: double.infinity as double,
                            autoFocus: i == 0,
                            onTap: () => Navigator.push(
                              ctx,
                              MaterialPageRoute(builder: (_) => AlbumTvScreen(album: album)),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
