import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_identity.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/media/watchlist_entry.dart';
import 'package:pleya/media/watchlist_scope.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/watchlist_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/unified_catalog/source_resolver.dart';
import 'package:pleya/services/watchlist/watchlist_availability_resolver.dart';
import 'package:pleya/services/watchlist/watchlist_repository.dart';
import 'package:pleya/services/watchlist/watchlist_snapshot_store.dart';
import 'package:pleya/media/watchlist_source.dart';

/// A profile whose servers come and go, with the kijklijst and the source
/// picker looking titles up on them.
class _Server implements MediaServerClient {
  _Server(this.id, {this.holds = false});

  final String id;
  bool holds;
  bool online = true;
  bool fails = false;
  int lookups = 0;
  Completer<void>? hold;

  @override
  ServerId get serverId => ServerId(id);

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  Future<List<MediaItem>> findAllByIdentity(MediaIdentity identity) async {
    lookups++;
    await hold?.future;
    if (fails) throw StateError('gone halfway');
    return [
      if (holds)
        MediaItem(id: 'on-$id', backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Mist', serverId: id),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// One that answers from its applied numbers; not finding a title there is no
/// proof that it is not there.
class _AppliedServer extends _Server implements PleyaServerClient {
  _AppliedServer(super.id);

  @override
  MediaBackend get backend => MediaBackend.pleyaServer;

  @override
  String get externalIdentitySource => 'applied';
}

final _scope = WatchlistScopeId(profileId: 'p1', backend: MediaBackend.plex, accountId: 'a', userId: 'u');

WatchlistEntry _entry([String name = 'mist']) => WatchlistEntry(
  key: 'plex:$name',
  kind: MediaKind.movie,
  item: MediaItem(id: name, backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Mist'),
  guid: 'plex://movie/$name',
  memberships: [WatchlistMembership(scope: _scope, remoteKey: name)],
);

class _Source implements WatchlistSource {
  _Source(this.entries);
  final List<WatchlistEntry> entries;

  @override
  WatchlistScopeId get scope => _scope;

  @override
  Future<List<WatchlistEntry>> fetch() async => entries;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;
  late WatchlistProvider provider;
  late List<_Server> servers;
  var profile = 'p1';

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    profile = 'p1';
    servers = [];
    provider = WatchlistProvider(snapshots: WatchlistSnapshotStore(cache: PlexApiCache.instance));
  });

  tearDown(() async {
    provider.dispose();
    await db.close();
  });

  /// What the wiring does on every status event of the servers.
  Future<void> serversChanged() async {
    provider
      ..isServerOnline = ((id) => servers.any((s) => s.id == id.value && s.online))
      ..attach(
        profileId: profile,
        resolvePlexAuth: () async => (token: 't', profileId: 'p1', accountId: 'a', userId: 'u', isUserScoped: true),
        clientIdentifier: () async => 'device',
        clientsById: () => {
          for (final s in servers)
            if (s.online) s.id: s,
        },
        serversFor: () => [
          for (final s in servers) (serverId: ServerId(s.id), backend: s.backend, client: s, online: s.online),
        ],
        cache: PlexApiCache.instance,
      );
    await pumpEventQueue();
  }

  /// What a screen does with the cards in view.
  Future<void> look() async {
    for (final entry in provider.entries) {
      if (entry.availability == WatchlistAvailability.unknown) await provider.resolveAvailability(entry);
    }
  }

  Future<void> open(List<_Server> now, {List<WatchlistEntry>? entries}) async {
    servers = now;
    await serversChanged();
    provider.repository = WatchlistRepository(
      sources: [
        _Source(entries ?? [_entry()]),
      ],
    );
    await provider.load();
    await look();
  }

  String? found() => provider.entries.single.lastKnownMatch?.serverId;

  group('kijklijst', () {
    test('a title on a server that is added is found, on screen and after a reload', () async {
      await open([_Server('a')]);
      expect(provider.entries.single.availability, WatchlistAvailability.notFound);

      servers.add(_Server('b', holds: true));
      await serversChanged();
      await look();
      expect(found(), 'b');

      await provider.load();
      await look();
      expect(found(), 'b');
    });

    test('a miss kept from before the server was added is not trusted either', () async {
      await open([_Server('a')]);
      provider.dispose();

      provider = WatchlistProvider(snapshots: WatchlistSnapshotStore(cache: PlexApiCache.instance));
      await open([_Server('a'), _Server('b', holds: true)]);
      expect(found(), 'b');
    });

    test('opened before any server was there', () async {
      await open([]);
      servers = [_Server('a', holds: true)];
      await serversChanged();
      await look();
      expect(found(), 'a');
    });

    test('a server that is removed takes its match along, and another copy takes its place', () async {
      final first = _Server('a', holds: true);
      await open([first, _Server('b', holds: true)]);
      expect(found(), 'a');

      servers.remove(first);
      await serversChanged();
      await look();
      expect(found(), 'b');
    });

    test('a removed server keeps a title that is downloaded', () async {
      final first = _Server('a', holds: true);
      provider.hasDownload = (key) => key == 'a:on-a';
      await open([first, _Server('b')]);
      servers.remove(first);
      await serversChanged();
      await look();
      expect(provider.isPlayable(provider.entries.single), isTrue);
    });

    test('a server that is only out of reach keeps its match', () async {
      final only = _Server('a', holds: true);
      await open([only]);
      only.online = false;
      await serversChanged();
      await look();
      expect(found(), 'a');
      expect(provider.isPlayable(provider.entries.single), isFalse);
      only.online = true;
      await serversChanged();
      expect(provider.isPlayable(provider.entries.single), isTrue);
      expect(only.lookups, 1);
    });

    test('a server that is back is asked for what it missed', () async {
      final away = _Server('b', holds: true)..online = false;
      await open([_Server('a'), away]);
      expect(provider.entries.single.coverageComplete, isFalse);

      away.online = true;
      await serversChanged();
      await look();
      expect(found(), 'b');
    });

    test('a server that comes while the lookup is out is asked as well', () async {
      final slow = _Server('a')..hold = Completer<void>();
      servers = [slow];
      await serversChanged();
      provider.repository = WatchlistRepository(
        sources: [
          _Source([_entry()]),
        ],
      );
      await provider.load();
      final looking = look();
      await pumpEventQueue();

      servers = [slow, _Server('b', holds: true)];
      await serversChanged();
      slow.hold!.complete();
      await looking;
      expect(found(), 'b');
    });

    test('an answer of one profile is not used for the next', () async {
      await open([_Server('a')]);
      profile = 'p2';
      final next = _Server('a', holds: true);
      await open([next]);
      expect(next.lookups, 1);
      expect(found(), 'a');
    });

    test('a server that keeps dropping out costs one round of lookups', () async {
      final steady = _Server('a');
      final shaky = _Server('b')..online = false;
      await open([steady, shaky], entries: [for (var i = 0; i < 20; i++) _entry('t$i')]);
      expect(steady.lookups, 20);

      for (var i = 0; i < 10; i++) {
        shaky.online = !shaky.online;
        await serversChanged();
        await look();
      }
      expect(shaky.lookups, 20, reason: 'once per title');
      expect(steady.lookups, 40, reason: 'once with the other away and once with both there');
    });

    test('one that also fails every lookup costs a round for each return, not more', () async {
      final steady = _Server('a');
      final shaky = _Server('b')
        ..online = false
        ..fails = true;
      await open([steady, shaky], entries: [for (var i = 0; i < 20; i++) _entry('t$i')]);
      for (var i = 0; i < 10; i++) {
        shaky.online = !shaky.online;
        await serversChanged();
        await serversChanged();
        await look();
        await look();
      }
      expect(shaky.lookups, 5 * 20);
      expect(steady.lookups, 20 + 5 * 20);
    });

    test('nor does it make the list on screen flicker', () async {
      final shaky = _Server('b');
      await open([_Server('a'), shaky]);
      for (var i = 0; i < 4; i++) {
        shaky.online = !shaky.online;
        await serversChanged();
        expect(provider.entries.single.availability, WatchlistAvailability.notFound);
      }
    });
  });

  group('the servers a title is asked for on', () {
    late MultiServerManager manager;
    late MultiServerProvider multiServer;

    setUp(() {
      manager = MultiServerManager();
      multiServer = MultiServerProvider(manager, DataAggregationService(manager));
      manager.debugRegisterClientForTesting(_Server('a'));
      multiServer.setVisibleServerIds({'a'});
    });
    tearDown(() => multiServer.dispose());

    Future<bool> missIsComplete() async {
      final resolver = WatchlistAvailabilityResolver(
        serversFor: () => watchlistServersOf(multiServer),
        cache: PlexApiCache.instance,
        profileId: 'p1',
      );
      return (await resolver.resolve(_entry())).coverageComplete;
    }

    test('include one that never connected, so a miss without it is not final', () async {
      multiServer.setExpectedVisibleServerIds({'a', 'never'});
      expect(await missIsComplete(), isFalse);
    });

    test('but not a local folder or share, which cannot be asked', () async {
      multiServer
        ..localSourceIds = {'folder'}
        ..setExpectedVisibleServerIds({'a', 'folder'});
      expect(await missIsComplete(), isTrue);
    });
  });

  group('source picker', () {
    const mist = MediaIdentity(guid: 'plex://movie/mist', title: 'Mist', kind: MediaKind.movie);
    var hidden = <String>{};
    var clock = DateTime.utc(2026, 12, 26, 12);

    setUp(() {
      hidden = {};
      clock = DateTime.utc(2026, 12, 26, 12);
    });

    Future<List<String?>> sources() async {
      final resolver = SourceAllResolver(
        profileId: profile,
        serversFor: () => [
          for (final s in servers)
            (
              serverId: ServerId(s.id),
              backend: s.backend,
              client: s.online ? s : null,
              online: s.online,
              hasAuthError: false,
            ),
        ],
        hiddenLibraryKeysFor: () => hidden,
        cache: PlexApiCache.instance,
        now: () => clock,
      );
      final answer = await resolver.resolveAllSourcesForGroup(mist);
      return [for (final item in answer.items) item.serverId];
    }

    test('a server that is added gets its row', () async {
      servers = [_Server('a', holds: true)];
      expect(await sources(), ['a']);
      servers.add(_Server('b', holds: true));
      expect(await sources(), ['a', 'b']);
    });

    test('a server that is removed loses its row', () async {
      servers = [_Server('a', holds: true), _Server('b', holds: true)];
      expect(await sources(), ['a', 'b']);
      servers.removeAt(0);
      expect(await sources(), ['b']);
    });

    test('a server that is back gets its row, and dropping out again costs nothing on its own', () async {
      final shaky = _Server('b', holds: true)..online = false;
      servers = [_Server('a', holds: true), shaky];
      expect(await sources(), ['a']);
      shaky.online = true;
      expect(await sources(), ['a', 'b']);
      expect(await sources(), ['a', 'b']);
      expect(shaky.lookups, 1);
    });

    test('a server that failed halfway is asked the next time', () async {
      final shaky = _Server('b', holds: true)..fails = true;
      servers = [_Server('a', holds: true), shaky];
      expect(await sources(), ['a']);
      shaky.fails = false;
      expect(await sources(), ['a', 'b']);
    });

    test('an applied catalogue without the title is asked again after six hours, not on every open', () async {
      final applied = _AppliedServer('ps');
      servers = [_Server('a', holds: true), applied];
      expect(await sources(), ['a']);
      clock = clock.add(const Duration(hours: 5));
      expect(await sources(), ['a']);
      expect(applied.lookups, 1);
      clock = clock.add(const Duration(hours: 2));
      expect(await sources(), ['a']);
      expect(applied.lookups, 2);
    });

    test('a library that is hidden and shown again', () async {
      servers = [_Server('a', holds: true)];
      expect(await sources(), ['a']);
      hidden = {'a:2'};
      expect(await sources(), ['a']);
      expect(servers.single.lookups, 2, reason: 'another set of libraries is another question');
      hidden = {};
      expect(await sources(), ['a']);
      expect(servers.single.lookups, 2);
    });
  });
}
