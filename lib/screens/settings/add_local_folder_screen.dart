import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../focus/focusable_text_field.dart';
import '../../focus/focusable_wrapper.dart';
import '../../i18n/strings.g.dart';
import '../../navigation/close_own_page.dart';
import '../../services/saf_storage_service.dart';
import '../../services/secure_folder_service.dart';
import '../../widgets/focused_scroll_scaffold.dart';
import '../../connection/connection.dart';
import '../../profiles/profile.dart';
import '../../profiles/profile_management_gate.dart';
import '../../profiles/active_profile_provider.dart';
import '../../profiles/profile_connection.dart';
import '../../providers/multi_server_provider.dart';

import 'connection_persistence.dart';

/// Screen for adding a local folder as a media source.
///
/// The user picks a directory via SAF (Android), gives it a name, and selects
/// a library type (Movies / TV Shows / Mixed). The connection is persisted
/// and bound to the active profile.
class AddLocalFolderScreen extends StatefulWidget {
  final Profile? targetProfile;

  const AddLocalFolderScreen({super.key, this.targetProfile});

  @override
  State<AddLocalFolderScreen> createState() => _AddLocalFolderScreenState();
}

class _AddLocalFolderScreenState extends State<AddLocalFolderScreen> {
  final _nameController = TextEditingController();
  final _nameFocus = FocusNode(debugLabel: 'AddLocalFolderName');
  String? _directoryUri;
  String? _bookmarkData;
  String _displayName = '';
  // Default to structure-agnostic scanning: a folder the user just points at
  // plays regardless of movies/shows nesting. Movies/TV modes stay opt-in.
  String _libraryType = 'mixed';
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FocusedScrollScaffold(
      title: Text(t.addLocalFolder.title),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Text(
                t.addLocalFolder.description,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 24),

              // Library type selector
              Text(t.addLocalFolder.libraryType, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              _LibraryTypeChip(
                label: t.addLocalFolder.typeMovies,
                selected: _libraryType == 'movies',
                onTap: () => setState(() => _libraryType = 'movies'),
              ),
              _LibraryTypeChip(
                label: t.addLocalFolder.typeTvShows,
                selected: _libraryType == 'tvshows',
                onTap: () => setState(() => _libraryType = 'tvshows'),
              ),
              _LibraryTypeChip(
                label: t.addLocalFolder.typeMixed,
                selected: _libraryType == 'mixed',
                onTap: () => setState(() => _libraryType = 'mixed'),
              ),
              const SizedBox(height: 24),

              // Directory picker
              Text(t.addLocalFolder.directory, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              FocusableWrapper(
                disableScale: true,
                borderRadius: 12,
                onSelect: _pickDirectory,
                child: Material(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: _pickDirectory,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(Symbols.folder_open_rounded, fill: 1, color: theme.colorScheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _directoryUri ?? t.addLocalFolder.chooseDirectory,
                              style: theme.textTheme.bodyMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Display name
              Text(t.addLocalFolder.nameLabel, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              FocusableTextField(
                controller: _nameController,
                focusNode: _nameFocus,
                tvKeyboardAutoOpenBehavior: TvKeyboardAutoOpenBehavior.afterFirstFocus,
                decoration: InputDecoration(hintText: t.addLocalFolder.nameHint, border: const OutlineInputBorder()),
                onChanged: (value) => setState(() => _displayName = value),
              ),
              const SizedBox(height: 32),

              // Save button
              FocusableWrapper(
                disableScale: true,
                borderRadius: 20,
                onSelect: _canSave() ? _save : null,
                child: FilledButton.icon(
                  onPressed: _canSave() ? _save : null,
                  icon: const Icon(Symbols.check_rounded, fill: 1),
                  label: Text(t.addLocalFolder.save),
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }

  bool _canSave() => _directoryUri != null && _displayName.trim().isNotEmpty && !_saving;

  Future<void> _pickDirectory() async {
    String? uri;
    String? bookmark;
    if (SecureFolderService.isRequired) {
      // iOS/macOS: the sandbox only honors reads through a security-scoped
      // bookmark, which the generic picker throws away.
      final picked = await SecureFolderService.instance.pickFolder();
      uri = picked?.path;
      bookmark = picked?.bookmark;
    } else {
      uri = await SafStorageService.instance.pickDirectory();
    }
    // De kiezer is een native venster en kan de kijker overleven: wie hem
    // openzet en daarna terugnavigeert laat dit scherm ongemonteerd achter.
    if (!mounted) return;
    if (uri != null) {
      setState(() {
        _directoryUri = uri;
        _bookmarkData = bookmark;
        if (_displayName.isEmpty) {
          _displayName = t.addLocalFolder.cardTitle;
          _nameController.text = _displayName;
        }
      });
    }
  }

  Future<void> _save() async {
    if (!_canSave()) return;
    setState(() => _saving = true);
    try {
      // Read test up front: a folder we can't actually list would otherwise
      // save fine and just show a silently empty library. Surface the real
      // reason (native error) and the entry count so a failing File Provider
      // folder is diagnosable at link time instead of a silent empty library.
      final entries = await SafStorageService.instance.list(_directoryUri!);
      if (entries == null) {
        if (mounted) {
          final reason = SecureFolderService.instance.lastListError;
          final message = reason == null ? t.addLocalFolder.saveError : '${t.addLocalFolder.saveError}\n$reason';
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
        }
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(t.addLocalFolder.entriesFound(count: '${entries.length}'))));
      }

      final id = 'local-${DateTime.now().millisecondsSinceEpoch}';
      final connection = LocalFolderConnection(
        id: id,
        directoryUri: _directoryUri!,
        displayName: _displayName.trim(),
        libraryType: _libraryType,
        bookmarkData: _bookmarkData,
        createdAt: DateTime.now(),
      );

      if (!mounted) return;
      // Altijd aan een profiel binden: een ongebonden lokale map is in het
      // profielbeheer onzichtbaar en zou daardoor niet te verwijderen zijn.
      final profile = widget.targetProfile ?? context.read<ActiveProfileProvider>().active;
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
          return manager.addLocalSource(connection);
        },
        visibleServerId: connection.id,
      );

      if (added && mounted) closeOwnPage(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.addLocalFolder.saveError)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _LibraryTypeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LibraryTypeChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FocusableWrapper(
        disableScale: true,
        borderRadius: 12,
        onSelect: onTap,
        child: Material(
          color: selected ? theme.colorScheme.primaryContainer : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    size: 20,
                    color: selected ? theme.colorScheme.primary : theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 12),
                  Text(label, style: theme.textTheme.bodyLarge),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
