// The dialog that says a stream cannot be watched here now, and where the
// player shows it (C-05). With DEVICE_LIMIT_SHOT_DIR set it also writes pictures:
//   DEVICE_LIMIT_SHOT_DIR=/tmp/shots flutter test test/screens/video_player/playback_refused_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/services/playback_initialization_types.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/dialogs.dart';
import 'package:pleya/utils/error_message_utils.dart';

import '../../test_helpers/golden.dart';

final _dir = Platform.environment['DEVICE_LIMIT_SHOT_DIR'];

/// Titles and buttons leave the family to the platform, which a test has not
/// got: the pictures would show blocks.
ThemeData _readable(ThemeData theme) {
  const inter = TextStyle(fontFamily: 'Inter');
  ButtonStyle? named(ButtonStyle? style) => style?.copyWith(
    textStyle: WidgetStatePropertyAll(inter.merge(style.textStyle?.resolve({})).copyWith(fontFamily: 'Inter')),
  );
  return theme.copyWith(
    dialogTheme: theme.dialogTheme.copyWith(
      titleTextStyle: inter.merge(theme.dialogTheme.titleTextStyle).copyWith(fontFamily: 'Inter'),
    ),
    filledButtonTheme: FilledButtonThemeData(style: named(theme.filledButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(style: named(theme.textButtonTheme.style)),
  );
}

/// `VideoPlayerScreenState` cannot be built in a widget test, so what the screen
/// connects is read from the source; the parts have behaviour tests of their own.
String _source(String part) => File('lib/screens/video_player/parts/$part.dart').readAsStringSync();

String _between(String source, String from, String to) {
  final start = source.indexOf(from);
  expect(start, isNonNegative, reason: '$from moved');
  final end = source.indexOf(to, start + from.length);
  expect(end, isNonNegative, reason: '$to moved');
  return source.substring(start, end);
}

/// What stands between the two, to compare whole: a condition or a call that
/// goes missing around it has to show as well.
String _inside(String source, String from, String to) => _between(source, from, to).substring(from.length).trim();

void main() {
  setUpAll(() async {
    if (_dir != null) await loadAppFontsForGoldens();
  });
  tearDown(() => LocaleSettings.setLocale(AppLocale.en));

  final boundary = GlobalKey();
  bool? answer;

  Future<void> open(
    WidgetTester tester, {
    bool canRetry = false,
    Size size = const Size(390, 844),
    int? limit = 2,
  }) async {
    answer = null;
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: TranslationProvider(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _dir == null ? monoTheme(dark: true) : _readable(monoTheme(dark: true)),
            home: Scaffold(
              backgroundColor: Colors.black,
              body: Builder(
                builder: (context) => TextButton(
                  autofocus: true,
                  onPressed: () async => answer = await showPlaybackRefusedDialog(
                    context,
                    title: canRetry ? t.notices.playbackStoppedTitle : t.messages.serverLimitTitle,
                    message: canRetry ? t.messages.streamLostBody : deviceLimitMessage(limit),
                    canRetry: canRetry,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('the dialog', () {
    testWidgets('the limit names the number and asks nothing', (tester) async {
      await open(tester, limit: 3);
      expect(find.textContaining('3 devices'), findsOneWidget);
      expect(find.text(t.common.retry), findsNothing);
      await tester.tap(find.text(t.common.close));
      await tester.pumpAndSettle();
      expect(answer, isFalse);
    });

    for (final (canRetry, expected) in [(false, false), (true, true)]) {
      testWidgets('a remote reaches the button at once and gets its focus back, retry $canRetry', (tester) async {
        await open(tester, canRetry: canRetry, size: const Size(960, 540));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(answer, expected);
        expect(find.byType(AlertDialog), findsNothing);
        expect(Focus.of(tester.element(find.text('open'))).hasPrimaryFocus, isTrue);
      });
    }

    testWidgets('a remote moves from trying again to closing', (tester) async {
      await open(tester, canRetry: true, size: const Size(960, 540));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(answer, isFalse);
    });

    testWidgets('Back closes it without trying again', (tester) async {
      await open(tester, canRetry: true);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(answer, isFalse);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('it fits a narrow phone with large text in every language', (tester) async {
      for (final locale in AppLocale.values) {
        await tester.runAsync(() => LocaleSettings.setLocale(locale));
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(tester, size: const Size(320, 568));
        expect(tester.takeException(), isNull, reason: locale.name);
        await tester.tap(find.text(t.common.close));
        await tester.pumpAndSettle();
      }
    });
  });

  test('every language has its own texts, names the number and no waiting time', () async {
    final english = await AppLocale.en.build();
    for (final locale in AppLocale.values) {
      final messages = (await locale.build()).messages;
      for (final limit in [1, 2, 5, 21]) {
        final text = messages.deviceLimitBody(n: limit);
        expect(RegExp(r'\d+').allMatches(text).map((m) => m[0]), ['$limit'], reason: '${locale.name}: $text');
        expect(text, isNot(contains('?')), reason: locale.name);
      }
      for (final text in [messages.deviceLimitBodyUnknown, messages.streamLostBody]) {
        expect(text, isNot(matches(RegExp(r'\d|\?'))), reason: locale.name);
      }
      if (locale == AppLocale.en) continue;
      expect(messages.deviceLimitBody(n: 2), isNot(english.messages.deviceLimitBody(n: 2)), reason: locale.name);
      expect(messages.deviceLimitBodyUnknown, isNot(english.messages.deviceLimitBodyUnknown), reason: locale.name);
      expect(messages.streamLostBody, isNot(english.messages.streamLostBody), reason: locale.name);
    }
  });

  test('Dutch and English say what Pleya Web says, in one, in more and without a number', () async {
    const nlEnd = 'Stop of sluit de speler op een ander toestel en probeer het opnieuw.';
    const enEnd = 'Stop or close the player on another device and try again.';
    final nl = (await AppLocale.nl.build()).messages;
    expect(
      nl.deviceLimitBody(n: 1),
      'Op deze server kan 1 toestel tegelijk kijken met dit account, en dat aantal is nu bereikt. $nlEnd',
    );
    expect(
      nl.deviceLimitBody(n: 2),
      'Op deze server kunnen 2 toestellen tegelijk kijken met dit account, en dat aantal is nu bereikt. $nlEnd',
    );
    expect(
      nl.deviceLimitBodyUnknown,
      'Op deze server kijken nu zoveel toestellen met dit account als is toegestaan. $nlEnd',
    );
    final en = (await AppLocale.en.build()).messages;
    expect(
      en.deviceLimitBody(n: 1),
      'This server lets 1 device watch at once with this account, and that number is reached. $enEnd',
    );
    expect(
      en.deviceLimitBody(n: 2),
      'This server lets 2 devices watch at once with this account, and that number is reached. $enEnd',
    );
    expect(
      en.deviceLimitBodyUnknown,
      'This server already has as many devices watching with this account as it allows. $enEnd',
    );
  });

  test('a failed switch of title says the same', () {
    expect(friendlyError(PlaybackDeviceLimitException(4)), deviceLimitMessage(4));
    expect(friendlyError(PlaybackDeviceLimitException(null)), t.messages.deviceLimitBodyUnknown);
  });

  group('the player', () {
    late final reload = _between(_source('episode_navigation'), 'Future<bool> _reloadMediaInPlace({', '\n  }\n}');

    test('a start that is refused shows the limit and leaves the player', () {
      expect(_source('playback_start'), contains('_showDeviceLimit(e)'));
      final body = _between(_source('errors'), 'Future<void> _showDeviceLimit(', '\n  }\n');
      expect(body.indexOf('_handleBackButton()'), greaterThan(body.indexOf('await showPlaybackRefusedDialog(')));
    });

    test('an answer the player did not take is given back on every way out of a reload', () {
      final resolved = reload.indexOf('unopened = playbackContext.result;');
      final taken = reload.indexOf('unopened = null;');
      expect(resolved, isNonNegative);
      expect(
        reload.substring(resolved).split('\n')[1].trim(),
        'if (!isCurrentReload()) return true;',
        reason: 'known before the first way out',
      );
      expect(taken, greaterThan(resolved));
      expect(reload.indexOf('_commitPlaybackSession(session);'), greaterThan(taken));
      final out = reload.indexOf('} finally {');
      expect(reload.indexOf('unopened?.release?.call();'), greaterThan(out));
    });

    test('a player that leaves before its answer arrives gives that back too', () {
      final dispose = _between(
        File('lib/screens/video_player_screen.dart').readAsStringSync(),
        '  void dispose() {',
        '\n  }\n',
      );
      expect(dispose, contains('_playbackDataFuture?.then((context) => context.result.release?.call()).ignore();'));
      expect(dispose, contains('_lostStream.dispose();'));
    });

    test('every way a lost stream shows itself asks for it', () {
      final services = _source('playback_services');
      expect(
        _inside(services, 'if (done && _stoppedBeforeTheEnd(currentPlayer)) {', '_errorSubscription ='),
        '''
        unawaited(
          _lostStream.stopped(() {
            // Someone may have sought back in the meantime.
            if (mounted && currentPlayer.state.completed) _onVideoCompleted(true);
          }),
        );
        return;
      }
      _onVideoCompleted(done);
    });
'''
            .trim(),
      );
      final playing = _between(services, 'void _onPlayingStateChanged(', '\n  }\n');
      expect(
        playing.indexOf('_lostStream.setPlaying(isPlaying)'),
        greaterThan(playing.indexOf('_mediaControlsSuspendedForTvBackground')),
        reason: 'a blocked start is not playing',
      );

      final errors = _source('errors');
      final failed = _between(errors, 'void _onPlayerError(', '\n  }\n');
      expect(
        failed.trimRight(),
        endsWith(
          '''
    unawaited(
      _lostStream.stopped(() {
        if (mounted && !_isExiting.value) _failPlayback(err);
      }),
    );
'''
              .trim(),
        ),
      );
      expect(_between(errors, 'void _onPlayerLog(', '\n  }\n'), contains('_lostStream.probe()'));

      final seek = _between(_source('seeking'), 'Future<void> _seekPlayback(', '\n  }\n');
      expect(
        seek.indexOf('_lostStream.seek(target)'),
        allOf(isNonNegative, lessThan(seek.indexOf('currentPlayer.seek('))),
      );
    });

    test('the player is watched from every commit, by what it plays now', () {
      final screen = File('lib/screens/video_player_screen.dart').readAsStringSync();
      expect(
        _inside(screen, 'LostStreamRecovery _lostStream = LostStreamRecovery(', '\n  );\n'),
        '''
    epoch: () => (_playbackGeneration, player),
    reopen: _reopenLostStream,
    giveUp: _askAboutLostStream,
    leave: () {
      if (mounted && !_isExiting.value) unawaited(_handleBackButton());
    },
'''
            .trim(),
      );
      expect(
        _inside(screen, 'void _commitPlaybackSession(PlaybackSession session) {', '_effectiveSelectedMediaIndex'),
        '''
    final previous = _playbackSession;
    _playbackSession = session;
    PlaybackSession.handOver(
      previous: previous,
      next: session,
      playerAlive: mounted,
      lostStream: _lostStream,
      playing: _playbackIntentShouldPlay,
    );
'''
            .trim(),
      );
    });

    test('trying again is what the retry button says, and nothing else', () {
      expect(
        _inside(_source('errors'), 'Future<bool> _askAboutLostStream(', '\n  }\n'),
        endsWith(
          '''
      canRetry: true,
    );
    if (retry) _playbackIntentShouldPlay = true;
    return retry;
'''
              .trim(),
        ),
      );
    });

    test('a reopen that fails after its new stream opened is told the usual way', () {
      expect(
        _inside(reload, "appLogger.e('Failed to reload media in-place during \$reason', error: e);", '    } finally {'),
        '''
      // Past the open the caller has its new stream, so the viewer hears of it
      // the usual way.
      if (onFailed != null && !didOpenReplacement) {
        onFailed(e);
      } else if (mounted) {
        showErrorSnackBar(context, friendlyError(e));
      }
'''
            .trim(),
      );
    });

    test('reopening keeps the place, the tracks and the pause, and tries once', () {
      final body = _between(_source('errors'), 'Future<LostStreamReopen> _reopenLostStream(', '\n  }\n');
      for (final kept in [
        'resumePosition: position',
        'preserveCurrentTrackSelection: true',
        'selectedAudioStreamId: _selectedAudioStreamId',
        'startPaused: !_playbackIntentShouldPlay && !currentPlayer.state.playing',
        'reopeningFailedReload: true',
      ]) {
        expect(body, contains(kept));
      }
      expect(reload, contains('final wtOwnsStart = startPaused || _watchTogetherOwnsPlaybackStart();'));
    });
  });

  group('pictures', () {
    for (final (name, size, canRetry) in [
      ('phone-limit', const Size(390, 844), false),
      ('phone-lost', const Size(390, 844), true),
      ('tablet-limit', const Size(1024, 768), false),
      ('mac-limit', const Size(1280, 800), false),
      ('tv-limit', const Size(960, 540), false),
      ('tv-lost', const Size(960, 540), true),
    ]) {
      testWidgets(name, (tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
        if (name.startsWith('tv')) {
          FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
          addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
        }
        await open(tester, size: size, canRetry: canRetry);
        await tester.runAsync(() async {
          final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('$_dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
        });
      }, skip: _dir == null);
    }
  });
}
