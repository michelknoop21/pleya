part of 'assistant_settings_screen.dart';
// An extension of the screen's State in a part file: setState is protected
// for callers outside the class, not for this one.
// ignore_for_file: invalid_use_of_protected_member

/// "Online informatie aanvullen", the user's own TMDB key, the Kinderprofiel
/// switch and the stored ages of the children, all saved at once in the
/// summary. The key never
/// comes back into the field: it only shows that one is stored.
extension _AssistantSettingsFacts on _AssistantSettingsScreenState {
  List<Widget> _factsSection(ThemeData theme, AssistantProviderConfig config) {
    final s = t.assistant.settings;
    final muted = _muted(theme);
    return [
      const SizedBox(height: 16),
      AutomationNode(
        id: AutomationIds.settingsFormButton,
        instance: 'assistant.factsOnline',
        role: 'button',
        state: () => {'selected': config.onlineFacts},
        child: SettingSwitchRow(
          value: config.onlineFacts,
          onChanged: busy ? null : _setOnlineFacts,
          icon: Symbols.public_rounded,
          title: s.factsOnline,
          subtitle: s.factsOnlineNote,
        ),
      ),
      if (config.onlineFacts) ...[
        const SizedBox(height: 8),
        _field(
          instance: 'tmdbKey',
          controller: _tmdbKeyController,
          label: s.tmdbKey,
          icon: Symbols.key_rounded,
          obscure: true,
          affectsModels: false,
        ),
        Text(s.tmdbKeyHelp, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        if (config.tmdbKey.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(s.tmdbKeyStored, style: theme.textTheme.bodySmall),
        ],
        const SizedBox(height: 12),
        _button(instance: 'tmdbKeySave', label: s.tmdbKeySave, icon: Symbols.check_rounded, onPressed: _saveTmdbKey),
        if (config.tmdbKey.isNotEmpty) ...[
          const SizedBox(height: 12),
          _button(
            instance: 'tmdbKeyClear',
            label: s.tmdbKeyClear,
            icon: Symbols.delete_rounded,
            primary: false,
            onPressed: _clearTmdbKey,
          ),
        ],
      ],
      const SizedBox(height: 16),
      _kidsProfileRow(),
      const SizedBox(height: 16),
      // A children's profile keeps the ages of this profile (45 H); a parent
      // enters the household's children under Kinderen in huis (45 A).
      FutureBuilder<bool>(
        future: _kidsProfileFuture,
        builder: (context, snapshot) {
          final restricted = context.read<ActiveProfileProvider?>()?.active?.plexRestricted ?? false;
          if (restricted || (snapshot.data ?? false)) return _kidsAgesBlock(theme, muted);
          return const SizedBox.shrink();
        },
      ),
    ];
  }

  Widget _kidsAgesBlock(ThemeData theme, Color muted) {
    final s = t.assistant.settings;
    return FutureBuilder<List<int>>(
      future: _agesFuture,
      builder: (context, snapshot) {
        final ages = snapshot.data ?? const <int>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.kidsAges, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              ages.isEmpty ? s.kidsAgesNone : s.kidsAgesValue(ages: (ages.toList()..sort()).join(', ')),
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            if (ages.isNotEmpty) ...[
              const SizedBox(height: 12),
              _button(
                instance: 'kidsAgesClear',
                label: s.kidsAgesClear,
                icon: Symbols.delete_rounded,
                primary: false,
                onPressed: _clearKidsAges,
              ),
            ],
          ],
        );
      },
    );
  }

  /// Kinderprofiel: on for a Plex account Plex marks as restricted, and
  /// then locked; otherwise this profile's own switch on this device.
  Widget _kidsProfileRow() {
    final s = t.assistant.settings;
    final profiles = context.watch<ActiveProfileProvider?>();
    final restricted = profiles?.active?.plexRestricted ?? false;
    final anyPin = profiles?.profiles.any((p) => p.isPinProtected) ?? false;
    return FutureBuilder<bool>(
      future: _kidsProfileFuture,
      builder: (context, snapshot) {
        final on = restricted || (snapshot.data ?? false);
        final note = restricted
            ? '${s.kidsProfileNote} ${s.kidsProfileLocked}'
            : on && !anyPin
            ? '${s.kidsProfileNote} ${s.kidsProfileNoPin}'
            : s.kidsProfileNote;
        return AutomationNode(
          id: AutomationIds.settingsFormButton,
          instance: 'assistant.kidsProfile',
          role: 'button',
          state: () => {'selected': on, 'locked': restricted},
          child: SettingSwitchRow(
            value: on,
            onChanged: busy || !snapshot.hasData ? null : _setKidsProfile,
            locked: restricted,
            icon: Symbols.child_care_rounded,
            title: s.kidsProfile,
            subtitle: note,
          ),
        );
      },
    );
  }

  /// Switching Kinderprofiel off takes the PIN of a protected profile on this
  /// device (owner decision, 28 December 2026). Without one there is nobody to
  /// ask and the switch stays free; the row says so.
  Future<bool> _mayTurnKidsProfileOff() async {
    final protected = [
      for (final p in context.read<ActiveProfileProvider?>()?.profiles ?? const <Profile>[])
        if (p.isPinProtected) p,
    ];
    if (protected.isEmpty) return true;
    final profile = protected.length == 1
        ? protected.single
        : await showOptionPickerDialog<Profile>(
            context,
            title: t.assistant.settings.kidsProfilePinTitle,
            options: [for (final p in protected) (icon: null, label: p.displayName, value: p)],
          );
    if (profile == null || !mounted) return false;
    return await requestProfileManagePass(context, profile) != null;
  }

  Future<void> _setKidsProfile(bool value) async {
    if (!value && !await _mayTurnKidsProfileOff()) return;
    if (!mounted) return;
    await _kidsProfile.save(value);
    if (!mounted) return;
    // Trakt scrobble and sync stop at once when the switch goes on.
    unawaited(
      (context.read<TraktAccountProvider?>()?.reevaluateKidsGate() ?? Future<void>.value()).catchError(
        (Object e) => appLogger.w('Trakt kids gate re-evaluation failed', error: e),
      ),
    );
    setState(() {
      _kidsProfileFuture = SynchronousFuture(value);
    });
  }

  Future<void> _setOnlineFacts(bool value) async {
    final config = _saved!.copyWith(onlineFacts: value);
    final ok = await _saveConfig(config);
    if (ok && mounted) setState(() => _saved = config);
  }

  Future<void> _saveTmdbKey() async {
    if (_tmdbKeyController.text.trim().isEmpty) return;
    final config = _saved!.copyWith(tmdbKey: _tmdbKeyController.text.trim());
    final ok = await _saveConfig(config);
    if (!ok || !mounted) return;
    _tmdbKeyController.clear();
    setState(() => _saved = config);
  }

  Future<void> _clearTmdbKey() async {
    final config = _saved!.copyWith(tmdbKey: '');
    final ok = await _saveConfig(config);
    if (ok && mounted) setState(() => _saved = config);
  }

  Future<void> _clearKidsAges() async {
    await _kidsAges.clear();
    if (mounted)
      setState(() {
        _agesFuture = _kidsAges.read();
      });
  }
}
