import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../utils/app_logger.dart';
import '../../utils/udp_broadcast_sockets.dart';
import 'remote_auth_context.dart';
import 'remote_auth_service.dart';
import 'wifi_multicast_lock.dart';

/// A host discovered on the LAN via UDP broadcast.
class DiscoveredHost {
  final String authContextId;
  final String clientId;
  final String name;
  final String platform;
  final int port;
  final List<String> ips;

  /// The beacon says a player is open (A-23e). Outside the beacon HMAC, so
  /// only a hint: the phone asks over the authenticated session before it
  /// shows anything, and a forged flag costs one question.
  final bool playing;

  /// The host's build takes Meenemen (A-23e). Also outside the HMAC: a forged
  /// flag only shows a row that then fails.
  final bool follow;
  DateTime lastSeen;

  DiscoveredHost({
    required this.authContextId,
    required this.clientId,
    required this.name,
    required this.platform,
    required this.port,
    required this.ips,
    this.playing = false,
    this.follow = false,
    DateTime? lastSeen,
  }) : lastSeen = lastSeen ?? DateTime.now();

  List<String> get addresses => ips.map((ip) => '$ip:$port').toList();
}

/// UDP-based LAN discovery for companion remote.
///
/// Hosts broadcast authenticated beacons; clients listen and filter
/// by matching Plex home membership.
class LanDiscoveryService {
  LanDiscoveryService({
    Future<RawDatagramSocket> Function()? listenerSocketFactory,
    @visibleForTesting Future<UdpBroadcastSocketSet> Function()? broadcastSocketFactory,
    @visibleForTesting Future<RawDatagramSocket> Function()? answerSocketFactory,
    @visibleForTesting this._multicastLock = const WifiMulticastLock(),
  }) : _listenerSocketFactory = listenerSocketFactory ?? _defaultListenerSocket,
       _broadcastSocketFactory = broadcastSocketFactory ?? UdpBroadcastSockets.bind,
       _answerSocketFactory = answerSocketFactory ?? _defaultListenerSocket;

  final Future<RawDatagramSocket> Function() _listenerSocketFactory;
  final Future<UdpBroadcastSocketSet> Function() _broadcastSocketFactory;
  final Future<RawDatagramSocket> Function() _answerSocketFactory;
  final WifiMulticastLock _multicastLock;

  static Future<RawDatagramSocket> _defaultListenerSocket() =>
      RawDatagramSocket.bind(InternetAddress.anyIPv4, discoveryPort, reuseAddress: true, reusePort: true);

  static const int discoveryPort = 48633;
  static const int _broadcastIntervalSeconds = 3;
  static const int _staleTimeoutSeconds = 10;
  static const int _beaconVersion = 1;

  /// Whether this host's beacons say a player is open (A-23e); asked at each
  /// send, so the hint follows the host's state without a restart.
  bool Function() nowPlaying = _never;
  static bool _never() => false;

  // Broadcaster state (host)
  int _broadcastGeneration = 0;
  UdpBroadcastSocketSet? _broadcastSockets;
  Timer? _broadcastTimer;

  // Listener state (client)
  int _listenGeneration = 0;
  RawDatagramSocket? _listenSocket;
  StreamSubscription<RawSocketEvent>? _listenSubscription;
  Timer? _staleCleanupTimer;
  final Map<String, DiscoveredHost> _discoveredHosts = {};
  final _hostsController = StreamController<List<DiscoveredHost>>.broadcast();

  /// Whether the broadcaster is currently active.
  bool get isBroadcasting => _broadcastTimer != null;

  /// Whether the listener is currently active.
  bool get isListening => _listenSocket != null;

  // ── Host: Broadcasting ──

  Future<void> startBroadcasting({
    required List<int> discoveryKey,
    required String deviceName,
    required String platform,
    required String clientId,
    required int wsPort,
    required List<String> ips,
  }) async {
    return startBroadcastingForContexts(
      contexts: [
        RemoteAuthContext(
          id: clientId,
          backend: 'legacy',
          connectionId: clientId,
          homeSecret: const [],
          discoveryKey: discoveryKey,
          clientIdentifier: clientId,
          userUuid: '',
          allowedUserUuids: const [],
        ),
      ],
      deviceName: deviceName,
      platform: platform,
      wsPort: wsPort,
      ips: ips,
    );
  }

  Future<void> startBroadcastingForContexts({
    required List<RemoteAuthContext> contexts,
    required String deviceName,
    required String platform,
    required int wsPort,
    required List<String> ips,
    bool answerBeacons = false,
  }) async {
    final stopping = stopBroadcasting();
    final generation = _broadcastGeneration;
    await stopping;
    if (generation != _broadcastGeneration || contexts.isEmpty) return;

    // This is the phone's real discovery path; its outbound broadcast may
    // be unavailable even while replies to Apple TV work.
    if (answerBeacons) {
      unawaited(_bindAnswerSocket(contexts, deviceName, platform, wsPort, ips));
    }

    try {
      final sockets = await _broadcastSocketFactory();
      if (generation != _broadcastGeneration) {
        await sockets.close();
        return;
      }
      _broadcastSockets = sockets;
      if (sockets.isEmpty) {
        appLogger.w('LanDiscovery: No sockets available for broadcasting');
        return;
      }

      appLogger.d('LanDiscovery: Broadcasting started on port $discoveryPort');

      // Send immediately, then periodically.
      for (final context in contexts) {
        _sendBeacon(context, deviceName, platform, wsPort, ips);
      }
      _broadcastTimer = Timer.periodic(const Duration(seconds: _broadcastIntervalSeconds), (_) {
        for (final context in contexts) {
          _sendBeacon(context, deviceName, platform, wsPort, ips);
        }
      });
    } catch (e) {
      appLogger.e('LanDiscovery: Failed to start broadcasting', error: e);
    }
  }

  bool _beaconSilent = false;

  /// Whether the last beacon left on no interface (dead sockets after sleep).
  bool get beaconSilent => _beaconSilent;

  void _sendBeacon(RemoteAuthContext context, String deviceName, String platform, int wsPort, List<String> ips) {
    final broadcastSockets = _broadcastSockets;
    if (broadcastSockets == null || broadcastSockets.isEmpty) return;

    try {
      final data = _encodeBeacon(context, deviceName, platform, wsPort, ips);
      final sent = broadcastSockets.send(data, UdpBroadcastSockets.limitedBroadcastAddress, discoveryPort);
      // Once per change, so a beacon that silently stopped leaving shows in a log.
      if ((sent == 0) != _beaconSilent) {
        _beaconSilent = sent == 0;
        if (_beaconSilent) {
          appLogger.w('LanDiscovery: Beacon left on no interface; this host cannot be found');
        } else {
          appLogger.i('LanDiscovery: Beacon is leaving again');
        }
      }
    } catch (e) {
      appLogger.e('LanDiscovery: Failed to send beacon', error: e);
    }
  }

  List<int> _encodeBeacon(RemoteAuthContext context, String deviceName, String platform, int wsPort, List<String> ips) {
    final auth = RemoteAuthService.instance;
    final discoveryKey = context.discoveryKey;
    final clientId = context.clientIdentifier;
    final homeHash = auth.computeDiscoveryTag(discoveryKey);

    final beaconHmac = auth.computeBeaconHmac(
      discoveryKey: discoveryKey,
      version: _beaconVersion,
      homeHash: homeHash,
      name: deviceName,
      platform: platform,
      clientId: clientId,
      port: wsPort,
      ips: ips,
    );

    return utf8.encode(
      jsonEncode({
        'app': 'pleya',
        'v': _beaconVersion,
        'homeHash': homeHash,
        'name': deviceName,
        'platform': platform,
        'clientId': clientId,
        'port': wsPort,
        'ips': ips,
        'hmac': beaconHmac,
        if (nowPlaying()) 'playing': true,
        // This build takes Meenemen (A-23e): the Apple TV offers it only to such phones.
        'follow': true,
      }),
    );
  }

  Future<void> stopBroadcasting() async {
    _broadcastGeneration++;
    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    _beaconSilent = false;
    _closeAnswerSocket();
    final sockets = _broadcastSockets;
    _broadcastSockets = null;
    await sockets?.close();
    appLogger.d('LanDiscovery: Broadcasting stopped');
  }

  // ── Host: answering beacons ──

  /// A phone's own broadcast does not reliably reach the Apple TV: iOS may drop
  /// a broadcast from an app without the multicast entitlement, with no error
  /// to the sender. What does work is receiving the TV's broadcast and sending
  /// unicast, so a host that [startBroadcastingForContexts] with
  /// `answerBeacons` also listens for beacons of an Apple TV in its own home
  /// and answers each with its beacon, straight to the TV (A-23d).
  RawDatagramSocket? _answerSocket;
  StreamSubscription<RawSocketEvent>? _answerSubscription;
  final Map<String, DateTime> _lastAnswerAt = {};
  // A bind that finishes after a stop (or after a newer start) must close its socket.
  int _answerGeneration = 0;
  bool _answerBinding = false;

  /// A pending bind is not evidence that the phone cannot answer.
  bool get answerSocketUnavailable => !_answerBinding && _answerSocket == null;
  static const Duration _answerInterval = Duration(seconds: 2);

  Future<void> _bindAnswerSocket(
    List<RemoteAuthContext> contexts,
    String deviceName,
    String platform,
    int wsPort,
    List<String> ips,
  ) async {
    final generation = ++_answerGeneration;
    _answerBinding = true;
    try {
      final socket = await _answerSocketFactory();
      // Stopped, or replaced by a newer start, while binding: nobody wants this
      // socket (or its stale contexts) any more.
      if (generation != _answerGeneration) {
        socket.close();
        return;
      }
      _answerSocket = socket;
      _answerSubscription = socket.listenDatagrams(
        (datagram) => _answerDatagram(socket, datagram, contexts, deviceName, platform, wsPort, ips),
        debugLabel: 'LanDiscovery answer',
        onSocketClosed: () {
          if (generation == _answerGeneration) _closeAnswerSocket();
        },
      );
      appLogger.d('LanDiscovery: Answering Apple TV beacons on port $discoveryPort');
    } catch (e) {
      if (generation == _answerGeneration) _closeAnswerSocket();
      appLogger.w('LanDiscovery: Failed to bind the answer socket', error: e);
    } finally {
      if (generation == _answerGeneration) _answerBinding = false;
    }
  }

  void _answerDatagram(
    RawDatagramSocket socket,
    Datagram datagram,
    List<RemoteAuthContext> contexts,
    String deviceName,
    String platform,
    int wsPort,
    List<String> ips,
  ) {
    try {
      final json = jsonDecode(utf8.decode(datagram.data)) as Map<String, dynamic>;
      if (!shouldAnswerBeacon(json, ownClientIds: contexts.map((c) => c.clientIdentifier).toSet())) return;
      final matched = _matchContext(json, contexts);
      if (matched == null) return;

      final address = datagram.address.address;
      final now = DateTime.now();
      final last = _lastAnswerAt[address];
      if (last != null && now.difference(last) < _answerInterval) return;
      _lastAnswerAt[address] = now;

      // Only the home the TV proved to share; other homes' beacons stay unanswered.
      socket.send(_encodeBeacon(matched, deviceName, platform, wsPort, ips), datagram.address, discoveryPort);
      appLogger.d('LanDiscovery: Answered the beacon of ${json['name']} at $address');
    } catch (e) {
      // Ignore malformed packets
    }
  }

  void _closeAnswerSocket() {
    _answerGeneration++;
    _answerBinding = false;
    _answerSubscription?.cancel();
    _answerSubscription = null;
    _answerSocket?.close();
    _answerSocket = null;
    _lastAnswerAt.clear();
  }

  /// Whether a beacon is one an iPhone answers: from an Apple TV, and not its own.
  @visibleForTesting
  static bool shouldAnswerBeacon(Map<String, dynamic> beacon, {required Set<String> ownClientIds}) {
    if (beacon['app'] != 'pleya') return false;
    if (beacon['platform'] != 'tvOS') return false;
    final clientId = beacon['clientId'];
    return clientId is! String || !ownClientIds.contains(clientId);
  }

  // ── Client: Listening ──

  /// Start listening for host beacons.
  /// Returns a stream of currently-visible hosts, updated on each beacon or stale cleanup.
  Stream<List<DiscoveredHost>> startListening({required List<int> discoveryKey}) {
    return startListeningForContexts([
      RemoteAuthContext(
        id: '',
        backend: 'legacy',
        connectionId: '',
        homeSecret: const [],
        discoveryKey: discoveryKey,
        clientIdentifier: '',
        userUuid: '',
        allowedUserUuids: const [],
      ),
    ]);
  }

  Stream<List<DiscoveredHost>> startListeningForContexts(List<RemoteAuthContext> contexts) =>
      startListeningForCurrentContexts(() => contexts);

  /// Like [startListeningForContexts], but [contexts] is asked at every beacon:
  /// a listener that outlives an identity rebuild then matches the identities
  /// of now, not those of the moment it bound (A-23e).
  Stream<List<DiscoveredHost>> startListeningForCurrentContexts(List<RemoteAuthContext> Function() contexts) {
    _stopListeningInternal();
    _discoveredHosts.clear();

    _bindListener(contexts);

    // Periodically remove stale hosts
    _staleCleanupTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      final now = DateTime.now();
      final staleIds = <String>[];
      for (final entry in _discoveredHosts.entries) {
        if (now.difference(entry.value.lastSeen).inSeconds > _staleTimeoutSeconds) {
          staleIds.add(entry.key);
        }
      }
      if (staleIds.isNotEmpty) {
        for (final id in staleIds) {
          _discoveredHosts.remove(id);
        }
        _emitHosts();
      }
    });

    return _hostsController.stream;
  }

  Future<void> _bindListener(List<RemoteAuthContext> Function() contexts) async {
    final generation = _listenGeneration;
    _holdMulticastLock(true);
    try {
      final socket = await _listenerSocketFactory();
      if (generation != _listenGeneration) {
        socket.close();
        return;
      }
      _listenSocket = socket;

      appLogger.d('LanDiscovery: Listening on port $discoveryPort');

      _listenSubscription = _listenSocket!.listenDatagrams(
        (datagram) => _handleDatagram(datagram, contexts()),
        debugLabel: 'LanDiscovery listener',
        onSocketClosed: () {
          if (!identical(_listenSocket, socket)) return;
          // A suspended iOS socket can die without disappearing from memory.
          // The puller sees isListening=false and rebinds on its retry tick.
          _stopListeningInternal();
          _discoveredHosts.clear();
          _emitHosts();
        },
      );
    } catch (e) {
      if (generation == _listenGeneration) _holdMulticastLock(false);
      appLogger.e('LanDiscovery: Failed to bind listener', error: e);
    }
  }

  bool _multicastLockHeld = false;

  /// Android only: the phone hears no beacon without it, and it costs battery,
  /// so it is held from the bind until the listener stops, however it stops.
  void _holdMulticastLock(bool hold) {
    if (hold == _multicastLockHeld) return;
    _multicastLockHeld = hold;
    unawaited(hold ? _multicastLock.acquire() : _multicastLock.release());
  }

  /// The context whose home key verifies [json], or null for another home.
  RemoteAuthContext? _matchContext(Map<String, dynamic> json, List<RemoteAuthContext> contexts) {
    final version = json['v'] as int? ?? 0;
    final homeHash = json['homeHash'] as String? ?? '';
    final name = json['name'] as String? ?? '';
    final platform = json['platform'] as String? ?? '';
    final clientId = json['clientId'] as String? ?? '';
    final port = json['port'] as int? ?? 0;
    final ips = (json['ips'] as List<dynamic>?)?.cast<String>() ?? [];
    final hmac = json['hmac'] as String? ?? '';

    final auth = RemoteAuthService.instance;
    for (final context in contexts) {
      final discoveryKey = context.discoveryKey;
      if (!auth.verifyBeaconHmac(
        receivedHmac: hmac,
        discoveryKey: discoveryKey,
        version: version,
        homeHash: homeHash,
        name: name,
        platform: platform,
        clientId: clientId,
        port: port,
        ips: ips,
      )) {
        continue;
      }
      if (!auth.matchesDiscoveryTag(homeHash, discoveryKey)) continue;
      return context;
    }
    return null;
  }

  void _handleDatagram(Datagram datagram, List<RemoteAuthContext> contexts) {
    try {
      final packet = utf8.decode(datagram.data);
      final json = jsonDecode(packet) as Map<String, dynamic>;

      if (json['app'] != 'pleya') return;

      final name = json['name'] as String? ?? '';
      final platform = json['platform'] as String? ?? '';
      final clientId = json['clientId'] as String? ?? '';
      final port = json['port'] as int? ?? 0;
      final ips = (json['ips'] as List<dynamic>?)?.cast<String>() ?? [];
      final playing = json['playing'] == true;
      final follow = json['follow'] == true;

      final matchedContext = _matchContext(json, contexts);
      if (matchedContext == null) {
        // Not for this home, or a beacon that does not verify; the sender's
        // address says whose it is when a device never shows up.
        appLogger.d(
          'LanDiscovery: Ignored a beacon from ${datagram.address.address} (${json['platform']}): no matching home',
        );
        return;
      }

      // Valid beacon from same home
      final hostKey = clientId;
      if (_discoveredHosts.containsKey(hostKey)) {
        final existing = _discoveredHosts[hostKey]!;
        existing.lastSeen = DateTime.now();
        if (existing.playing != playing) {
          appLogger.d('LanDiscovery: $name ($platform) playing hint ${existing.playing} -> $playing');
        }
        // Only emit if fields actually changed
        if (existing.name != name ||
            existing.port != port ||
            existing.playing != playing ||
            existing.follow != follow) {
          _discoveredHosts[hostKey] = DiscoveredHost(
            authContextId: existing.authContextId,
            clientId: clientId,
            name: name,
            platform: platform,
            port: port,
            ips: ips,
            playing: playing,
            follow: follow,
          );
          _emitHosts();
        }
      } else {
        _discoveredHosts[hostKey] = DiscoveredHost(
          authContextId: matchedContext.id,
          clientId: clientId,
          name: name,
          platform: platform,
          port: port,
          ips: ips,
          playing: playing,
          follow: follow,
        );
        appLogger.d('LanDiscovery: Discovered host: $name ($platform) at ${ips.join(", ")}:$port');
        _emitHosts();
      }
    } catch (e) {
      // Ignore malformed packets
    }
  }

  void _emitHosts() {
    _hostsController.add(_discoveredHosts.values.toList());
  }

  void stopListening() {
    _stopListeningInternal();
    _discoveredHosts.clear();
    _emitHosts();
  }

  void _stopListeningInternal() {
    _listenGeneration++;
    _staleCleanupTimer?.cancel();
    _staleCleanupTimer = null;
    _listenSubscription?.cancel();
    _listenSubscription = null;
    _listenSocket?.close();
    _listenSocket = null;
    _holdMulticastLock(false);
    appLogger.d('LanDiscovery: Listening stopped');
  }

  void dispose() {
    stopBroadcasting();
    stopListening();
    _hostsController.close();
  }
}
