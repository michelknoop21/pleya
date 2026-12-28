/// The mobile Home hero: a rounded, in-page billboard carousel over
/// `HomeHeroSharpPresentation.mobileFeatured`. iOS Unified 2026 fase 1,
/// `docs/ios-unified-2026-fase1-plan.md` stap 6.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../media/ids.dart';
import '../../media/media_item.dart';
import '../../media/media_item_types.dart';
import '../../media/unified/unified_media_group.dart';
import '../../services/unified_catalog/hero_text.dart';
import '../../i18n/strings.g.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/home_hero_layout.dart';
import '../../utils/media_image_helper.dart' show ImageType;
import '../../utils/provider_extensions.dart';
import '../home_hero_artwork.dart';
import '../tv/tv_unified_layout.dart';
import '../optimized_media_image.dart';
import 'mobile_hero_actions.dart';
import 'mobile_hero_indicator.dart';

/// How long one slide holds before the carousel auto-advances.
const Duration mobileHeroAutoAdvanceInterval = Duration(seconds: 8);

/// How long the segment indicator stays after a change by hand (hoofdstuk 9.6).
const Duration mobileHeroIndicatorHold = Duration(seconds: 2);

class MobileHeroCard extends StatefulWidget {
  final List<UnifiedMediaGroup> groups;
  final double width;
  final double height;
  final void Function(UnifiedMediaGroup group) onPlay;
  final void Function(UnifiedMediaGroup group) onSecondaryAction;

  /// The slide to open on, by group id: the iPad turns between this card and
  /// the billboard and keeps the slide. An id no longer in [groups] opens the
  /// first slide.
  final String? initialGroupId;

  final ValueChanged<String>? onActiveGroupChanged;

  /// Set where a slide can be an episode: the iPad's stand-in. Every slide on
  /// the iPhone is a film, where the rule has nothing to hide.
  final bool hideSpoilers;

  /// Where a hardware keyboard leaves this card. Null keeps the buttons plain.
  final MobileHeroKeyboardRoute? keyboardRoute;

  /// Crop each backdrop around its salient point (on-device Vision, iOS).
  /// Set by the iPhone Home only; the iPad's card keeps the plain crop.
  final bool focusCrop;

  const MobileHeroCard({
    super.key,
    required this.groups,
    required this.width,
    required this.height,
    required this.onPlay,
    required this.onSecondaryAction,
    this.initialGroupId,
    this.onActiveGroupChanged,
    this.hideSpoilers = false,
    this.keyboardRoute,
    this.focusCrop = false,
  });

  @override
  State<MobileHeroCard> createState() => MobileHeroCardState();
}

/// See [MobileHeroCard.keyboardRoute].
class MobileHeroKeyboardRoute {
  final VoidCallback? onNavigateUp;
  final VoidCallback? onNavigateDown;
  final VoidCallback? onBack;

  const MobileHeroKeyboardRoute({this.onNavigateUp, this.onNavigateDown, this.onBack});
}

class MobileHeroCardState extends State<MobileHeroCard> {
  late final PageController _controller;
  Timer? _timer;

  /// Hoofdstuk 9.6: the position shows while the viewer changes slides by hand
  /// and for [mobileHeroIndicatorHold] after. An automatic advance leaves it off.
  bool _showIndicator = false;
  Timer? _indicatorHold;

  void _revealIndicator() {
    _indicatorHold?.cancel();
    if (!_showIndicator) setState(() => _showIndicator = true);
  }

  void _holdIndicator() {
    _indicatorHold?.cancel();
    _indicatorHold = Timer(mobileHeroIndicatorHold, () {
      if (mounted) setState(() => _showIndicator = false);
    });
  }

  int _page = 0;
  ValueListenable<TickerModeData>? _tickerModeNotifier;

  /// One pair per slide: the PageView holds two slides at once during a swipe,
  /// and one node cannot sit on two buttons.
  final Map<int, (FocusNode play, FocusNode secondary)> _focusNodes = {};

  (FocusNode, FocusNode) _nodesFor(int page) => _focusNodes.putIfAbsent(
    page,
    () => (FocusNode(debugLabel: 'mobileHeroPlay$page'), FocusNode(debugLabel: 'mobileHeroSecondary$page')),
  );

  bool get hasFocus => _focusNodes.values.any((nodes) => nodes.$1.hasFocus || nodes.$2.hasFocus);

  /// Puts the keyboard on Afspelen of the slide on screen.
  bool focusPlay() {
    if (widget.groups.isEmpty) return false;
    _nodesFor(_page).$1.requestFocus();
    return true;
  }

  /// LEFT and RIGHT off the buttons. Finite like the billboard's, and the focus
  /// lands on the same button of the next slide.
  void _stepSlide(int delta, {required bool toSecondary}) {
    final next = _page + delta;
    if (next < 0 || next >= widget.groups.length) return;
    _revealIndicator();
    _controller.jumpToPage(next);
    _holdIndicator();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nodes = _nodesFor(next);
      (toSecondary ? nodes.$2 : nodes.$1).requestFocus();
    });
  }

  MobileHeroActionFocus? _actionFocus(int page) {
    final route = widget.keyboardRoute;
    if (route == null) return null;
    final (play, secondary) = _nodesFor(page);
    return MobileHeroActionFocus(
      playNode: play,
      secondaryNode: secondary,
      onNavigateUp: route.onNavigateUp,
      onNavigateDown: route.onNavigateDown,
      onBack: route.onBack,
      onPreviousSlide: () => _stepSlide(-1, toSecondary: false),
      onNextSlide: () => _stepSlide(1, toSecondary: true),
    );
  }

  @override
  void initState() {
    super.initState();
    final restored = widget.groups.indexWhere((group) => group.groupId == widget.initialGroupId);
    _page = restored < 0 ? 0 : restored;
    _controller = PageController(initialPage: _page);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The IndexedStack tab this card lives under wraps its offstage children
    // in TickerMode(enabled: false) — the same signal that already pauses
    // this screen's animations. Ride it for the carousel timer too, instead
    // of a second, TickerMode-unaware notion of "visible".
    final notifier = TickerMode.getValuesNotifier(context);
    if (!identical(notifier, _tickerModeNotifier)) {
      _tickerModeNotifier?.removeListener(_onTickerModeChanged);
      _tickerModeNotifier = notifier..addListener(_onTickerModeChanged);
    }
    _restartAutoAdvance();
  }

  @override
  void didUpdateWidget(covariant MobileHeroCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A group count that grows past 1 after the first build (the catalogue
    // arriving late) has nothing else that restarts the carousel — only
    // didChangeDependencies and a manual swipe do.
    if (widget.groups.length != oldWidget.groups.length) {
      _restartAutoAdvance();
    }
  }

  @override
  void dispose() {
    _tickerModeNotifier?.removeListener(_onTickerModeChanged);
    _timer?.cancel();
    _indicatorHold?.cancel();
    _controller.dispose();
    for (final nodes in _focusNodes.values) {
      nodes.$1.dispose();
      nodes.$2.dispose();
    }
    super.dispose();
  }

  void _onTickerModeChanged() {
    if (_tickerModeNotifier?.value.enabled == false) {
      _timer?.cancel();
    } else {
      _restartAutoAdvance();
    }
  }

  void _restartAutoAdvance() {
    _timer?.cancel();
    // Reduce Motion: hoofdstuk 9.6 — no unattended rotation. A single slide
    // has nothing to advance to either.
    if (widget.groups.length <= 1 || MediaQuery.disableAnimationsOf(context)) return;
    if (_tickerModeNotifier?.value.enabled == false) return;
    _timer = Timer.periodic(mobileHeroAutoAdvanceInterval, (_) => _advance());
  }

  void _advance() {
    // A slide must not roll away from under the keyboard's focus.
    if (!mounted || !_controller.hasClients || hasFocus) return;
    final next = (_page + 1) % widget.groups.length;
    _controller.animateToPage(next, duration: tokens(context).normal, curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.groups.isEmpty) return SizedBox(width: widget.width, height: widget.height);

    return AutomationNode(
      id: AutomationIds.discoverHero,
      role: 'hero',
      state: () => {'activeTitle': heroTitleFor(widget.groups[_page.clamp(0, widget.groups.length - 1)])},
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: NotificationListener<ScrollNotification>(
            // Any interaction with the carousel itself pauses it: a manual
            // swipe schedules a fresh 8s window from where the user left it,
            // rather than fighting an auto-advance mid-gesture.
            onNotification: (notification) {
              if (notification is ScrollStartNotification) {
                _timer?.cancel();
                // Only a finger carries drag details; the timer's own advance
                // does not.
                if (notification.dragDetails != null) _revealIndicator();
              } else if (notification is ScrollEndNotification) {
                _restartAutoAdvance();
                if (_showIndicator) _holdIndicator();
              }
              return false;
            },
            child: Stack(
              children: [
                PageView.builder(
                  controller: _controller,
                  itemCount: widget.groups.length,
                  onPageChanged: (index) {
                    setState(() => _page = index);
                    widget.onActiveGroupChanged?.call(widget.groups[index].groupId);
                  },
                  itemBuilder: (context, index) => _MobileHeroSlide(
                    group: widget.groups[index],
                    width: widget.width,
                    height: widget.height,
                    onPlay: () => widget.onPlay(widget.groups[index]),
                    onSecondaryAction: () => widget.onSecondaryAction(widget.groups[index]),
                    hideSpoilers: widget.hideSpoilers,
                    focusCrop: widget.focusCrop,
                    focus: _actionFocus(index),
                  ),
                ),
                if (widget.groups.length > 1)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 12,
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: MobileHeroIndicator(
                        count: widget.groups.length,
                        selectedIndex: _page,
                        isAdvancing: _showIndicator,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the dark scrim starts, as a share of the card, and how dense it ends.
const double _scrimStart = 0.4;
const double _scrimEndAlpha = 0.88;

/// The Dark scrim, painted from behind the text over the whole card.
///
/// It starts at [_scrimStart], or at the top of the text where that is higher,
/// so the whole title has it behind it (App 16, V30). Only where it starts
/// moves: its foot and how dense it ends stay, and it is nowhere lighter than
/// it was. How dense it should be behind the title is not drawn anywhere; on a
/// white picture the title still does not reach 4.5 to 1.
class _DarkScrimPainter extends CustomPainter {
  final Color color;
  final double cardHeight;

  const _DarkScrimPainter({required this.color, required this.cardHeight});

  /// The start as a share of the card, for a text column of [textHeight].
  static double startFor(double cardHeight, double textHeight) =>
      math.min(_scrimStart, 1 - textHeight / cardHeight).clamp(0.0, _scrimStart);

  @override
  void paint(Canvas canvas, Size size) {
    // The text sits at the foot of the card; the card runs on above it.
    final card = Rect.fromLTWH(0, size.height - cardHeight, size.width, cardHeight);
    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.transparent,
        color.withValues(alpha: _scrimEndAlpha),
      ],
      stops: [startFor(cardHeight, size.height), 1.0],
    ).createShader(card);
    canvas.drawRect(card, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_DarkScrimPainter old) => old.color != color || old.cardHeight != cardHeight;
}

/// The Light scrim, painted behind the text and tied to its height.
///
/// In Light the wash is white, so dark ink over a dark film needs it under
/// every line. Same floor as the tvOS billboard
/// ([TvHomeLayout.heroScrimReadingAlphasLight]), held flat until the dark scrim
/// is as dense and following that one from there: the scrim only does what the
/// text needs (VIS-0925-E).
class _LightScrimPainter extends CustomPainter {
  static double get _floor => TvHomeLayout.heroScrimReadingAlphasLight.first;

  final Color color;
  final double cardHeight;

  const _LightScrimPainter({required this.color, required this.cardHeight});

  /// The run-out above the text, at the dark scrim's slope.
  static double leadFor(double cardHeight) => cardHeight * (1 - _scrimStart) * _floor / _scrimEndAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final textTop = leadFor(cardHeight) / size.height;
    final meetsDark = 1 - cardHeight * (1 - _scrimStart) * (1 - _floor / _scrimEndAlpha) / size.height;
    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        color.withValues(alpha: 0),
        color.withValues(alpha: _floor),
        color.withValues(alpha: _floor),
        color.withValues(alpha: _scrimEndAlpha),
      ],
      stops: [0, textTop, math.max(textTop, meetsDark), 1],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_LightScrimPainter old) => old.color != color || old.cardHeight != cardHeight;
}

class _MobileHeroSlide extends StatelessWidget {
  final UnifiedMediaGroup group;
  final double width;
  final double height;
  final VoidCallback onPlay;
  final VoidCallback onSecondaryAction;
  final bool hideSpoilers;
  final bool focusCrop;
  final MobileHeroActionFocus? focus;

  const _MobileHeroSlide({
    required this.group,
    required this.width,
    required this.height,
    required this.onPlay,
    required this.onSecondaryAction,
    required this.hideSpoilers,
    required this.focusCrop,
    this.focus,
  });

  @override
  Widget build(BuildContext context) {
    final tk = tokens(context);
    final item = group.representativeSource.item;
    final client = context.tryGetMediaClientWithFallback(serverIdOrNull(item.serverId));
    final billboardArt = item.billboardArt(containerAspectRatio: width / height, narrowBoxIsFullWidth: true);
    final geometry = homeHeroArtGeometry(
      screenWidth: width,
      heroHeight: height,
      kind: billboardArt?.kind ?? BillboardArtKind.fallback,
      presentation: HomeHeroSharpPresentation.mobileFeatured,
    );
    final hasProgress = item.hasActiveProgress;
    final minutesLeft = hasProgress && item.durationMs != null && item.viewOffsetMs != null
        ? ((item.durationMs! - item.viewOffsetMs!) / 60000).round()
        : null;
    final metaLine = [heroMetaLineFor(group), ?item.contentRating].join(' · ');

    return Stack(
      fit: StackFit.expand,
      children: [
        if (billboardArt != null)
          HomeHeroArtwork(client: client, art: billboardArt, geometry: geometry, focusCrop: focusCrop)
        else
          ColoredBox(color: tokens(context).surfaceElevated),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: CustomPaint(
            // Both scrims are painted from here, because both follow the text.
            painter: tk.isLight
                ? _LightScrimPainter(color: tk.artworkScrim, cardHeight: height)
                : _DarkScrimPainter(color: tk.artworkScrim, cardHeight: height),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, tk.isLight ? _LightScrimPainter.leadFor(height) : 0, 16, 44),
              child: Column(
                crossAxisAlignment: .start,
                mainAxisSize: .min,
                children: [
                  if (item.clearLogoPath != null)
                    SizedBox(
                      height: 44,
                      child: OptimizedMediaImage(
                        client: client,
                        imagePath: item.clearLogoPath,
                        imageType: ImageType.logo,
                        fit: BoxFit.contain,
                        alignment: Alignment.bottomLeft,
                      ),
                    )
                  else
                    Text(
                      heroTitleFor(group),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.headlineSmall?.copyWith(color: tk.onArtwork, fontWeight: FontWeight.bold),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          metaLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tk.onArtworkInk(dark: 0.7, light: 0.92),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (group.watchState.isWatched && !group.watchState.hasActiveProgress)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            '✓ ${t.discover.watched}',
                            style: TextStyle(color: tk.onArtwork, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                    ],
                  ),
                  if (item.summary != null &&
                      item.summary!.isNotEmpty &&
                      !(hideSpoilers && item.shouldHideSpoiler)) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.summary!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: tk.onArtworkInk(dark: 0.7, light: 0.84), fontSize: 13, height: 1.3),
                    ),
                  ],
                  const SizedBox(height: 12),
                  MobileHeroActions(
                    hasProgress: hasProgress,
                    minutesLeft: minutesLeft,
                    onPlay: onPlay,
                    onSecondary: onSecondaryAction,
                    focus: focus,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
