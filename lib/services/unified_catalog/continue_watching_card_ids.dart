import '../../media/unified/unified_media_group.dart';

/// The ids of the Verder kijken cards, fixed for as long as the app runs.
///
/// A group's own id is derived from its evidence, so it changes when a provider
/// number is looked up or a lookup fails. In Verder kijken that depends on
/// whether a second server has a title in the row, which has nothing to do with
/// the card the remote stands on. A card therefore keeps the id it got the
/// first time one of its sources was in the row.
///
/// One instance is shared by `DataAggregationService` and the Home projection.
/// The aggregation hands over a single source per card, and that can be another
/// server's copy than last time; only the aggregation saw both together.
class ContinueWatchingCardIds {
  final _idBySourceKey = <String, String>{};
  final _continuedAs = <String, String>{};

  /// The card that [id] is now part of, when two cards on screen turned out to
  /// be one title. Null when [id] was not folded into another card.
  String? successorOf(String id) => _continuedAs[id];

  /// One id per card, in input order, each unique in this row. A card is its
  /// source keys. When two cards remember one id (they were one card before),
  /// the first in the row keeps it.
  List<String> assign(List<List<String>> cards) {
    final taken = <String>{};
    final ids = <String?>[
      for (final keys in cards)
        keys.map((key) => _idBySourceKey[key]).nonNulls.where((id) => taken.add(id)).firstOrNull,
    ];
    return [for (final (i, keys) in cards.indexed) _remember(keys, ids[i] ?? _fresh(keys.first, taken), taken)];
  }

  String _remember(List<String> keys, String id, Set<String> taken) {
    _continuedAs.remove(id);
    for (final key in keys) {
      final before = _idBySourceKey[key];
      if (before != null && !taken.contains(before)) _continuedAs[before] = id;
      _idBySourceKey[key] = id;
    }
    return id;
  }

  static String _fresh(String sourceKey, Set<String> taken) {
    var id = 'group:card:$sourceKey';
    while (!taken.add(id)) {
      id = '$id+';
    }
    return id;
  }
}

/// [groups] with their fixed card ids. [droppedInto] names, per kept group, the
/// cards of the same series that gave way to it (DEC-195): the viewer sees that
/// as one card moving to another episode, and it can come back.
List<UnifiedMediaGroup> withContinueWatchingCardIds(
  List<UnifiedMediaGroup> groups,
  ContinueWatchingCardIds cardIds, {
  Map<UnifiedMediaGroup, List<UnifiedMediaGroup>> droppedInto = const {},
}) {
  final ids = cardIds.assign([
    for (final group in groups)
      [
        for (final member in [group, ...?droppedInto[group]])
          for (final source in member.sources) source.sourceKey,
      ],
  ]);
  return [for (final (i, group) in groups.indexed) group.withGroupId(ids[i])];
}
