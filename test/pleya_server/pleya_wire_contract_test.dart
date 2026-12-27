import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/models/pleya_server/pleya_wire.dart';
import 'package:pleya/models/pleya_server/pleya_wire_activity.dart';
import 'package:pleya/models/pleya_server/pleya_wire_companion.dart';
import 'package:pleya/models/pleya_server/pleya_wire_library.dart';
import 'package:pleya/models/pleya_server/pleya_wire_lists.dart';
import 'package:pleya/models/pleya_server/pleya_wire_playback.dart';
import 'package:pleya/services/pleya_server_client.dart' show pleyaWatchHistoryFromJson;
import 'package:pleya/services/memory/memory_sync_models.dart';

/// The Dart wire types are a hand transcription of
/// `docs/pleya-protocol/v1/openapi.yaml`, so the only thing that keeps them
/// honest is reading the same fixtures the contract validator reads.
///
/// `scripts/check_protocol.sh` proves the fixtures match the schema and
/// `pleya_server/scripts/verify-protocol.sh` proves a running server matches
/// it too. This test closes the third side: the client parses what both of
/// those bless. All three read `examples/manifest.json`, so a fixture added on
/// one side cannot go unchecked on another.
void main() {
  final examples = Directory('docs/pleya-protocol/v1/examples');

  Map<String, dynamic> load(String file) =>
      jsonDecode(File('${examples.path}/$file').readAsStringSync()) as Map<String, dynamic>;

  final manifest = load('manifest.json');
  final fixtures = (manifest['fixtures'] as List).cast<Map<String, dynamic>>();

  /// Schemas no Dart type reads in this phase. Listing them rather than
  /// skipping them silently means the phase that adds one has to remove a line,
  /// not discover a hole.
  ///
  /// It was empty after PS-4 and is not empty after PS-9. The eight schemas
  /// below all belong to the management surface: creating a household member,
  /// setting their library permissions, and looking at or ending the sessions
  /// of a device. PS-9 deliberately ships that as an API plus a documented
  /// `curl` recipe and no screen at all (DEC-121); the screen is PS-11A, and
  /// building a Dart type for a response nothing renders would be exactly the
  /// kind of pulled-forward work the phase rules forbid.
  ///
  /// The app's own side of PS-9 is not deferred and is tested elsewhere:
  /// `capabilities.sessions` in `pleya_wire_contract_test` below, and the
  /// device fields on login in `pleya_server_sessions_test.dart`.
  const deferredSchemas = <String>{
    // Beheer, geen Flutter-consument tot S10.
    // Venster 3, B5 en S22.5: dekking, aandachtslijst en correcties van de
    // metadata. De app toont geen beheer; het correctiescherm is van het web.
    // S18.5: het beheer van omzetsessies is een beheerscherm (S10, scherm 37).
    'TranscodeSessionList',
    // S20: de geschiedenispagina is een scherm voor later; favorieten, waardering
    // en spoorvoorkeur hebben wel een lezer.
    'HistoryPage',
    'MetadataCoverage',
    'MetadataAlternative',
    'MetadataAttentionState',
    'MetadataAttention',
    'MetadataAttentionList',
    'SetMetadataMatchRequest',
    'MetadataMatchState',
    'MetadataMatch',
    // Additief metadata-venster: adminstatus is voor het web, geen Flutter-UI.
    'MetadataMatchStatus',
    // Task6 veldeditor is admin Web-only; geen Flutter-editor in deze slice.
    'MetadataFields',
    'MetadataOverridesRequest',
    // Artworkbeheer blijft Web-only; gewone Item-artwork wordt wel gelezen.
    'ArtworkCandidates',
    'ArtworkSelection',
    'ArtworkSelectionRequest',
    // S4.6-cachebeheer is Web-only; deze routes hebben geen Dart-consument.
    'ArtworkCacheStats',
    'ArtworkCachePurgeRequest',
    // Task5 search/details are admin Web-only; the Flutter wire ignores them.
    'MetadataSearchResults',
    'MetadataCandidateDetails',
    'Scan',
    'Job',
    'UserList',
    'CreateUserRequest',
    'UpdateUserRequest',
    'PermissionsRequest',
    'LibraryPermissionList',
    'Session',
    'SessionList',
    // S1.2 adds the server settings surface. Same reasoning as the eight
    // above: the screen that reads it is the web admin (S10), and the Flutter
    // app has no settings-of-the-server page in this slice.
    'Settings',
    // S1.3 adds the server diagnostics surface. Same reasoning again, and one
    // more on top: an environment listing and a log tail belong on an admin
    // screen and nowhere near a living-room client. `ServerDetail` is *not*
    // deferred, because the app already reads it; the eight admin-only fields
    // it grew are optional, so the existing type keeps parsing both fixtures.
    'ServerEnvironment',
    'ServerLog',
    'ConnectivityCheck',
    // S1.4 adds the running-streams overview. Same reasoning once more: it
    // answers "who is watching right now on which device", which is an admin
    // screen (S10) and not something a living-room client renders.
    //
    // `GET /users/me` is intentionally not deferred: sign-in reads `User.id`
    // to keep two accounts on one server in separate connection rows.
    'StreamSessionList',
    // S1.5 adds API tokens and the audit log. Both belong to the same web admin
    // screen (S10.6 for the token list, S10.5 for diagnostics), and an agent
    // credential is by definition not something a living-room client mints.
    //
    // `SessionList` was already deferred above, so the two new fields on
    // `Session` (`kind` and `scope`) add no line here; the slice that builds a
    // session screen in the app is the one that removes that entry.
    'ApiTokenList',
    'ApiTokenCreated',
    'AuditPage',
    // S1.6 adds `server_name` to the setup body (protocol window 1, row 10).
    // There is no Dart type for it to defer *from*: `completeSetup` in
    // `pleya_server_auth_service.dart` composes the body as a literal map, so
    // this fixture has nothing to parse it. Naming the schema here rather than
    // leaving it out of the manifest keeps the hole visible; the phase that
    // gives the app a typed setup request, or a setup screen that names the
    // server, is the one that removes this line. On web the field belongs to
    // the setup wizard, which is slice S11.
    'SetupRequest',
    // S2.2 adds admin CRUD on /libraries. Same reasoning as SetupRequest: the
    // app has no request type to defer *from*, because it never creates,
    // edits or deletes a library. That is a web admin screen (S9), not a
    // living-room client. `Library` itself is *not* deferred: `PleyaLibrary`
    // already exists (`LibraryList` reads it), and the three admin-only
    // fields it grew are optional, so the existing type keeps parsing both
    // the plain and the admin fixture, the same reasoning `ServerDetail` used
    // above.
    'CreateLibraryRequest',
    'UpdateLibraryRequest',
    'DeleteLibraryRequest',
    // S25 adds backups and restore (protocol window 7). The screen that reads
    // them is screen 35 (S25.6), on the web admin first; until that slice
    // builds a Dart type there is nothing to parse them, and a living-room
    // client has no business restoring a server.
    'Backup',
    'BackupList',
    // Write-only memory requests are constructed by the transport, whose tests
    // assert their closed body; the client never parses a request from the server.
    'MemoryReplace',
    'MemoryClear',
    // Outbound map: playback_sources_test compares the actual public-client request with this fixture.
    'PlaybackPlanRequest',
    // G1 (Roadmap C-05/S16): operations en akkoord. Het akkoordscherm is van
    // Pleya Web; de app werkt in tokenmodus en heeft geen akkoordscherm.
    'ManagementCapabilityList',
    'PrepareOperationRequest',
    'Operation',
    'OperationPage',
    'ApproveOperationRequest',
    'OperationApprovalOptions',
    'PasskeyList',
    'PasskeyRegistrationStartRequest',
  };

  final parsers = <String, void Function(Map<String, dynamic>)>{
    'Info': (json) {
      final info = PleyaInfo.fromJson(json);
      expect(info.major, 1);
      expect(info.serverId, isNotEmpty);
    },
    // A request the app writes, not a response it reads. The fixture pins the
    // two keys the session sends (17d.6); the body is closed on the server.
    'RefreshRequest': (json) {
      const known = <String>{'refresh_token', 'attempt_id', 'credential_mode'};
      expect(json.keys.where((key) => !known.contains(key)), isEmpty);
      final attempt = json['attempt_id'];
      if (attempt != null) expect(attempt, matches(RegExp(r'^[A-Za-z0-9_-]{22,128}$')));
    },
    'ServerDetail': (json) => PleyaServerDetail.fromJson(json),
    'MemorySnapshot': (json) => MemorySyncSnapshot.fromJson(json),
    'TrackPreference': (json) {
      final pref = PleyaTrackPreference.fromJson(json);
      expect(pref.subtitleMode, anyOf(isNull, 'off', 'on', 'forced'));
    },
    'Download': (json) {
      final download = PleyaDownload.fromJson(json);
      expect(download.isReady, download.sha256 != null, reason: 'a digest exists exactly when the file is ready');
    },
    'DownloadList': (json) {
      for (final row in (json['items'] as List).cast<Map<String, dynamic>>()) {
        PleyaDownload.fromJson(row);
      }
    },
    'PlaybackPlan': (json) {
      final plan = PleyaPlaybackPlan.fromJson(json);
      expect(plan.deliveryMode, isNotNull);
      final direct = plan.deliveryMode == PleyaDeliveryMode.directPlay;
      expect(plan.sessionId == null, direct, reason: 'only a converted delivery has a session');
      expect(plan.seekable, direct, reason: 'a converted delivery is not seekable by range');
      expect(plan.reason.code, plan.reasons.first.code);
    },
    'Facets': (json) {
      final facets = PleyaFacets.fromJson(json);
      expect(facets.genres.map((g) => g.value), contains('Drama'));
      expect(facets.years.first.value, '2023', reason: 'years arrive as text, newest first');
      expect(facets.resolutions.first.value, 'uhd');
      expect(facets.unwatched + facets.inProgress + facets.watched, greaterThan(0));
    },
    'TokenPair': (json) => PleyaTokenPair.fromJson(json),
    'User': (json) => PleyaUser.fromJson(json),
    'StreamToken': (json) => PleyaStreamToken.fromJson(json),
    'CompanionTicket': (json) {
      final ticket = PleyaCompanionTicket.fromJson(json);
      expect(ticket.ticket, startsWith('plc1.'));
    },
    'CompanionTicketRequest': (json) {
      expect(PleyaCompanionTicket.request(json['device_key'] as String), json);
    },
    'ErrorEnvelope': (json) => PleyaError.fromJson(json),
    'LibraryList': (json) => PleyaLibrary.listFromJson(json),
    'Library': (json) => PleyaLibrary.fromJson(json),
    'Item': (json) => PleyaItem.fromJson(json),
    'ItemActivity': (json) => PleyaItemActivity.fromJson(json),
    'ActivitySharing': (json) => PleyaActivitySharing.fromJson(json),
    'ActivitySharingRequest': (json) {
      expect(PleyaActivitySharing.fromJson(json).toRequest(), json);
    },
    'ItemPage': (json) => PleyaItemPage.fromJson(json),
    'UserState': (json) => PleyaUserState.fromJson(json),
    'WatchStatePage': (json) => PleyaWatchStateEntry.pageFromJson(json),
    'StreamSession': (json) => PleyaStreamSession.fromJson(json),
    // DEC-143: Big P reads it for watch_stats over a period.
    'WatchHistory': (json) {
      final history = pleyaWatchHistoryFromJson(json);
      expect(history.items, hasLength((json['items'] as List).length), reason: 'every row has a timestamp');
      expect(history.items.where((w) => w.seriesId != null), isNotEmpty);
    },
    'Collection': (json) {
      final collection = PleyaCollection.fromJson(json);
      expect(collection.id, json['id']);
      expect(collection.visibility?.wire, json['visibility']);
      expect(collection.sharedWith, hasLength((json['shared_with'] as List? ?? const []).length));
    },
    'CollectionPage': (json) {
      final page = PleyaListPage.fromJson(json, PleyaCollection.fromJson);
      expect(page.items, hasLength((json['items'] as List).length));
    },
    'Playlist': (json) => PleyaPlaylist.fromJson(json),
    'PlaylistPage': (json) {
      final page = PleyaListPage.fromJson(json, PleyaPlaylist.fromJson);
      expect(page.items, hasLength((json['items'] as List).length));
    },
    // The four request schemas are closed, so what the client writes has to be
    // exactly what the fixture holds.
    'CreateCollectionRequest': (json) => expect(PleyaCreateCollectionRequest.fromJson(json).toJson(), json),
    'UpdateCollectionRequest': (json) => expect(PleyaUpdateCollectionRequest.fromJson(json).toJson(), json),
    'CreatePlaylistRequest': (json) => expect(PleyaPlaylistTitleRequest.fromJson(json).toJson(), json),
    'UpdatePlaylistRequest': (json) => expect(PleyaPlaylistTitleRequest.fromJson(json).toJson(), json),
    'ListItemsRequest': (json) => expect(PleyaListItemsRequest.fromJson(json).toJson(), json),
    'ReplaceListItemsRequest': (json) => expect(PleyaReplaceListItemsRequest.fromJson(json).toJson(), json),
    'WatchStateEvent': (json) {
      // Round-trip: parse the fixture and write it back. That proves the type
      // reads the contract's shape and produces it, which is what matters for a
      // request body the server validates with a closed schema.
      final event = PleyaWatchStateEvent.fromJson(json);
      final written = event.toJson(ownership: true);
      expect(written['item_id'], json['item_id']);
      expect(written['session_id'], json['session_id']);
      expect(written['position_ms'], json['position_ms']);
      expect(written['explicit_action'], json['explicit_action']);
      if (json.containsKey('cause')) expect(written['cause'], json['cause']);
      if (json.containsKey('base_revision')) expect(written['base_revision'], json['base_revision']);
      if (json['backlog'] == true) expect(written['backlog'], isTrue);
      expect(written['copy'], json['copy']);
    },
  };

  group('every fixture in the manifest', () {
    test('is either parsed by a wire type or explicitly deferred', () {
      final schemas = {for (final fixture in fixtures) fixture['schema'] as String};
      final unhandled = schemas.difference(parsers.keys.toSet()).difference(deferredSchemas);
      expect(
        unhandled,
        isEmpty,
        reason: 'a schema appeared in the manifest that no Dart type reads and no phase deferred',
      );
    });

    test('covers the 177 fixtures the contract ships', () {
      expect(fixtures, hasLength(177));
    });

    for (final fixture in fixtures) {
      final file = fixture['file'] as String;
      final schema = fixture['schema'] as String;
      if (deferredSchemas.contains(schema)) continue;
      test('$file parses as $schema', () {
        parsers[schema]!(load(file));
      });
    }
  });

  group('Collection visibility', () {
    test('an unknown value parses to null and is never sent back', () {
      final collection = PleyaCollection.fromJson({...load('collection.json'), 'visibility': 'family'});
      expect(collection.visibility, isNull);
      expect(const PleyaUpdateCollectionRequest(title: 'Nieuw').toJson(), {'title': 'Nieuw'});
    });
  });

  group('ItemActivity', () {
    test('a season or show aggregate keeps every field the fixture carries', () {
      final items = PleyaItemActivity.fromJson(load('item_activity.json')).items;
      expect(items, hasLength(2));
      final sanne = items.first;
      expect(sanne.username, 'sanne');
      expect(sanne.initials, 'S');
      expect(sanne.isSelf, isFalse);
      expect(sanne.lastWatchedAt, DateTime.utc(2026, 10, 29, 20, 42));
      expect(sanne.playCount, 6);
      expect(sanne.completedItems, 5);
      expect(items.last.isSelf, isTrue);
      expect(items.last.initials, 'AB');
    });

    test('an entry that misses a required field is a contract violation', () {
      final broken = {
        'items': [
          {'user_id': 'x', 'username': 'sam'},
        ],
      };
      expect(() => PleyaItemActivity.fromJson(broken), throwsA(isA<PleyaWireFormatException>()));
    });
  });

  group('Info', () {
    test('refresh_attempt is read from capabilities and is off when absent', () {
      expect(PleyaInfo.fromJson(load('info_refresh_attempt.json')).capabilities.refreshAttempt, isTrue);
      final without = load('info_refresh_attempt.json');
      (without['capabilities'] as Map<String, dynamic>).remove('refresh_attempt');
      expect(PleyaInfo.fromJson(without).capabilities.refreshAttempt, isFalse);
    });

    test('capabilities read exactly what the server sent', () {
      final info = PleyaInfo.fromJson(load('info.json'));
      expect(info.capabilities.browse, isTrue);
      expect(info.capabilities.search, isTrue);
      expect(info.capabilities.artwork, isTrue);
      expect(info.capabilities.watchState, isTrue);
      expect(info.capabilities.playbackPlan, isFalse);
      expect(info.capabilities.transcode, isFalse);
      expect(info.capabilities.users, isFalse);
    });

    test('a PS-9 server advertises users and sessions', () {
      final info = PleyaInfo.fromJson(load('info_ps9.json'));
      expect(info.capabilities.users, isTrue);
      expect(info.capabilities.sessions, isTrue);
      // And the phases that come later are still off, so the flag genuinely
      // negotiates rather than being read as "new server, everything on".
      expect(info.capabilities.playbackPlan, isFalse);
      expect(info.capabilities.transcode, isFalse);
      expect(info.capabilities.downloads, isFalse);
    });

    test('a PS-4 server says no to sessions, so the device fields stay off the wire', () {
      final info = PleyaInfo.fromJson(load('info_ps4.json'));
      expect(info.capabilities.sessions, isFalse);
    });

    test('an S1.6 server still parses, though the app reads neither new flag', () {
      // `administration` and `mcp` are for the web admin (S10) and the MCP
      // layer (S16); the Flutter client has no screen for either, so
      // `PleyaCapabilities` deliberately gains no field here. What this proves
      // is the other half of that decision: the two flags plus
      // `server.setup_accepts_name` do not break the type that does read this
      // response. A wire model that choked on an unknown field would make every
      // later capability a breaking change.
      final info = PleyaInfo.fromJson(load('info_administration.json'));
      expect(info.major, 1);
      expect(info.capabilities.users, isTrue);
      expect(info.capabilities.sessions, isTrue);
      expect(info.capabilities.transcode, isFalse);
      expect(info.capabilities.artworkSizes, isTrue);
    });

    test('filters is read from the server and off by default', () {
      expect(PleyaInfo.fromJson(load('info_administration.json')).capabilities.filters, isTrue);
      expect(PleyaInfo.fromJson(load('info.json')).capabilities.filters, isFalse);
      expect(PleyaCapabilities.unknown.filters, isFalse);
    });

    test('item_activity is read from the server and off by default', () {
      expect(PleyaInfo.fromJson(load('info_item_activity.json')).capabilities.itemActivity, isTrue);
      expect(PleyaInfo.fromJson(load('info.json')).capabilities.itemActivity, isFalse);
      expect(PleyaInfo.fromJson(load('info_administration.json')).capabilities.itemActivity, isFalse);
      expect(PleyaCapabilities.unknown.itemActivity, isFalse);
    });

    test('stream_session_end is read from the server and off by default', () {
      final info = load('info.json');
      final capabilities = info['capabilities'] as Map<String, dynamic>;
      expect(PleyaCapabilities.fromJson({...capabilities, 'stream_sessions': true}).streamSessionEnd, isFalse);
      expect(PleyaCapabilities.fromJson({...capabilities, 'stream_session_end': true}).streamSessionEnd, isTrue);
      expect(PleyaCapabilities.unknown.streamSessionEnd, isFalse);
    });

    test('watch_state_copy is read from the server and off by default', () {
      expect(PleyaInfo.fromJson(load('info_watch_state_copy.json')).capabilities.watchStateCopy, isTrue);
      expect(PleyaInfo.fromJson(load('info.json')).capabilities.watchStateCopy, isFalse);
      expect(PleyaCapabilities.unknown.watchStateCopy, isFalse);
    });

    test('artwork_sizes is off unless the server says so', () {
      expect(PleyaInfo.fromJson(load('info.json')).capabilities.artworkSizes, isFalse);
      expect(PleyaCapabilities.unknown.artworkSizes, isFalse);
    });

    test('the pre-connection default claims nothing at all', () {
      const unknown = PleyaCapabilities.unknown;
      expect(unknown.browse, isFalse);
      expect(unknown.search, isFalse);
      expect(unknown.artwork, isFalse);
      expect(unknown.watchState, isFalse);
    });

    test('an absent optional capability reads as false, not as missing', () {
      final capabilities = PleyaCapabilities.fromJson(const {
        'browse': true,
        'search': true,
        'artwork': true,
        'watch_state': false,
      });
      expect(capabilities.transcode, isFalse);
      expect(capabilities.downloads, isFalse);
      expect(capabilities.realtime, isFalse);
    });

    test('setup_required survives, because it decides which flow runs first', () {
      expect(PleyaInfo.fromJson(load('info_setup_required.json')).auth.setupRequired, isTrue);
      expect(PleyaInfo.fromJson(load('info.json')).auth.setupRequired, isFalse);
    });

    test('an unknown auth method is kept rather than dropped or fatal', () {
      final auth = PleyaAuthInfo.fromJson(const {
        'methods': ['password', 'webauthn'],
        'setup_required': false,
      });
      expect(auth.methods, ['password', 'webauthn']);
      expect(auth.supportsPassword, isTrue);
    });
  });

  group('unknown-safe enums', () {
    test('an unknown item kind parses to null instead of throwing', () {
      final json = load('item_movie.json')..['kind'] = 'concert';
      expect(PleyaItem.fromJson(json).kind, isNull);
    });

    test('a page drops items of an unknown kind and keeps the rest', () {
      final json = load('library_items_page.json');
      final items = (json['items'] as List).cast<Map<String, dynamic>>();
      final extended = Map<String, dynamic>.from(json)
        ..['items'] = [
          ...items,
          {...items.first, 'id': 'unknown-kind-1', 'kind': 'concert'},
        ];
      final page = PleyaItemPage.fromJson(extended);
      expect(page.items, hasLength(items.length + 1));
      expect(page.knownItems, hasLength(items.length));
    });

    test('an unknown library kind parses to null instead of throwing', () {
      expect(PleyaLibraryKind.tryParse('music'), isNull);
      expect(PleyaLibraryKind.tryParse('movies'), PleyaLibraryKind.movies);
    });

    test('an unknown subtitle format parses to null instead of throwing', () {
      expect(PleyaSubtitleFormat.tryParse('teletext'), isNull);
      expect(PleyaSubtitleFormat.tryParse('srt'), PleyaSubtitleFormat.srt);
    });
  });

  group('closed enums', () {
    test('sort keys spell descending with a leading minus and nothing else', () {
      expect(PleyaSortKey.title.query(descending: false), 'title');
      expect(PleyaSortKey.title.query(descending: true), '-title');
      expect(PleyaSortKey.addedAt.query(descending: true), '-added_at');
      expect(PleyaSortKey.year.query(descending: false), 'year');
    });

    test('hub ids are the three the contract defines', () {
      expect(PleyaHubId.values.map((hub) => hub.wire), ['recently_added', 'continue_watching', 'next_up']);
    });
  });

  group('pagination', () {
    test('a cursor page reports more, a last page does not', () {
      expect(PleyaItemPage.fromJson(load('library_items_page.json')).hasMore, isTrue);
      expect(PleyaItemPage.fromJson(load('library_items_last_page.json')).hasMore, isFalse);
    });

    test('an empty hub is an empty page and not an error', () {
      final page = PleyaItemPage.fromJson(load('hub_continue_watching_empty.json'));
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
      expect(page.totalEstimate, 0);
    });

    test('no hits is an empty list, per the contract', () {
      expect(PleyaItemPage.fromJson(load('search_empty.json')).items, isEmpty);
    });
  });

  group('items', () {
    test('a movie carries its versions, streams and watch position', () {
      final item = PleyaItem.fromJson(load('item_movie.json'));
      expect(item.kind, PleyaItemKind.movie);
      expect(item.versions, hasLength(1));
      expect(item.versions.single.videoStreams, hasLength(1));
      expect(item.versions.single.audioStreams.single.channels, 6);
      expect(item.versions.single.subtitleStreams, hasLength(2));
      expect(item.userState?.positionMs, 1830000);
      expect(item.userState?.watched, isFalse);
      expect(item.artwork.posterId, isNotNull);
      expect(item.artwork.backdropId, isNull);
    });

    test('an external subtitle has a url and no index, embedded is the reverse', () {
      final item = PleyaItem.fromJson(load('item_movie.json'));
      final subtitles = item.versions.single.subtitleStreams;
      final external = subtitles.firstWhere((s) => s.isExternal);
      final embedded = subtitles.firstWhere((s) => !s.isExternal);
      expect(external.url, isNotNull);
      expect(external.index, isNull);
      expect(embedded.url, isNull);
      expect(embedded.index, isNotNull);
    });

    test('three editions of one title stay three versions', () {
      final item = PleyaItem.fromJson(load('item_movie_with_edition.json'));
      expect(item.versions.map((v) => v.edition), ["Theatrical Cut", "Final Cut", "Director's Cut"]);
      expect(item.versions.map((v) => v.fileCount), [1, 1, 2]);
    });

    test('a show carries episode counts and no versions', () {
      final item = PleyaItem.fromJson(load('item_show.json'));
      expect(item.kind, PleyaItemKind.show);
      expect(item.childCount, 9);
      expect(item.episodeCount, 208);
      expect(item.watchedEpisodeCount, 41);
      expect(item.versions, isEmpty);
      expect(item.userState, isNull);
    });

    test('an episode carries its parent and its number', () {
      final item = PleyaItem.fromJson(load('item_episode.json'));
      expect(item.kind, PleyaItemKind.episode);
      expect(item.parentId, isNotNull);
      expect(item.index, 9);
      expect(item.userState?.watched, isTrue);
    });

    test('added_at parses as UTC, not as local time', () {
      final item = PleyaItem.fromJson(load('item_movie.json'));
      expect(item.addedAt.isUtc, isTrue);
      expect(item.addedAt, DateTime.utc(2026, 6, 18, 21, 34, 2));
    });
  });

  group('errors', () {
    test('the code is machine-readable and the domain falls out of it', () {
      final error = PleyaError.fromJson(load('error_not_found.json'));
      expect(error.code, 'library.not_found');
      expect(error.domain, 'library');
      expect(error.retryable, isFalse);
    });

    // Window 1 widens the error domain to seven (DEC-135 and DEC-136). The
    // compatibility argument under that decision is a claim about this class:
    // the code is carried as a String and nothing branches on the domain. A
    // claim about code belongs in a test, not only in the decision.
    test('a domain the client has never seen parses like any other code', () {
      final internal = PleyaError.fromJson(load('error_server_internal.json'));
      expect(internal.code, 'server.internal');
      expect(internal.domain, 'server');
      expect(internal.retryable, isFalse);
      expect(internal.details?['request_id'], isA<String>());

      final invalid = PleyaError.fromJson(load('error_settings_invalid_value.json'));
      expect(invalid.code, 'settings.invalid_value');
      expect(invalid.domain, 'settings');
      expect(invalid.details?['field'], 'access_token_ttl');

      // The only domain test in the app is startsWith('auth.') in
      // pleya_server_auth_service.dart. Neither new domain may trip it.
      for (final error in [internal, invalid]) {
        expect(error.code.startsWith('auth.'), isFalse);
      }
    });

    test('a rate limit is retryable and says how long to wait', () {
      final error = PleyaError.fromJson(load('error_rate_limited.json'));
      expect(error.retryable, isTrue);
      expect(error.retryAfterMs, 30000);
    });

    test('a body that is not an error envelope yields null, never an exception', () {
      expect(PleyaError.tryParse(const {'items': []}), isNull);
      expect(PleyaError.tryParse('<html>502 Bad Gateway</html>'), isNull);
      expect(PleyaError.tryParse(null), isNull);
    });
  });

  group('a broken response fails loudly', () {
    test('a missing required field throws instead of defaulting', () {
      final json = load('item_movie.json')..remove('title');
      expect(() => PleyaItem.fromJson(json), throwsA(isA<PleyaWireFormatException>()));
    });

    test('a required field of the wrong type throws instead of coercing', () {
      final json = load('item_movie.json')..['added_at'] = 1750000000;
      expect(() => PleyaItem.fromJson(json), throwsA(isA<PleyaWireFormatException>()));
    });

    test('a timestamp that will not parse throws instead of becoming now', () {
      final json = load('item_movie.json')..['added_at'] = 'yesterday';
      expect(() => PleyaItem.fromJson(json), throwsA(isA<PleyaWireFormatException>()));
    });

    test('an unknown response field is ignored, per compatibility rule 1', () {
      final json = load('item_movie.json')..['summary'] = 'A field PS-7 will add';
      expect(PleyaItem.fromJson(json).title, 'Grease');
    });
  });
}
