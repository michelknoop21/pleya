import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/libraries/folder_tree_view.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/notice_layer.dart';

class _Client implements MediaServerClient {
  bool strange = false;

  MediaItem _row(String id, MediaKind kind, String title) => MediaItem(
    id: id,
    backend: MediaBackend.plex,
    kind: kind,
    title: title,
    serverId: 'srv-1',
    backendFolderKey: '/library/sections/1/folder?parent=$id',
  );

  @override
  ServerId get serverId => ServerId('srv-1');
  @override
  String? get serverName => 'Home';
  @override
  MediaBackend get backend => MediaBackend.plex;
  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<List<MediaItem>> fetchLibraryFolders(String libraryId, {void Function(List<MediaItem>)? onPage}) async =>
      strange ? throw StateError('not a list') : [_row('2', MediaKind.folder, 'Series')];

  @override
  Future<List<MediaItem>> fetchFolderChildren(
    MediaItem folder, {
    String? libraryId,
    String? libraryTitle,
    void Function(List<MediaItem>)? onPage,
  }) async => strange ? throw StateError('not a list') : [_row('3', MediaKind.folder, 'Fog')];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<_Client> pump(WidgetTester tester, {bool strange = false}) async {
    final client = _Client()..strange = strange;
    final manager = MultiServerManager()..debugRegisterClientForTesting(client);
    final servers = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(servers.dispose);
    await tester.pumpWidget(
      TranslationProvider(
        child: ChangeNotifierProvider<MultiServerProvider>.value(
          value: servers,
          child: MaterialApp(
            theme: monoTheme(dark: true),
            builder: withNoticeLayer(),
            home: const Scaffold(
              body: CustomScrollView(
                slivers: [FolderTreeView(libraryKey: '1', serverId: 'srv-1')],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return client;
  }

  testWidgets('a library whose folders do not come says so, and shows them after a retry', (tester) async {
    final client = await pump(tester, strange: true);
    expect(find.text(t.common.retry), findsOneWidget);
    expect(find.text(t.libraries.noFoldersFound), findsNothing);

    client.strange = false;
    await tester.tap(find.text(t.common.retry));
    await tester.pump();
    await tester.pump();
    expect(find.text('Series'), findsOneWidget);
  });

  testWidgets('a folder that does not open leaves the tree, and opens the next time', (tester) async {
    final client = await pump(tester);
    client.strange = true;
    await tester.tap(find.text('Series'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Series'), findsOneWidget);
    expect(find.textContaining(t.libraries.folders), findsWidgets);

    client.strange = false;
    await tester.tap(find.text('Series'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Fog'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });
}
