import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../main.dart';
import '../core/services/api_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Helpers D-Pad (télécommande TV)
// ─────────────────────────────────────────────────────────────────────────────
KeyEventResult handleDpadSelect(KeyEvent event, VoidCallback onTap) {
  if (event is KeyDownEvent &&
      (event.logicalKey == LogicalKeyboardKey.select ||
       event.logicalKey == LogicalKeyboardKey.enter  ||
       event.logicalKey == LogicalKeyboardKey.numpadEnter ||
       event.logicalKey == LogicalKeyboardKey.space ||
       event.logicalKey == LogicalKeyboardKey.gameButtonA ||
       event.logicalKey == LogicalKeyboardKey.gameButton1 ||
       event.logicalKey == LogicalKeyboardKey.mediaPlayPause)) {
    onTap();
    return KeyEventResult.handled;
  }
  return KeyEventResult.ignored;
}

bool isArrowKey(KeyEvent e) =>
    e.logicalKey == LogicalKeyboardKey.arrowLeft  ||
    e.logicalKey == LogicalKeyboardKey.arrowRight ||
    e.logicalKey == LogicalKeyboardKey.arrowUp    ||
    e.logicalKey == LogicalKeyboardKey.arrowDown;

// ─────────────────────────────────────────────────────────────────────────────
// TvFocusCard — carte générique focusable D-Pad (style Askaria TV)
// ─────────────────────────────────────────────────────────────────────────────
class TvFocusCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final bool autoFocus;
  final FocusNode? focusNode;

  const TvFocusCard({
    super.key,
    required this.child,
    required this.onTap,
    this.width,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    this.autoFocus = false,
    this.focusNode,
  });

  @override
  State<TvFocusCard> createState() => _TvFocusCardState();
}

class _TvFocusCardState extends State<TvFocusCard>
    with SingleTickerProviderStateMixin {
  bool _hasFocus = false;
  late AnimationController _anim;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    );
    _scale = Tween<double>(begin: 1.0, end: 1.06).animate(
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
      focusNode: widget.focusNode,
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
            duration: const Duration(milliseconds: 160),
            width:  widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius,
              border: Border.all(
                color: _hasFocus ? Colors.white : Colors.transparent,
                width: 2.5,
              ),
              boxShadow: _hasFocus
                  ? [
                      BoxShadow(
                        color: Sp.ac.withValues(alpha: 0.35),
                        blurRadius: 18,
                        spreadRadius: 1,
                      ),
                    ]
                  : [],
            ),
            child: ClipRRect(
              borderRadius: widget.borderRadius,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TvCard — carte média style Spotify TV
// ─────────────────────────────────────────────────────────────────────────────
class TvCard extends StatelessWidget {
  final String imageUrl;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final double size;
  final bool autoFocus;
  final bool circular;
  final FocusNode? focusNode;

  const TvCard({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.size = 160,
    this.autoFocus = false,
    this.circular = false,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(circular ? size / 2 : 8);
    return TvFocusCard(
      onTap: onTap,
      autoFocus: autoFocus,
      focusNode: focusNode,
      borderRadius: BorderRadius.circular(circular ? size / 2 + 2 : 10),
      child: SizedBox(
        width: size,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: Sp.surface3,
                borderRadius: radius,
              ),
              clipBehavior: Clip.antiAlias,
              child: TvArtworkImage(url: imageUrl, size: size),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Sp.t1,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Sp.t2, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TvSectionHeader — titre de section avec bouton "Tout voir"
// ─────────────────────────────────────────────────────────────────────────────
class TvSectionHeader extends StatefulWidget {
  final String title;
  final VoidCallback? onViewAll;
  // backward-compat alias
  final VoidCallback? onSeeAll;

  const TvSectionHeader({
    super.key,
    required this.title,
    this.onViewAll,
    this.onSeeAll,
  });

  @override
  State<TvSectionHeader> createState() => _TvSectionHeaderState();
}

class _TvSectionHeaderState extends State<TvSectionHeader> {
  bool _hasFocus = false;

  VoidCallback? get _action => widget.onViewAll ?? widget.onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            widget.title,
            style: const TextStyle(
              color: Sp.t1,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          if (_action != null)
            Focus(
              onFocusChange: (f) => setState(() => _hasFocus = f),
              onKeyEvent: (_, e) => handleDpadSelect(e, _action!),
              child: GestureDetector(
                onTap: _action,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: _hasFocus ? Colors.white.withValues(alpha: 0.12) : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _hasFocus ? Colors.white : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    'Tout voir',
                    style: TextStyle(
                      color: _hasFocus ? Colors.white : Sp.t2,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TvHorizontalSection — row scrollable de cards
// ─────────────────────────────────────────────────────────────────────────────
class TvHorizontalSection extends StatelessWidget {
  final String title;
  final List<Widget> items;
  final VoidCallback? onViewAll;

  const TvHorizontalSection({
    super.key,
    required this.title,
    required this.items,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TvSectionHeader(title: title, onViewAll: onViewAll),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: items
                .map((w) => Padding(
                      padding: const EdgeInsets.only(right: 20),
                      child: w,
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }
}

// backward-compat alias for TvHorizontalList
class TvHorizontalList extends StatelessWidget {
  final double height;
  final int itemCount;
  final Widget Function(BuildContext, int) itemBuilder;

  const TvHorizontalList({
    super.key,
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(width: 16),
        itemBuilder: itemBuilder,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TvArtworkImage — image artwork avec fallback
// ─────────────────────────────────────────────────────────────────────────────
class TvArtworkImage extends StatelessWidget {
  final String url;
  final double size;
  final BorderRadius? borderRadius;
  // backward-compat param (ignored — fallback is always music_note_rounded)
  final IconData? fallbackIcon;

  const TvArtworkImage({
    super.key,
    required this.url,
    required this.size,
    this.borderRadius,
    this.fallbackIcon,
  });

  @override
  Widget build(BuildContext context) {
    final api = SwingApiService();
    Widget img = CachedNetworkImage(
      imageUrl: url,
      httpHeaders: api.authHeaders,
      width: size,
      height: size,
      fit: BoxFit.cover,
      memCacheWidth: (size * 2).round(),
      memCacheHeight: (size * 2).round(),
      placeholder: (_, __) => _Shimmer(width: size, height: size),
      errorWidget: (_, __, ___) => Container(
        width: size,
        height: size,
        color: Sp.surface3,
        child: Icon(
          fallbackIcon ?? Icons.music_note_rounded,
          color: Sp.t3,
          size: size * 0.4,
        ),
      ),
    );

    if (borderRadius != null) {
      img = ClipRRect(borderRadius: borderRadius!, child: img);
    }
    return img;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TvShimmer — skeleton loader animé
// ─────────────────────────────────────────────────────────────────────────────
class _Shimmer extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius? borderRadius;
  const _Shimmer({required this.width, required this.height, this.borderRadius});

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _anim = Tween<double>(begin: -1.5, end: 1.5).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          gradient: LinearGradient(
            begin: Alignment(_anim.value - 1, 0),
            end: Alignment(_anim.value + 1, 0),
            colors: const [Sp.surface2, Sp.surface3, Sp.surface2],
          ),
        ),
      ),
    );
  }
}

class TvShimmerCard extends StatelessWidget {
  final double size;
  final bool circular;
  const TvShimmerCard({super.key, this.size = 160, this.circular = false});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(circular ? size / 2 : 8),
            child: _Shimmer(width: size, height: size),
          ),
          const SizedBox(height: 10),
          _Shimmer(width: size * 0.75, height: 14, borderRadius: BorderRadius.circular(4)),
          const SizedBox(height: 6),
          _Shimmer(width: size * 0.5, height: 11, borderRadius: BorderRadius.circular(4)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TvListTile — item de liste focusable (supporte ancienne et nouvelle interface)
// ─────────────────────────────────────────────────────────────────────────────
class TvListTile extends StatefulWidget {
  final String imageUrl;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;
  final bool autoFocus;
  final FocusNode? focusNode;
  // backward-compat params
  final Widget? leading;
  final bool? isActive;

  const TvListTile({
    super.key,
    this.imageUrl = '',
    required this.title,
    this.subtitle = '',
    required this.onTap,
    this.trailing,
    this.autoFocus = false,
    this.focusNode,
    this.leading,
    this.isActive,
  });

  @override
  State<TvListTile> createState() => _TvListTileState();
}

class _TvListTileState extends State<TvListTile> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.isActive == true;
    return Focus(
      autofocus: widget.autoFocus,
      focusNode: widget.focusNode,
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, e) => handleDpadSelect(e, widget.onTap),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: _hasFocus
                ? Sp.surface3
                : (active ? Sp.ac.withValues(alpha: 0.08) : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _hasFocus ? Colors.white : (active ? Sp.ac : Colors.transparent),
              width: 2,
            ),
          ),
          child: Row(
            children: [
              // Leading widget ou artwork
              if (widget.leading != null)
                widget.leading!
              else if (widget.imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TvArtworkImage(url: widget.imageUrl, size: 52),
                ),
              const SizedBox(width: 14),
              // Texte
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: (_hasFocus || active) ? Colors.white : Sp.t1,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (widget.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        widget.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Sp.t2, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.trailing != null) ...[
                const SizedBox(width: 12),
                widget.trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TvIconButton — bouton icône focusable
// ─────────────────────────────────────────────────────────────────────────────
class TvIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final bool accent;
  final bool autoFocus;
  final Color? color;
  final FocusNode? focusNode;

  const TvIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 24,
    this.accent = false,
    this.autoFocus = false,
    this.color,
    this.focusNode,
  });

  @override
  State<TvIconButton> createState() => _TvIconButtonState();
}

class _TvIconButtonState extends State<TvIconButton> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    final iconColor = _hasFocus
        ? Colors.white
        : (widget.color ?? (widget.accent ? Sp.ac : Sp.t2));

    return Focus(
      autofocus: widget.autoFocus,
      focusNode: widget.focusNode,
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, e) => handleDpadSelect(e, widget.onTap),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _hasFocus ? Sp.surface3 : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: _hasFocus ? Colors.white : Colors.transparent,
              width: 2,
            ),
          ),
          child: Icon(widget.icon, size: widget.size, color: iconColor),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TvPlayButton — gros bouton play focusable
// ─────────────────────────────────────────────────────────────────────────────
class TvPlayButton extends StatefulWidget {
  final bool isPlaying;
  final VoidCallback onTap;
  final double size;

  const TvPlayButton({
    super.key,
    required this.isPlaying,
    required this.onTap,
    this.size = 56,
  });

  @override
  State<TvPlayButton> createState() => _TvPlayButtonState();
}

class _TvPlayButtonState extends State<TvPlayButton> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, e) => handleDpadSelect(e, widget.onTap),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: _hasFocus ? Colors.white : Sp.ac,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Sp.ac.withValues(alpha: _hasFocus ? 0.6 : 0.3),
                blurRadius: _hasFocus ? 24 : 12,
              ),
            ],
          ),
          child: Icon(
            widget.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
            color: _hasFocus ? Sp.bg : Colors.white,
            size: widget.size * 0.5,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ── Stubs de compatibilité (anciens widgets) ─────────────────────────────────
// ─────────────────────────────────────────────────────────────────────────────

/// TvPage — wrapper de page TV (stub)
class TvPage extends StatelessWidget {
  final Widget child;
  const TvPage({super.key, required this.child});
  @override
  Widget build(BuildContext context) => child;
}

/// TvButton — bouton simple Askaria (pour settings, stats, profile)
class TvButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final bool outlined;
  final IconData? icon;
  final bool danger;
  final bool loading;
  final bool autoFocus;

  const TvButton({
    super.key,
    required this.label,
    required this.onTap,
    this.outlined = false,
    this.icon,
    this.danger = false,
    this.loading = false,
    this.autoFocus = false,
  });
  @override
  State<TvButton> createState() => _TvButtonCompatState();
}

class _TvButtonCompatState extends State<TvButton> {
  bool _hasFocus = false;
  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.autoFocus,
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, event) => handleDpadSelect(event, widget.onTap),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            color: widget.danger
                ? (_hasFocus ? Colors.red : Colors.transparent)
                : (widget.outlined
                    ? (_hasFocus ? Sp.surface3 : Colors.transparent)
                    : (_hasFocus ? Colors.white : Sp.ac)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.danger
                  ? (_hasFocus ? Colors.white : Colors.red.withValues(alpha: 0.5))
                  : (widget.outlined ? (_hasFocus ? Colors.white : Sp.bd2) : Colors.transparent),
              width: 2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.loading) ...[
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                ),
                const SizedBox(width: 10),
              ] else if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  size: 18,
                  color: widget.danger
                      ? (_hasFocus ? Colors.white : Colors.red)
                      : (widget.outlined
                          ? (_hasFocus ? Colors.white : Sp.t2)
                          : (_hasFocus ? Sp.bg : Colors.white)),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  color: widget.danger
                      ? (_hasFocus ? Colors.white : Colors.red)
                      : (widget.outlined
                          ? (_hasFocus ? Colors.white : Sp.t2)
                          : (_hasFocus ? Sp.bg : Colors.white)),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// TvSwitch — toggle switch Askaria
class TvSwitch extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const TvSwitch({super.key, required this.value, required this.onChanged});
  @override
  State<TvSwitch> createState() => _TvSwitchState();
}

class _TvSwitchState extends State<TvSwitch> {
  bool _hasFocus = false;
  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (f) => setState(() => _hasFocus = f),
      onKeyEvent: (_, event) => handleDpadSelect(event, () => widget.onChanged(!widget.value)),
      child: GestureDetector(
        onTap: () => widget.onChanged(!widget.value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 52,
          height: 28,
          decoration: BoxDecoration(
            color: widget.value ? Sp.ac : Sp.surface4,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _hasFocus ? Colors.white : Colors.transparent,
              width: 2,
            ),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 200),
            alignment: widget.value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            ),
          ),
        ),
      ),
    );
  }
}
