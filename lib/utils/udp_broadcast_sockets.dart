import 'dart:async';
import 'dart:io';

import 'app_logger.dart';

class UdpBroadcastSocketSet {
  final List<RawDatagramSocket> _sockets;
  final List<StreamSubscription<RawSocketEvent>> _subscriptions = [];

  UdpBroadcastSocketSet._(this._sockets);

  bool get isEmpty => _sockets.isEmpty;

  Iterable<RawDatagramSocket> get sockets => _sockets;

  void listen(void Function(Datagram datagram) onDatagram, {required String debugLabel}) {
    for (final socket in _sockets) {
      _subscriptions.add(socket.listenDatagrams(onDatagram, debugLabel: debugLabel));
    }
  }

  /// Sends on every socket; returns how many took the packet. A socket that
  /// died (tvOS sleep) does not throw, it writes 0 bytes.
  int send(List<int> data, InternetAddress address, int port) {
    var sent = 0;
    for (final socket in _sockets) {
      try {
        if (socket.send(data, address, port) > 0) sent++;
      } catch (e, st) {
        appLogger.w('UDP broadcast send failed from ${socket.address.address}', error: e, stackTrace: st);
      }
    }
    return sent;
  }

  Future<void> close() async {
    final subscriptions = List<StreamSubscription<RawSocketEvent>>.of(_subscriptions);
    _subscriptions.clear();
    for (final subscription in subscriptions) {
      try {
        await subscription.cancel();
      } catch (e, st) {
        appLogger.w('UDP datagram subscription cancel failed', error: e, stackTrace: st);
      }
    }
    for (final socket in _sockets) {
      socket.close();
    }
  }
}

extension DatagramSocketListen on RawDatagramSocket {
  StreamSubscription<RawSocketEvent> listenDatagrams(
    void Function(Datagram datagram) onDatagram, {
    required String debugLabel,
    void Function()? onSocketClosed,
  }) {
    return listen(
      (event) {
        if (event == RawSocketEvent.closed) {
          onSocketClosed?.call();
          return;
        }
        if (event != RawSocketEvent.read) return;
        try {
          Datagram? datagram;
          while ((datagram = receive()) != null) {
            onDatagram(datagram!);
          }
        } on SocketException catch (e, st) {
          appLogger.w('$debugLabel datagram receive failed', error: e, stackTrace: st);
          onSocketClosed?.call();
        }
      },
      onError: (Object e, StackTrace st) {
        appLogger.w('$debugLabel datagram socket error', error: e, stackTrace: st);
        onSocketClosed?.call();
      },
      onDone: onSocketClosed,
    );
  }
}

class UdpBroadcastSockets {
  UdpBroadcastSockets._();

  static final InternetAddress _broadcast = InternetAddress('255.255.255.255');

  /// Keeps the announcements and the search of a test off the network it runs in.
  static bool loopbackOnlyForTest = false;

  static InternetAddress get limitedBroadcastAddress => loopbackOnlyForTest ? InternetAddress.loopbackIPv4 : _broadcast;

  static Future<UdpBroadcastSocketSet> bind({int port = 0}) async {
    final sockets = <RawDatagramSocket>[];
    for (final address in await _localIPv4Addresses()) {
      final socket = await _tryBind(address, port);
      if (socket != null) sockets.add(socket);
    }

    if (sockets.isEmpty) {
      final socket = await _tryBind(InternetAddress.anyIPv4, port);
      if (socket != null) sockets.add(socket);
    }

    return UdpBroadcastSocketSet._(List.unmodifiable(sockets));
  }

  static Future<List<InternetAddress>> _localIPv4Addresses() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLinkLocal: false,
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      if (loopbackOnlyForTest) return [InternetAddress.loopbackIPv4];
      final addresses = <InternetAddress>[];
      final seen = <String>{};
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.isLoopback || address.type != InternetAddressType.IPv4 || !seen.add(address.address)) continue;
          addresses.add(address);
        }
      }
      return List.unmodifiable(addresses);
    } catch (e, st) {
      appLogger.w('Failed to enumerate IPv4 interfaces for UDP broadcast', error: e, stackTrace: st);
      return const [];
    }
  }

  static Future<RawDatagramSocket?> _tryBind(InternetAddress address, int port) async {
    try {
      final socket = await RawDatagramSocket.bind(address, port);
      socket.broadcastEnabled = true;
      return socket;
    } catch (e, st) {
      appLogger.w('Failed to bind UDP broadcast socket on ${address.address}:$port', error: e, stackTrace: st);
      return null;
    }
  }
}
