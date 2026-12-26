// AN-8 follow-up: Android drops broadcast beacons unless the app holds a
// multicast lock. It is held exactly while the listener is wanted.
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/services/companion_remote/lan_discovery_service.dart';
import 'package:pleya/services/companion_remote/wifi_multicast_lock.dart';

class _Socket extends Stream<RawSocketEvent> implements RawDatagramSocket {
  final events = StreamController<RawSocketEvent>.broadcast();

  @override
  StreamSubscription<RawSocketEvent> listen(
    void Function(RawSocketEvent)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => events.stream.listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _turn() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.pleya/multicast_lock');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<String> calls;
  late List<_Socket> sockets;

  setUp(() {
    calls = [];
    sockets = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  LanDiscoveryService service({bool android = true, Future<RawDatagramSocket> Function()? bind}) {
    final service = LanDiscoveryService(
      multicastLock: WifiMulticastLock.forTesting(android: android),
      listenerSocketFactory:
          bind ??
          () async {
            final socket = _Socket();
            sockets.add(socket);
            return socket;
          },
    );
    addTearDown(service.dispose);
    return service;
  }

  /// Whether the native lock, which does not count, is on after [calls].
  bool held() => calls.isNotEmpty && calls.last == 'acquire';

  test('nothing is held before a search', () async {
    service();
    await _turn();
    expect(calls, isEmpty);
  });

  test('held while listening, let go when the search stops', () async {
    final s = service()..startListeningForContexts(const []);
    await _turn();
    expect(s.isListening, isTrue);
    expect(held(), isTrue);

    s.stopListening();
    await _turn();
    expect(held(), isFalse);
  });

  test('a new search over a running one keeps it, and one stop lets it go', () async {
    final s = service()
      ..startListeningForContexts(const [])
      ..startListeningForContexts(const []);
    await _turn();
    expect(held(), isTrue);

    s.stopListening();
    await _turn();
    expect(held(), isFalse);
  });

  test('let go when the socket dies', () async {
    service().startListeningForContexts(const []);
    await _turn();
    expect(held(), isTrue);
    sockets.single.events.addError(const SocketException('Bad file descriptor'));
    await _turn();
    expect(held(), isFalse);
  });

  test('let go when the port cannot be bound', () async {
    service(bind: () async => throw const SocketException('in use')).startListeningForContexts(const []);
    await _turn();
    expect(calls, contains('acquire'));
    expect(held(), isFalse);
  });

  test('a failed bind of an older search does not take the lock from the newer one', () async {
    final first = Completer<RawDatagramSocket>();
    var binds = 0;
    final s = service(bind: () => binds++ == 0 ? first.future : Future.value(_Socket()))
      ..startListeningForContexts(const [])
      ..startListeningForContexts(const []);
    await _turn();
    first.completeError(const SocketException('in use'));
    await _turn();
    expect(s.isListening, isTrue);
    expect(held(), isTrue);
  });

  test('stopping while the bind is pending lets it go', () async {
    final pending = Completer<RawDatagramSocket>();
    final s = service(bind: () => pending.future)..startListeningForContexts(const []);
    s.stopListening();
    pending.complete(_Socket());
    await _turn();
    expect(calls, contains('acquire'));
    expect(held(), isFalse);
  });

  test('a refused lock does not stop the search', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => throw PlatformException(code: 'no_wifi'));
    final s = service()..startListeningForContexts(const []);
    await _turn();
    expect(s.isListening, isTrue);
  });

  test('other platforms never ask', () async {
    final s = service(android: false)..startListeningForContexts(const []);
    await _turn();
    s.stopListening();
    await _turn();
    expect(calls, isEmpty);
  });

  test('the Android side has the permission and answers on this channel', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('"android.permission.CHANGE_WIFI_MULTICAST_STATE"'));
    final activity = File('android/app/src/main/kotlin/nl/michelknoop/pleya/MainActivity.kt').readAsStringSync();
    expect(activity, contains('"${channel.name}"'));
  });
}
