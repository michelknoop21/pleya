import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/mpv/mpv.dart';
import 'package:pleya/services/ambient_lighting_service.dart';
import 'package:pleya/services/video_filter_manager.dart';
import 'package:pleya/widgets/video_controls/player_chrome_controller.dart';

void main() {
  test('ambient restoration started during title restore cannot overwrite the incoming framing', () async {
    final player = _RecordingPlayer();
    final disableGate = Completer<void>();
    final titleApplied = Completer<void>();
    final ambient = _FakeAmbientLightingService(player)
      ..fakeEnabled = true
      ..disableGate = disableGate.future;
    final manager = VideoFilterManager(player: player)..ambientLightingService = ambient;
    addTearDown(manager.dispose);
    final titleRestore = manager.restoreDisplaySettings(boxFitMode: 2, zoomScale: 1.4);
    final ambientRestore = manager.runAmbientRestore(() async {
      await titleApplied.future;
      manager.resetToContain();
      ambient.fakeEnabled = true;
    });
    disableGate.complete();
    await titleRestore;
    titleApplied.complete();
    await ambientRestore;
    expect(manager.boxFitMode, 2);
    expect(manager.zoomScale, 1.4);
    expect(ambient.isEnabled, isFalse);
    await manager.updateVideoFilter();
  });

  test('incoming title restoration waits for an in-flight PiP ambient restore', () async {
    final player = _RecordingPlayer();
    final ambient = _FakeAmbientLightingService(player);
    final manager = VideoFilterManager(player: player)..ambientLightingService = ambient;
    addTearDown(manager.dispose);
    final gate = Completer<void>();
    final ambientRestore = manager.runAmbientRestore(() async {
      await gate.future;
      manager.resetToContain();
      ambient.fakeEnabled = true;
    });
    final titleRestore = manager.restoreDisplaySettings(boxFitMode: 2, zoomScale: 1.4);
    gate.complete();
    await Future.wait([ambientRestore, titleRestore]);
    expect(manager.boxFitMode, 2);
    expect(manager.zoomScale, 1.4);
    expect(ambient.isEnabled, isFalse);
    await manager.updateVideoFilter();
  });

  test('restoring a cropped title disables ambient lighting on the reused player', () async {
    final player = _RecordingPlayer();
    final ambient = _FakeAmbientLightingService(player)..fakeEnabled = true;
    final manager = VideoFilterManager(player: player)..ambientLightingService = ambient;
    addTearDown(manager.dispose);
    await manager.restoreDisplaySettings(boxFitMode: 2, zoomScale: 1.25);
    await manager.updateVideoFilter();
    expect(ambient.isEnabled, isFalse);
    expect(manager.boxFitMode, 2);
    expect(manager.zoomScale, 1.25);
    expect(player.writes.where((write) => write.key == 'video-aspect-override'), isNotEmpty);
  });

  test('restoring another title in PiP waits until PiP exits', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player, initialBoxFitMode: 1, initialZoomScale: 1.2);
    addTearDown(manager.dispose);
    manager.enterPipMode();
    manager.enterPipMode();
    await manager.restoreDisplaySettings(boxFitMode: 2, zoomScale: 1.5);
    expect(manager.boxFitMode, 0);
    expect(manager.zoomScale, 1.0);
    manager.exitPipMode();
    expect(manager.boxFitMode, 2);
    expect(manager.zoomScale, 1.5);
    await manager.updateVideoFilter();
  });

  test('restores fit and zoom without persisting temporary changes', () async {
    final player = _RecordingPlayer();
    final changes = <({int boxFitMode, double zoomScale})>[];
    final manager = VideoFilterManager(
      player: player,
      initialBoxFitMode: 2,
      initialZoomScale: 1.37,
      onDisplaySettingsChanged: (mode, zoom) => changes.add((boxFitMode: mode, zoomScale: zoom)),
    );
    addTearDown(manager.dispose);
    await manager.updateVideoFilter();
    expect(player.zoomCalls, [1.37]);
    expect(changes, isEmpty);

    manager.enterPipMode();
    manager.exitPipMode();
    expect(manager.boxFitMode, 2);
    expect(manager.zoomScale, 1.37);
    expect(changes, isEmpty);

    manager.resetToContain();
    await manager.restoreDisplaySettings(boxFitMode: 1, zoomScale: 1.23);
    expect(changes, isEmpty);
    manager.setZoomScale(1.345);
    manager.setBoxFitMode(2);
    manager.resetZoom();
    expect(changes, [
      (boxFitMode: 1, zoomScale: 1.35),
      (boxFitMode: 2, zoomScale: 1.35),
      (boxFitMode: 2, zoomScale: 1.0),
    ]);
    await manager.updateVideoFilter();
  });

  test('zoom scale snaps to whole percentages', () {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player);
    addTearDown(manager.dispose);

    expect(manager.setZoomScale(1.234), 1.23);
    expect(manager.zoomScale, 1.23);

    expect(manager.adjustZoom(VideoFilterManager.zoomStep), 1.24);
    expect(manager.zoomScale, 1.24);
  });

  test('zoom scale snaps near 100 percent to exact default', () {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player);
    addTearDown(manager.dispose);

    manager.setZoomScale(1.5);

    expect(manager.setZoomScale(1.00008), 1.0);
    expect(manager.zoomScale, 1.0);
    expect(manager.resetZoom(), 1.0);
  });

  test('video zoom property is exact zero at normalized default', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player);
    addTearDown(manager.dispose);

    expect(VideoFilterManager.videoZoomPropertyForScale(1.00008), 0.0);

    manager.setZoomScale(1.00008);
    await Future<void>.delayed(Duration.zero);
    player.writes.clear();

    await manager.updateVideoFilter();

    final zoomWrites = player.writes.where((write) => write.key == 'video-zoom').toList();
    expect(zoomWrites, isNotEmpty);
    expect(zoomWrites.last.value, '0.0');
  });

  test('stretch mode applies the initial player size before a resize event', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player, initialBoxFitMode: 2, initialPlayerSize: const Size(1920, 1080));
    addTearDown(manager.dispose);

    await manager.updateVideoFilter();

    final aspectWrites = player.writes.where((write) => write.key == 'video-aspect-override').toList();
    expect(aspectWrites, isNotEmpty);
    expect(double.parse(aspectWrites.last.value), closeTo(16 / 9, 0.0001));
  });

  test('cover-mode zoom change writes only video-zoom', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player, initialBoxFitMode: 1);
    addTearDown(manager.dispose);

    await manager.updateVideoFilter();
    player.clearRecords();

    manager.setZoomScale(1.5);
    await Future<void>.delayed(Duration.zero);

    expect(player.boxFitCalls, isEmpty);
    expect(player.zoomCalls, [1.5]);
    expect(player.writes, hasLength(1));
    expect(player.writes.single.key, 'video-zoom');
    expect(player.writes.single.value, VideoFilterManager.videoZoomPropertyForScale(1.5).toString());
  });

  test('repeated run with unchanged state writes nothing', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player);
    addTearDown(manager.dispose);

    await manager.updateVideoFilter();
    player.clearRecords();

    await manager.updateVideoFilter();

    expect(player.writes, isEmpty);
    expect(player.boxFitCalls, isEmpty);
    expect(player.zoomCalls, isEmpty);
  });

  test('concurrent calls coalesce into one trailing re-run', () async {
    final player = _SlowRecordingPlayer();
    final manager = VideoFilterManager(player: player);
    addTearDown(manager.dispose);

    final first = manager.updateVideoFilter();
    manager.setZoomScale(0.8);
    await first;

    final zoomWrites = player.writes.where((write) => write.key == 'video-zoom').toList();
    expect(zoomWrites, hasLength(2));
    expect(zoomWrites.last.value, VideoFilterManager.videoZoomPropertyForScale(0.8).toString());
    expect(player.writes.where((write) => write.key == 'panscan'), hasLength(1));
    expect(player.writes.where((write) => write.key == 'sub-ass-force-margins'), hasLength(1));
    expect(player.zoomCalls, [1.0, 0.8]);
  });

  test('cover and zoom keep ASS subtitle size tied to the window', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player);
    addTearDown(manager.dispose);
    String? last() => player.writes.lastWhere((w) => w.key == 'sub-ass-scale-with-window').value;

    await manager.updateVideoFilter();
    expect(last(), 'no');
    manager.setBoxFitMode(1);
    await manager.updateVideoFilter();
    expect(last(), 'yes');
    manager.setBoxFitMode(0);
    manager.setZoomScale(1.5);
    await manager.updateVideoFilter();
    expect(last(), 'yes');
    manager.setZoomScale(1.0);
    await manager.updateVideoFilter();
    expect(last(), 'no');
  });

  test('layer zoom compensates subtitle size and position but leaves ASS margins alone', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(
      player: player,
      subtitleBasePosition: () => 100,
      useLayerScaleCompensation: true,
    );
    addTearDown(manager.dispose);
    manager.setSubtitleLift(0.20);
    await manager.updateVideoFilter();
    expect(player.writes.where((write) => write.key == 'sub-pos').single.value, '80');
    player.clearRecords();

    final seen = <String>[];
    for (final scale in [0.75, 1.5, 1.0]) {
      manager.setZoomScale(scale);
      await manager.updateVideoFilter();
      String last(String key) => player.writes.lastWhere((w) => w.key == key).value;
      seen.add('${last('sub-scale')} ${last('sub-pos')}');
    }
    expect(player.zoomCalls, [0.75, 1.5, 1.0]);
    // The OSD layer now follows the zoom transform, so 1/zoom undoes the size
    // and the on-screen target 80 maps back through the zoom: 0.5 + 0.3 / zoom.
    expect(seen, ['1.3333 90', '0.6667 70', '1 80']);
    expect(
      player.writes.where((w) => w.key == 'sub-ass-force-margins' || w.key == 'sub-ass-scale-with-window'),
      isEmpty,
    );
  });

  test('fill screen plus zoom compensates the combined layer factor', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(
      player: player,
      initialBoxFitMode: 1,
      subtitleBasePosition: () => 100,
      useLayerScaleCompensation: true,
    );
    addTearDown(manager.dispose);
    manager.setZoomScale(1.5);
    await manager.updateVideoFilter();
    String last(String key) => player.writes.lastWhere((w) => w.key == key).value;
    // 1.5 * 1.33 = 1.995
    expect(last('sub-scale'), '0.5013');
    expect(last('sub-pos'), VideoFilterManager.subtitlePositionForScale(100, 1.995).toString());
  });

  test('layer factor for subtitles multiplies zoom and fill screen', () {
    double f(bool cover, bool aspect, double zoom) =>
        VideoFilterManager.layerScaleForSubtitles(coverMode: cover, aspectOverrideActive: aspect, zoomScale: zoom);
    expect(f(false, false, 1.0), closeTo(1.0, 0.0001));
    expect(f(false, false, 1.5), closeTo(1.5, 0.0001));
    expect(f(true, false, 1.0), closeTo(1.33, 0.0001));
    expect(f(true, false, 1.5), closeTo(1.995, 0.0001));
    expect(f(true, true, 0.75), closeTo(0.75, 0.0001));
  });

  test('the layer-scaled path (all of iOS) lets ASS follow size and position compensation', () {
    expect(VideoFilterManager.subtitleAssOverrideForPlayer('no', layerScaled: true), 'scale');
    expect(VideoFilterManager.subtitleAssOverrideForPlayer('yes', layerScaled: true), 'scale');
    expect(VideoFilterManager.subtitleAssOverrideForPlayer('no', layerScaled: false), 'no');
    expect(VideoFilterManager.subtitleAssOverrideForPlayer('yes', layerScaled: false), 'yes');
    for (final override in ['scale', 'force', 'strip']) {
      expect(VideoFilterManager.subtitleAssOverrideForPlayer(override, layerScaled: true), override);
    }
  });

  test('fill screen on the layer path shrinks subtitles back to the configured size', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player, useLayerScaleCompensation: true);
    addTearDown(manager.dispose);
    String? last() => player.writes.lastWhere((w) => w.key == 'sub-scale').value;

    await manager.updateVideoFilter();
    expect(last(), '1');
    manager.setBoxFitMode(1);
    await manager.updateVideoFilter();
    // The layer transform is 1.33 on fill screen, so the text gets 1/1.33.
    expect(double.parse(last()!) * 1.33, closeTo(1.0, 0.001));
    manager.setBoxFitMode(2);
    await manager.updateVideoFilter();
    expect(last(), '1');
    manager.setBoxFitMode(0);
    await manager.updateVideoFilter();
    expect(last(), '1');
  });

  test('the mpv-native path never writes sub-scale', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player, useLayerScaleCompensation: false);
    addTearDown(manager.dispose);
    manager.setBoxFitMode(1);
    await manager.updateVideoFilter();
    expect(player.writes.where((w) => w.key == 'sub-scale'), isEmpty);
  });

  test('subtitleScaleForLayer inverts the factor and ignores odd values', () {
    expect(VideoFilterManager.subtitleScaleForLayer(1.0), '1');
    expect(VideoFilterManager.subtitleScaleForLayer(1.00005), '1');
    expect(VideoFilterManager.subtitleScaleForLayer(0.75), '1.3333');
    expect(VideoFilterManager.subtitleScaleForLayer(double.nan), '1');
    expect(VideoFilterManager.subtitleScaleForLayer(0), '1');
    expect(VideoFilterManager.subtitleScaleForLayer(-2), '1');
    expect(VideoFilterManager.subtitleScaleForLayer(2.0), '0.5000');
  });

  test('the mpv-native path keeps the base position when zoomed out', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(
      player: player,
      subtitleBasePosition: () => 80,
      useLayerScaleCompensation: false,
    );
    addTearDown(manager.dispose);
    manager.setZoomScale(0.75);
    await manager.updateVideoFilter();
    expect(player.writes.lastWhere((w) => w.key == 'sub-pos').value, '80');
    expect(player.writes.where((w) => w.key == 'sub-scale'), isEmpty);
  });

  test('disposed player ignores a zoom restore still waiting on ambient light', () async {
    final player = _RecordingPlayer();
    final disable = Completer<void>();
    final ambient = _FakeAmbientLightingService(player)
      ..fakeEnabled = true
      ..disableGate = disable.future;
    final manager = VideoFilterManager(player: player)..ambientLightingService = ambient;
    final restore = manager.restoreDisplaySettings(boxFitMode: 0, zoomScale: 1.5);
    manager.dispose();
    disable.complete();
    await restore;
    expect(player.zoomCalls, isEmpty);
  });

  test('ambient-active run leaves aspect-override unknown', () async {
    final player = _RecordingPlayer();
    final ambient = _FakeAmbientLightingService(player);
    final manager = VideoFilterManager(player: player)..ambientLightingService = ambient;
    addTearDown(manager.dispose);

    await manager.updateVideoFilter();
    player.clearRecords();

    ambient.fakeEnabled = true;
    await manager.updateVideoFilter();
    expect(player.writes.where((write) => write.key == 'video-aspect-override'), isEmpty);

    ambient.fakeEnabled = false;
    await manager.updateVideoFilter();
    final aspectWrites = player.writes.where((write) => write.key == 'video-aspect-override').toList();
    expect(aspectWrites, hasLength(1));
    expect(aspectWrites.single.value, 'no');
  });

  test('fill mode rewrites aspect on player size change', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player, initialBoxFitMode: 2, initialPlayerSize: const Size(1920, 1080));
    addTearDown(manager.dispose);

    await manager.updateVideoFilter();
    player.clearRecords();

    manager.updatePlayerSize(const Size(1000, 1000));
    // Cover the 50ms leading+trailing debounce.
    await Future<void>.delayed(const Duration(milliseconds: 120));

    final aspectWrites = player.writes.where((write) => write.key == 'video-aspect-override').toList();
    expect(aspectWrites, hasLength(1));
    expect(double.parse(aspectWrites.single.value), closeTo(1.0, 0.0001));
  });

  test('subtitle position is untouched without layer scaling', () {
    expect(VideoFilterManager.subtitlePositionForScale(100, 1.0), 100);
    expect(VideoFilterManager.subtitlePositionForScale(90, 1.00005), 90);
  });

  test('subtitle position pulls inward proportionally to the layer scale', () {
    // A bottom-aligned subtitle sits half a frame below center, so the scale
    // divides that offset: 0.5 + 0.5 / scale.
    expect(VideoFilterManager.subtitlePositionForScale(100, 1.33), 88);
    expect(VideoFilterManager.subtitlePositionForScale(100, 2.0), 75);
    expect(VideoFilterManager.subtitlePositionForScale(0, 2.0), 25);
  });

  test('subtitle position pushes outward when zoomed out, within 0..100', () {
    expect(VideoFilterManager.subtitlePositionForScale(80, 0.75), 90);
    expect(VideoFilterManager.subtitlePositionForScale(100, 0.75), 100);
    expect(VideoFilterManager.subtitlePositionForScale(0, 0.5), 0);
    expect(VideoFilterManager.subtitlePositionForScale(80, double.nan), 80);
    expect(VideoFilterManager.subtitlePositionForScale(80, 0), 80);
  });

  test('subtitle position at center is scale invariant', () {
    for (final scale in [0.5, 0.75, 1.0, 1.33, 2.0, 10.0]) {
      expect(VideoFilterManager.subtitlePositionForScale(50, scale), 50);
    }
  });

  test('cover crop scale compensates only for vertical crop', () {
    // 4:3 content in a 16:9 player: mpv scales it up 4/3 to fill the width.
    expect(VideoFilterManager.coverCropScale(playerAspect: 16 / 9, videoAspect: 4 / 3), closeTo(4 / 3, 0.0001));
    // Wider-than-player content crops horizontally; no vertical compensation.
    expect(VideoFilterManager.coverCropScale(playerAspect: 16 / 9, videoAspect: 2.39), 1.0);
    // Degenerate inputs fall back to no compensation.
    expect(VideoFilterManager.coverCropScale(playerAspect: 0, videoAspect: 4 / 3), 1.0);
    expect(VideoFilterManager.coverCropScale(playerAspect: double.nan, videoAspect: 4 / 3), 1.0);
    expect(VideoFilterManager.coverCropScale(playerAspect: 16 / 9, videoAspect: double.infinity), 1.0);
  });

  test('mpv-native cover mode writes crop-compensated sub-pos and resets on contain', () async {
    final player = _RecordingPlayer()
      ..dwidth = '1440'
      ..dheight = '1080';
    final manager = VideoFilterManager(
      player: player,
      initialBoxFitMode: 1,
      initialPlayerSize: const Size(1920, 1080),
      subtitleBasePosition: () => 100,
      useLayerScaleCompensation: false,
    );
    addTearDown(manager.dispose);

    await manager.updateVideoFilter();
    var subPosWrites = player.writes.where((write) => write.key == 'sub-pos').toList();
    // base 100 at scale 4/3 → 0.5 + 0.5 / (4/3) = 0.875 → 88.
    expect(subPosWrites, hasLength(1));
    expect(subPosWrites.single.value, '88');

    player.clearRecords();
    manager.cycleBoxFitMode(); // → fill
    manager.cycleBoxFitMode(); // → contain
    await manager.updateVideoFilter();
    subPosWrites = player.writes.where((write) => write.key == 'sub-pos').toList();
    expect(subPosWrites, isNotEmpty);
    expect(subPosWrites.last.value, '100');
  });

  test('mpv-native zoom-only compensation uses the zoom scale', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(
      player: player,
      subtitleBasePosition: () => 100,
      useLayerScaleCompensation: false,
    );
    addTearDown(manager.dispose);

    manager.setZoomScale(2.0);
    await Future<void>.delayed(Duration.zero);

    final subPosWrites = player.writes.where((write) => write.key == 'sub-pos').toList();
    expect(subPosWrites, isNotEmpty);
    expect(subPosWrites.last.value, '75');
  });

  test('mpv-native cover mode without video dimensions falls back to base position', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(
      player: player,
      initialBoxFitMode: 1,
      initialPlayerSize: const Size(1920, 1080),
      subtitleBasePosition: () => 90,
      useLayerScaleCompensation: false,
    );
    addTearDown(manager.dispose);

    await manager.updateVideoFilter();

    final subPosWrites = player.writes.where((write) => write.key == 'sub-pos').toList();
    expect(subPosWrites, hasLength(1));
    expect(subPosWrites.single.value, '90');
  });

  test('layer-scale compensation path keeps the iOS transform math', () async {
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(
      player: player,
      initialBoxFitMode: 1,
      subtitleBasePosition: () => 100,
      useLayerScaleCompensation: true,
    );
    addTearDown(manager.dispose);

    await manager.updateVideoFilter();

    final subPosWrites = player.writes.where((write) => write.key == 'sub-pos').toList();
    expect(subPosWrites, hasLength(1));
    expect(subPosWrites.single.value, VideoFilterManager.subtitlePositionForScale(100, 1.33).toString());
  });

  test('effective layer scale is the fill-screen part of the layer transform', () {
    expect(VideoFilterManager.effectiveLayerScale(coverMode: false, aspectOverrideActive: false), closeTo(1.0, 0.0001));
    expect(VideoFilterManager.effectiveLayerScale(coverMode: true, aspectOverrideActive: false), closeTo(1.33, 0.0001));
    // Stretch mode overrides the aspect natively, so panscan is not applied.
    expect(VideoFilterManager.effectiveLayerScale(coverMode: true, aspectOverrideActive: true), closeTo(1.0, 0.0001));
  });

  test('PLR8 revised: pinch-zoom compensates sub-pos on the layer-owned path', () async {
    // video-zoom stays layer-owned on iOS/tvOS (never forwarded to mpv), but
    // the native side now copies the zoomed frame onto mpv's OSD layer on
    // every transform, so subtitles move with zoom and need the same
    // compensation as fill screen: 0.5 + (0.8 - 0.5) / 2 = 0.65.
    final player = _RecordingPlayer();
    final manager = VideoFilterManager(player: player, subtitleBasePosition: () => 80, useLayerScaleCompensation: true);
    addTearDown(manager.dispose);

    manager.setZoomScale(2.0);
    await Future<void>.delayed(Duration.zero);

    final subPosWrites = player.writes.where((write) => write.key == 'sub-pos').toList();
    expect(subPosWrites, isNotEmpty);
    expect(subPosWrites.last.value, '65');
  });

  group('PLR-SUBS1: ondertitels wijken voor de TV-bediening', () {
    List<String> subPos(_RecordingPlayer player) =>
        player.writes.where((write) => write.key == 'sub-pos').map((write) => write.value).toList();

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('tonen tilt de ondertitel, verbergen zet de oude waarde exact terug', () async {
      final player = _RecordingPlayer();
      final chrome = PlayerChromeController(controlsVisible: false);
      addTearDown(chrome.dispose);
      final manager = VideoFilterManager(
        player: player,
        subtitleBasePosition: () => 100,
        useLayerScaleCompensation: true,
      );
      addTearDown(manager.dispose);
      // The screen's wiring (`_syncTvSubtitleLift`).
      chrome.addListener(() => manager.setSubtitleLift(chrome.subtitleLift));
      await manager.updateVideoFilter();
      player.clearRecords();

      // Measured while hidden: nothing moves yet.
      chrome.setBottomChromeFraction(0.183);
      await settle();
      expect(subPos(player), isEmpty);

      chrome.show(restartAutoHide: false);
      await settle();
      expect(subPos(player), ['81']);

      chrome.hide(ignoreHolds: true);
      await settle();
      expect(subPos(player), ['81', '100']);
    });

    test('rebuilds zonder zichtbaarheids- of hoogtewijziging schrijven niets', () async {
      final player = _RecordingPlayer();
      final manager = VideoFilterManager(
        player: player,
        subtitleBasePosition: () => 100,
        useLayerScaleCompensation: true,
      );
      addTearDown(manager.dispose);
      manager.setSubtitleLift(0.183);
      await settle();
      player.clearRecords();

      manager.setSubtitleLift(0.183);
      manager.setSubtitleLift(0.1801); // same whole percent after rounding up
      await settle();
      expect(player.writes, isEmpty);
    });

    test('componeert met de crop-compensatie in cover mode (tvOS-laagpad)', () async {
      final player = _RecordingPlayer();
      final manager = VideoFilterManager(
        player: player,
        initialBoxFitMode: 1,
        subtitleBasePosition: () => 100,
        useLayerScaleCompensation: true,
      );
      addTearDown(manager.dispose);
      await manager.updateVideoFilter();
      final cropped = VideoFilterManager.subtitlePositionForScale(100, 1.33);
      expect(subPos(player), [cropped.toString()]);
      player.clearRecords();

      manager.setSubtitleLift(0.2);
      await settle();
      // The lift sets the on-screen target (80), then the crop maps it back.
      expect(subPos(player), [VideoFilterManager.subtitlePositionForScale(80, 1.33).toString()]);
      expect(int.parse(subPos(player).single), lessThan(cropped));

      manager.setSubtitleLift(0);
      await settle();
      expect(subPos(player).last, cropped.toString());
    });

    test('componeert met zoom op het mpv-native pad', () async {
      final player = _RecordingPlayer();
      final manager = VideoFilterManager(
        player: player,
        subtitleBasePosition: () => 100,
        useLayerScaleCompensation: false,
      );
      addTearDown(manager.dispose);
      manager.setZoomScale(1.5);
      await settle();
      final zoomed = subPos(player).last;
      expect(zoomed, VideoFilterManager.subtitlePositionForScale(100, 1.5).toString());

      manager.setSubtitleLift(0.2);
      await settle();
      expect(subPos(player).last, VideoFilterManager.subtitlePositionForScale(80, 1.5).toString());

      manager.setSubtitleLift(0);
      await settle();
      expect(subPos(player).last, zoomed);
    });

    test('een ondertitel die al hoger staat dan het blok blijft staan', () {
      expect(VideoFilterManager.liftedSubtitlePosition(70, 20), 70);
      expect(VideoFilterManager.liftedSubtitlePosition(95, 20), 80);
      expect(VideoFilterManager.liftedSubtitlePosition(100, 0), 100);
    });
  });
}

class _RecordingPlayer implements Player {
  final writes = <MapEntry<String, String>>[];
  final boxFitCalls = <int>[];
  final zoomCalls = <double>[];

  /// Display dimensions returned for the `dwidth`/`dheight` properties.
  String? dwidth;
  String? dheight;

  @override
  Future<String?> getProperty(String name) async {
    if (name == 'dwidth') return dwidth;
    if (name == 'dheight') return dheight;
    return null;
  }

  void clearRecords() {
    writes.clear();
    boxFitCalls.clear();
    zoomCalls.clear();
  }

  @override
  Future<void> setProperty(String name, String value) async {
    writes.add(MapEntry(name, value));
  }

  @override
  Future<void> setBoxFitMode(int mode) async {
    boxFitCalls.add(mode);
  }

  @override
  Future<void> setVideoZoom(double scale) async {
    zoomCalls.add(scale);
  }

  @override
  PlayerState get state => const PlayerState();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Delays each property write so single-flight coalescing can be observed.
class _SlowRecordingPlayer extends _RecordingPlayer {
  @override
  Future<void> setProperty(String name, String value) async {
    await super.setProperty(name, value);
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

class _FakeAmbientLightingService extends AmbientLightingService {
  _FakeAmbientLightingService(super.player);

  bool fakeEnabled = false;
  Future<void>? disableGate;

  @override
  bool get isEnabled => fakeEnabled;

  @override
  Future<void> disable() async {
    if (disableGate != null) await disableGate;
    fakeEnabled = false;
  }
}
