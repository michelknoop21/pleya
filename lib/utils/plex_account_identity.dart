/// What a television shows about a Plex account before it is saved.
///
/// Every value comes from plex.tv and was chosen by whoever owns the account,
/// so nothing here is trusted: the name is cut to one short line without
/// invisible characters, and an email address only ever leaves masked.
class PlexAccountIdentity {
  const PlexAccountIdentity._({required this.name, required this.maskedEmail, required this.uuid});

  /// Longest name shown. A longer one could push the question itself out of
  /// the television's fixed panel and leave only its own text there.
  static const maxNameLength = 24;

  /// The name to ask about. Never empty, never a whole email address.
  final String name;

  /// A second mark that a copied name does not copy. Null when plex.tv sent
  /// no address, or when [name] already is that mask.
  final String? maskedEmail;

  final String? uuid;

  /// Null when [info] holds nothing to recognise the account by. The caller
  /// must then refuse the sign-in: asking about a nameless account asks
  /// nothing.
  static PlexAccountIdentity? fromUserInfo(Map<String, dynamic> info) {
    String? text(String key) => switch (info[key]) {
      final String value => value,
      _ => null,
    };

    final masked = maskEmail(text('email'));
    final name = [text('username'), text('title')].map(displayName).nonNulls.firstOrNull ?? masked;
    if (name == null) return null;
    final uuid = text('uuid')?.trim() ?? '';
    return PlexAccountIdentity._(
      name: name,
      maskedEmail: masked == name ? null : masked,
      uuid: uuid.isEmpty ? null : uuid,
    );
  }

  /// Control, format (bidi, zero-width), surrogate, private and unassigned
  /// characters, plus the letters that draw nothing.
  static final _invisible = RegExp('[\\p{C}\\u115F\\u1160\\u2800\\u3164\\uFFA0]', unicode: true);

  /// Marks alone, such as a variation selector, may draw nothing at all.
  static final _visible = RegExp(r'[\p{L}\p{N}\p{P}\p{S}]', unicode: true);
  static final _whitespace = RegExp(r'[\s\p{Z}]+', unicode: true);

  /// Marks stacked on one letter, past what any language needs.
  static final _stackedMarks = RegExp(r'(\p{M}{2})\p{M}+', unicode: true);

  /// Anything shaped like an address, with the look-alikes of `@` as well. A
  /// Plex username is often simply the email address.
  static final _address = RegExp(r'[^\s@＠﹫]+ ?[@＠﹫] ?[^\s@＠﹫]+');

  static String? displayName(String? raw) {
    if (raw == null) return null;
    // Bounded before the patterns run: the length is the sender's choice.
    final bounded = raw.length > 512 ? raw.substring(0, 512) : raw;
    final line = bounded
        .replaceAll(_whitespace, ' ')
        .replaceAll(_invisible, '')
        .replaceAll(_whitespace, ' ')
        .replaceAllMapped(_stackedMarks, (m) => m.group(1)!)
        .replaceAllMapped(_address, (m) => maskEmail(m.group(0)) ?? _dots)
        .trim();
    if (!_visible.hasMatch(line)) return null;
    final runes = line.runes;
    if (runes.length <= maxNameLength) return line;
    return '${String.fromCharCodes(runes.take(maxNameLength - 1)).trimRight()}…';
  }

  static const _dots = '•••';
  static final _plainLetter = RegExp(r'^[A-Za-z0-9]$');
  static final _topLevel = RegExp(r'\.([A-Za-z]{2,12})$');

  /// `sanne@example.com` becomes `s•••@e•••.com`: enough for the owner to
  /// recognise, too little to read an address off a television.
  static String? maskEmail(String? raw) {
    if (raw == null || raw.length > 512) return null;
    final parts = raw.trim().split(RegExp('[@＠﹫]'));
    if (parts.length != 2) return null;
    String first(String part) => _plainLetter.hasMatch(part[0]) ? part[0] : '';
    final [local, domain] = [for (final part in parts) part.trim()];
    if (local.isEmpty || domain.isEmpty) return null;
    return '${first(local)}$_dots@${first(domain)}$_dots${_topLevel.firstMatch(domain)?.group(0) ?? ''}';
  }
}
