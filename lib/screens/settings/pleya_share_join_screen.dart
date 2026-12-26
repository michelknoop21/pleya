import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../i18n/strings.g.dart';
import '../../navigation/close_own_page.dart';
import '../../profiles/active_profile_provider.dart';
import '../../profiles/profile_management_gate.dart';
import '../../profiles/profile.dart';
import '../../profiles/profile_connection.dart';
import '../../providers/multi_server_provider.dart';
import '../../focus/focusable_text_field.dart';
import '../../focus/focusable_wrapper.dart';
import '../../services/pleya_share/pleya_share_channel.dart';
import '../../services/pleya_share/pleya_share_device_name.dart';
import '../../services/pleya_share/pleya_share_protocol.dart';
import '../../services/pleya_share/pleya_share_uri.dart';
import '../../widgets/focused_scroll_scaffold.dart';
import 'connection_persistence.dart';
import 'pleya_share_scan_screen.dart';
import '../../widgets/settings/settings_studio_theme.dart';

/// Guest side of Pleya Share: discover hosts on the LAN (or enter an IP),
/// enter the 6-digit code, pair, and register the host as a media source.
class PleyaShareJoinScreen extends StatefulWidget {
  final Profile? targetProfile;

  const PleyaShareJoinScreen({super.key, this.targetProfile});

  @override
  State<PleyaShareJoinScreen> createState() => _PleyaShareJoinScreenState();
}

class _PleyaShareJoinScreenState extends State<PleyaShareJoinScreen> {
  final _hostController = TextEditingController();
  final _codeController = TextEditingController();
  final _hostFocus = FocusNode(debugLabel: 'PleyaShareJoinHost');
  final _codeFocus = FocusNode(debugLabel: 'PleyaShareJoinCode');
  Future<List<DiscoveredShareHost>>? _discovery;
  int _selectedPort = PleyaShareProtocol.sharePort;
  bool _busy = false;
  bool _scanningSubnet = false;

  @override
  void initState() {
    super.initState();
    // The fields directly rather than through _refresh: there is no frame to
    // rebuild yet, so a setState before the first build has nothing to do.
    _scanningSubnet = false;
    _discovery = _discover();
  }

  @override
  void dispose() {
    _hostController.dispose();
    _codeController.dispose();
    _hostFocus.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _refresh() {
    setState(() {
      _scanningSubnet = false;
      _discovery = _discover();
    });
  }

  /// Beacons + gateway-probe first; when that comes up empty (hotspot AP
  /// isolation with a third-device host) fall through to a full subnet scan.
  Future<List<DiscoveredShareHost>> _discover() async {
    final viaBeacons = await PleyaShareChannel.discoverHosts();
    if (viaBeacons.isNotEmpty) return viaBeacons;
    if (mounted) setState(() => _scanningSubnet = true);
    try {
      return await PleyaShareChannel.scanSubnet();
    } finally {
      if (mounted) setState(() => _scanningSubnet = false);
    }
  }

  void _selectHost(DiscoveredShareHost host) {
    setState(() {
      _hostController.text = host.ip;
      _selectedPort = host.port;
    });
  }

  bool get _canConnect =>
      !_busy && _hostController.text.trim().isNotEmpty && RegExp(r'^\d{6}$').hasMatch(_codeController.text.trim());

  /// Open the camera, and on a scanned host QR autofill the form and pair in
  /// one step.
  Future<void> _scan() async {
    final result = await Navigator.of(
      context,
    ).push<PleyaSharePairUri>(settingsStudioRoute(context, (_) => const PleyaShareScanScreen()));
    if (result == null || !mounted || result.ips.isEmpty) return;
    setState(() {
      // Prefill so a failed attempt leaves a retryable form, but pair against
      // ALL advertised IPs — on a hotspot the first one is often unreachable.
      _hostController.text = result.ips.first;
      _selectedPort = result.port;
      _codeController.text = result.code;
    });
    await _connect(scanned: result);
  }

  Future<void> _connect({PleyaSharePairUri? scanned}) async {
    if (!_canConnect) return;
    setState(() => _busy = true);
    try {
      final deviceName = await pleyaShareDeviceName();
      final connection = scanned != null
          ? await PleyaShareChannel.pairAny(
              ips: scanned.ips,
              port: scanned.port,
              code: scanned.code,
              deviceName: deviceName,
              relayHostId: scanned.relayHostId,
              saltB64: scanned.saltB64,
            )
          : await PleyaShareChannel.pair(
              ip: _hostController.text.trim(),
              port: _selectedPort,
              code: _codeController.text.trim(),
              deviceName: deviceName,
            );
      if (!mounted) return;

      // Without a join row the binder never resumes this share on the next
      // launch — fall back to the first known profile if none is active.
      final activeProfiles = context.read<ActiveProfileProvider>();
      final profile = widget.targetProfile ?? activeProfiles.active ?? activeProfiles.profiles.firstOrNull;
      if (!await mayStillManageProfile(context, profile) || !mounted) return;
      final bindToProfile = profile != null
          ? ProfileConnection(profileId: profile.id, connectionId: connection.id, userIdentifier: connection.id)
          : null;
      final added = await persistAndBindConnection(
        context: context,
        connection: connection,
        bindToProfile: bindToProfile,
        addToManager: () async {
          final manager = context.read<MultiServerProvider>().serverManager;
          return manager.addPleyaShareSource(connection);
        },
        visibleServerId: connection.id,
      );
      if (!mounted) return;
      if (added) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(t.pleyaShare.paired(name: connection.hostName))));
        closeOwnPage(context, true);
      }
    } on PleyaSharePairException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.wrongCode ? t.pleyaShare.pairFailed : t.pleyaShare.pairUnreachable)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.pleyaShare.pairUnreachable)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FocusedScrollScaffold(
      title: Text(t.pleyaShare.joinTitle),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Text(
                t.pleyaShare.joinDescription,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 8),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                title: Text(t.pleyaShare.howItWorksTitle, style: theme.textTheme.titleSmall),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      t.pleyaShare.howItWorksBody,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              FilledButton.tonalIcon(
                onPressed: _busy ? null : _scan,
                icon: const Icon(Symbols.qr_code_scanner_rounded),
                label: Text(t.pleyaShare.scanQr),
              ),
              const SizedBox(height: 24),

              Row(
                children: [
                  Expanded(child: Text(t.pleyaShare.hostsFound, style: theme.textTheme.titleSmall)),
                  FocusableWrapper(
                    disableScale: true,
                    borderRadius: 20,
                    onSelect: _refresh,
                    child: TextButton.icon(
                      onPressed: _refresh,
                      icon: const Icon(Symbols.refresh_rounded, size: 18),
                      label: Text(t.pleyaShare.refresh),
                    ),
                  ),
                ],
              ),
              FutureBuilder<List<DiscoveredShareHost>>(
                future: _discovery,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: 12),
                          Text(
                            _scanningSubnet ? t.pleyaShare.scanningSubnet : t.pleyaShare.searching,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    );
                  }
                  final hosts = snap.data ?? const [];
                  if (hosts.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        t.pleyaShare.noHostsFound,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final host in hosts)
                        FocusableWrapper(
                          disableScale: true,
                          borderRadius: 12,
                          onSelect: () => _selectHost(host),
                          child: Card(
                            child: ListTile(
                              leading: const Icon(Symbols.devices_rounded, fill: 1),
                              title: Text(host.name),
                              subtitle: Text('${host.ip}:${host.port}'),
                              selected: _hostController.text.trim() == host.ip,
                              onTap: () => _selectHost(host),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              Text(t.pleyaShare.manualHost, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              FocusableTextField(
                controller: _hostController,
                focusNode: _hostFocus,
                tvKeyboardAutoOpenBehavior: TvKeyboardAutoOpenBehavior.afterFirstFocus,
                decoration: const InputDecoration(hintText: '192.168.1.23', border: OutlineInputBorder()),
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (_) => setState(() => _selectedPort = PleyaShareProtocol.sharePort),
                onNavigateDown: () => _codeFocus.requestFocus(),
              ),
              const SizedBox(height: 16),

              Text(t.pleyaShare.codeLabel, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              FocusableTextField(
                controller: _codeController,
                focusNode: _codeFocus,
                tvKeyboardAutoOpenBehavior: TvKeyboardAutoOpenBehavior.afterFirstFocus,
                decoration: const InputDecoration(hintText: '123456', border: OutlineInputBorder()),
                keyboardType: TextInputType.number,
                autocorrect: false,
                enableSuggestions: false,
                maxLength: 6,
                onChanged: (_) => setState(() {}),
                onNavigateUp: () => _hostFocus.requestFocus(),
              ),
              const SizedBox(height: 16),

              FocusableWrapper(
                disableScale: true,
                borderRadius: 20,
                onSelect: _canConnect ? _connect : null,
                child: FilledButton.icon(
                  onPressed: _canConnect ? _connect : null,
                  icon: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Symbols.link_rounded, fill: 1),
                  label: Text(t.pleyaShare.connect),
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}
