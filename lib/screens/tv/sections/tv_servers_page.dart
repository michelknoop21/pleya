/// Instellingen ▸ Koppelingen ▸ Servers on TV, per the approved `servers-a`
/// layout. Until A-24c this was Mijn Pleya ▸ Servers; the page moved whole,
/// status-first dialog and all (LEESMIJ-v4, Servers parity).
///
/// The section this replaces mounted `ConnectionsSection` — the desktop
/// settings card — inside a TV page. The heading sat on the canonical inset
/// but the card 1.5% further in and its group label 2% further still, three
/// edges on one page, and the focused row was marked by
/// `kSettingsFocusBarWidth`'s 3px bar rather than the white ring the rest of
/// the product uses.
///
/// Same registry, same actions, same confirmations. What changes is that a
/// connection is a tile, and that a server tile says what the audit found
/// missing at a glance: which backend it is, whether it answered, and how much
/// it is carrying.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../automation/automation_ids.dart';
import '../../../automation/automation_node.dart';
import '../../../connection/connection.dart';
import '../../../connection/connection_registry.dart';
import '../../../focus/focus_memory_tracker.dart';
import '../../../focus/focusable_button.dart';
import '../../../i18n/strings.g.dart';
import '../../../navigation/tv/tv_content_route_registry.dart';
import '../../../profiles/active_profile_provider.dart';
import '../../../profiles/profile.dart';
import '../../../profiles/profile_management_gate.dart';
import '../../../providers/libraries_provider.dart';
import '../../../providers/multi_server_provider.dart';
import '../../../utils/dialogs.dart';
import '../../../widgets/tv/tv_menu_grid.dart';
import '../../../widgets/tv/tv_page_surface.dart';
import '../../settings/add_connection_screen.dart';
import '../../settings/add_pleya_server_screen.dart';
import '../../settings/connections_section.dart';
import '../../settings/pleya_share_host_screen.dart';

class TvServersPage extends StatefulWidget {
  const TvServersPage({super.key});

  @override
  State<TvServersPage> createState() => _TvServersPageState();
}

class _TvServersPageState extends State<TvServersPage> {
  final FocusMemoryTracker _nodes = FocusMemoryTracker(debugLabelPrefix: 'tvServers');

  /// Subscribed once, not per build: `watchConnections()` hands back a fresh
  /// stream each call, and building one inside `build` is the treadmill
  /// `ConnectionsSection` carries a comment about.
  Stream<List<Connection>>? _rows;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rows ??= context.read<ConnectionRegistry>().watchConnections();
  }

  @override
  void dispose() {
    _nodes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = context.select<ActiveProfileProvider, Profile?>((p) => p.active);
    final servers = context.watch<MultiServerProvider>();
    final libraries = context.watch<LibrariesProvider?>();
    final online = servers.onlineServerIds.toSet();
    final authErrors = servers.authErrorServerIds.toSet();

    return StreamBuilder<List<Connection>>(
      stream: _rows,
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <Connection>[];
        final pleyaServers = all.whereType<PleyaServerConnection>().toList();
        final localSources = all.where((c) => c is LocalFolderConnection || c is PleyaShareConnection).toList();

        return TvPageSurface(
          title: t.tvMyPleya.servers,
          automationInstance: 'servers',
          children: [
            TvMenuGrid(
              nodes: _nodes,
              columns: 2,
              automationInstance: 'servers',
              sections: [
                TvMenuSection(
                  label: t.connections.sectionTitle,
                  items: [
                    TvMenuItem(
                      key: 'servers_add',
                      icon: Symbols.add_link_rounded,
                      title: t.connections.addConnection,
                      subtitle: active == null
                          ? t.connections.addConnectionSubtitleNoProfile
                          : t.connections.addConnectionSubtitleScoped(displayName: active.displayName),
                      onSelect: _openAddConnection,
                    ),
                    TvMenuItem(
                      key: 'servers_share',
                      icon: Symbols.share_rounded,
                      title: t.pleyaShare.hostTitle,
                      subtitle: t.pleyaShare.hostDescription,
                      onSelect: _openPleyaShare,
                    ),
                  ],
                ),
                if (pleyaServers.isNotEmpty)
                  TvMenuSection(
                    label: t.connections.pleyaServers,
                    items: pleyaServers.map((server) {
                      // Backend identity, reachability and how much this
                      // one is carrying, on the line the audit found
                      // occupied by a host:port and nothing else.
                      // The rejection is known per server and was measured on
                      // the bound account. A second account on the same
                      // server has its own row and its own sign-in.
                      final rejected = authErrors.contains(server.serverId) && servers.isBoundPleyaConnection(server);
                      final status = _serverStatus(
                        server: server,
                        online: online.contains(server.serverId),
                        needsReauth: rejected,
                        libraryCount: libraries?.libraries.where((l) => l.serverId == server.serverId).length,
                      );
                      return TvMenuItem(
                        key: 'servers_server_${server.serverId}',
                        icon: Symbols.dns_rounded,
                        title: server.displayLabel,
                        value: status.join(' · '),
                        onSelect: () => _openStatus(
                          title: server.displayLabel,
                          lines: status,
                          removeLabel: t.connections.disconnectServer,
                          remove: () => _disconnect(server),
                          signInAgain: rejected ? () => _signInAgain(server) : null,
                        ),
                      );
                    }).toList(),
                  ),
                if (localSources.isNotEmpty)
                  TvMenuSection(
                    label: t.connections.localSources,
                    items: [
                      for (final source in localSources)
                        TvMenuItem(
                          key: 'servers_source_${source.id}',
                          icon: Symbols.folder_rounded,
                          title: source.displayLabel,
                          value: source.displaySubtitle,
                          onSelect: () => _openStatus(
                            title: source.displayLabel,
                            lines: [?source.displaySubtitle],
                            removeLabel: t.connections.removeSource,
                            remove: () => _removeSource(source),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  /// "Pleya-server · Online · 2 bibliotheken", trimmed of whatever this
  /// connection cannot answer for. The tile joins the parts on one line, the
  /// status surface gives each its own.
  List<String> _serverStatus({
    required PleyaServerConnection server,
    required bool online,
    required bool needsReauth,
    required int? libraryCount,
  }) => [
    t.connections.pleyaServers,
    if (needsReauth) t.connections.reauthRequired else if (online) t.common.online else t.common.offline,
    if (libraryCount != null && libraryCount > 0) t.tvMyPleya.libraryCount(count: libraryCount),
    server.userName,
  ];

  /// TVUX-56: Select on a tile that reads as identity and status opens exactly
  /// that. Removing is the other button, never the focused one, and still
  /// runs through [ConnectionsRemoval]'s own confirmation.
  Future<void> _openStatus({
    required String title,
    required List<String> lines,
    required String removeLabel,
    required Future<void> Function() remove,
    Future<void> Function()? signInAgain,
  }) async {
    // true removes, false closes, null (Menu) closes; signing in again is its
    // own answer so the three cannot be mixed up.
    final answer = await showScopedDialog<Object>(
      context: context,
      builder: (dialogContext) => AutomationNode(
        id: AutomationIds.serverStatus,
        role: 'dialog',
        label: title,
        child: AlertDialog(
          title: Text(title),
          content: Text(lines.join('\n')),
          actions: [
            FocusableButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: TextButton.styleFrom(foregroundColor: Theme.of(dialogContext).colorScheme.error),
                child: Text(removeLabel),
              ),
            ),
            // A rejected sign-in is why someone opens this surface, so the way
            // out of it holds the focus. Without it the only action here was
            // disconnecting, and getting back in meant adding the server again.
            if (signInAgain != null)
              _ServerSignInAgainButton(onPressed: () => Navigator.pop(dialogContext, _signInAgainAnswer)),
            FocusableButton(
              autofocus: signInAgain == null,
              onPressed: () => Navigator.pop(dialogContext, false),
              child: signInAgain == null
                  ? FilledButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(t.common.close))
                  : TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(t.common.close)),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (answer == _signInAgainAnswer) {
      await signInAgain?.call();
    } else if (answer == true) {
      await remove();
    }
  }

  static const _signInAgainAnswer = 'signInAgain';

  /// Opens the sign-in for [server] the way [_openAddConnection] opens its
  /// screen: through the shell when one is listening, so the top bar stays.
  Future<void> _signInAgain(PleyaServerConnection server) async {
    Widget builder(BuildContext _) => AddPleyaServerScreen(reauthConnection: server);
    final nested = openTvContentRoute(id: 'tvServersSignInAgain', builder: builder);
    if (nested == null) {
      await Navigator.push(context, MaterialPageRoute<void>(builder: builder));
    }
  }

  Future<void> _disconnect(PleyaServerConnection server) => ConnectionsRemoval.disconnectPleyaServer(context, server);

  Future<void> _removeSource(Connection source) => ConnectionsRemoval.removeLocalSource(context, source);

  // SYS-1e: `TvServersPage` is mounted as a nested route of the shell (from
  // Instellingen since A-24c, `tvMyPleyaNestedRoute` before), which
  // has no `Navigator` of its own, so a bare `Navigator.push` resolves to the
  // profile navigator above the shell and draws over the top bar entirely.
  // Same fix as SYS-1d's catalog opener: route through the shell when one is
  // listening, fall back to the plain push everywhere else (off TV, tests).
  Future<void> _openAddConnection() async {
    // Adding changes the active profile, so its PIN comes first.
    if (!await mayManageProfile(context, context.read<ActiveProfileProvider>().active) || !mounted) return;
    Widget builder(BuildContext _) => AddConnectionScreen(targetProfile: context.read<ActiveProfileProvider>().active);
    final nested = openTvContentRoute(id: 'tvServersAddConnection', builder: builder);
    if (nested == null) {
      unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: builder)));
    }
  }

  void _openPleyaShare() {
    Widget builder(BuildContext _) => const PleyaShareHostScreen();
    final nested = openTvContentRoute(id: 'tvServersShareHost', builder: builder);
    if (nested == null) {
      Navigator.push(context, MaterialPageRoute<void>(builder: builder));
    }
  }
}

class _ServerSignInAgainButton extends StatefulWidget {
  const _ServerSignInAgainButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_ServerSignInAgainButton> createState() => _ServerSignInAgainButtonState();
}

class _ServerSignInAgainButtonState extends State<_ServerSignInAgainButton> {
  final _focus = FocusNode(debugLabel: 'ServerStatus:SignInAgain');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AutomationNode(
    id: AutomationIds.serverStatusSignInAgain,
    role: 'button',
    label: t.connections.signInAgain,
    focusNode: _focus,
    child: FocusableButton(
      focusNode: _focus,
      autofocus: true,
      onPressed: widget.onPressed,
      child: FilledButton(onPressed: widget.onPressed, child: Text(t.connections.signInAgain)),
    ),
  );
}
