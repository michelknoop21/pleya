import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_identity.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/utils/external_ids.dart';

MediaItem item({
  String id = '1',
  String? guid,
  String? title = 'Sintel',
  int? year = 2010,
  MediaKind kind = MediaKind.movie,
}) => MediaItem(id: id, backend: MediaBackend.plex, kind: kind, guid: guid, title: title, year: year);

({MediaItem item, ExternalIds ids}) candidate(MediaItem i, [ExternalIds ids = const ExternalIds()]) =>
    MediaIdentity.candidate(i, ids);

void main() {
  group('pickAllMatches tiers', () {
    test('a guid beats everything else', () {
      const identity = MediaIdentity(guid: 'plex://movie/abc', title: 'Sintel', year: 2010);

      final picked = identity.pickAllMatches([
        candidate(item(id: 'wrong', guid: 'plex://movie/other')),
        candidate(item(id: 'right', guid: 'plex://movie/abc')),
      ]);

      expect(picked.single.id, 'right');
    });

    test('an external id decides when no guid matches', () {
      const identity = MediaIdentity(
        externalIds: ExternalIds(imdb: 'tt1727587'),
        title: 'Sintel',
      );

      final picked = identity.pickAllMatches([
        candidate(item(id: 'a'), const ExternalIds(imdb: 'tt0000001')),
        candidate(item(id: 'b'), const ExternalIds(imdb: 'tt1727587')),
      ]);

      expect(picked.single.id, 'b');
    });

    test('tmdb and tvdb count as external ids too', () {
      expect(
        const MediaIdentity(
          externalIds: ExternalIds(tmdb: 45745),
        ).pickAllMatches([candidate(item(), const ExternalIds(tmdb: 45745))]).single.id,
        '1',
      );
      expect(
        const MediaIdentity(
          externalIds: ExternalIds(tvdb: 73141),
        ).pickAllMatches([candidate(item(), const ExternalIds(tvdb: 73141))]).single.id,
        '1',
      );
    });

    test('title and year are the last resort', () {
      const identity = MediaIdentity(title: 'Sintel', year: 2010, kind: MediaKind.movie);

      expect(identity.pickAllMatches([candidate(item(id: 'only'))]).single.id, 'only');
    });

    test('a title match with a disagreeing year is not a match', () {
      const identity = MediaIdentity(title: 'Sintel', year: 2010, kind: MediaKind.movie);

      expect(identity.pickAllMatches([candidate(item(year: 1999))]), isEmpty);
    });

    test('a missing year on either side is tolerated', () {
      const identity = MediaIdentity(title: 'Sintel', kind: MediaKind.movie);

      expect(identity.pickAllMatches([candidate(item(year: 2010))]).single.id, '1');
      expect(
        const MediaIdentity(
          title: 'Sintel',
          year: 2010,
          kind: MediaKind.movie,
        ).pickAllMatches([candidate(item(year: null))]).single.id,
        '1',
      );
    });

    test('normalization ignores punctuation, case and a trailing year', () {
      const identity = MediaIdentity(title: 'The Miniature Wife', kind: MediaKind.movie, year: 2024);

      expect(identity.pickAllMatches([candidate(item(title: 'the.miniature-wife (2024)', year: 2024))]).single.id, '1');
    });

    test('a different kind never matches on title', () {
      const identity = MediaIdentity(title: 'Sintel', kind: MediaKind.movie);

      expect(identity.pickAllMatches([candidate(item(kind: MediaKind.show))]), isEmpty);
    });
  });

  group('a name against a number', () {
    test('another number of the same kind is another title', () {
      for (final (mine, theirs) in [
        (const ExternalIds(tmdb: 7), const ExternalIds(tmdb: 99)),
        (const ExternalIds(tvdb: 7), const ExternalIds(tvdb: 99)),
        (const ExternalIds(imdb: 'tt7'), const ExternalIds(imdb: 'tt99')),
      ]) {
        final identity = MediaIdentity(externalIds: mine, title: 'Sintel', year: 2010, kind: MediaKind.movie);
        expect(identity.pickAllMatches([candidate(item(), theirs)]), isEmpty, reason: '$theirs');
      }
    });

    test('no number, or one of another kind, still goes by name', () {
      const identity = MediaIdentity(
        externalIds: ExternalIds(tmdb: 7),
        title: 'Sintel',
        year: 2010,
        kind: MediaKind.movie,
      );
      expect(identity.pickAllMatches([candidate(item())]), hasLength(1));
      expect(identity.pickAllMatches([candidate(item(), const ExternalIds(imdb: 'tt7'))]), hasLength(1));
      expect(
        const MediaIdentity(title: 'Sintel').pickAllMatches([candidate(item(), const ExternalIds(tmdb: 99))]),
        hasLength(1),
      );
    });

    test('one shared number is enough, whatever the others say', () {
      const identity = MediaIdentity(externalIds: ExternalIds(imdb: 'tt7', tmdb: 7));
      expect(identity.pickAllMatches([candidate(item(), const ExternalIds(imdb: 'tt7', tmdb: 99))]), hasLength(1));
    });
  });

  group('more than one candidate', () {
    test('every copy with the guid counts', () {
      const identity = MediaIdentity(guid: 'plex://movie/abc', title: 'Sintel');

      final picked = identity.pickAllMatches([
        candidate(item(id: 'a', guid: 'plex://movie/abc')),
        candidate(item(id: 'b', guid: 'plex://movie/abc')),
        candidate(item(id: 'c')),
      ]);

      expect(picked.map((m) => m.id), ['a', 'b']);
    });

    test('every copy with the external id counts', () {
      const identity = MediaIdentity(
        externalIds: ExternalIds(imdb: 'tt1'),
        title: 'Sintel',
      );

      final picked = identity.pickAllMatches([
        candidate(item(id: 'a'), const ExternalIds(imdb: 'tt1')),
        candidate(item(id: 'b'), const ExternalIds(imdb: 'tt1')),
        candidate(item(id: 'c'), const ExternalIds(imdb: 'tt2')),
      ]);

      expect(picked.map((m) => m.id), ['a', 'b']);
    });

    test('two candidates with only the title in common resolve to nothing', () {
      const identity = MediaIdentity(title: 'Sintel', year: 2010, kind: MediaKind.movie);

      expect(identity.pickAllMatches([candidate(item(id: 'a')), candidate(item(id: 'b'))]), isEmpty);
    });

    test('a guid nobody carries falls through to the title, unless that is off', () {
      const identity = MediaIdentity(guid: 'plex://movie/abc', title: 'Sintel', year: 2010, kind: MediaKind.movie);
      final candidates = [candidate(item(id: 'title-only', guid: null))];

      expect(identity.pickAllMatches(candidates).single.id, 'title-only');
      expect(identity.pickAllMatches(candidates, allowTitleFallback: false), isEmpty);
    });
  });

  group('isSearchable', () {
    test('is true when there is anything to go on', () {
      expect(const MediaIdentity(guid: 'plex://movie/abc').isSearchable, isTrue);
      expect(const MediaIdentity(externalIds: ExternalIds(imdb: 'tt1')).isSearchable, isTrue);
      expect(const MediaIdentity(title: 'Sintel').isSearchable, isTrue);
    });

    test('is false when a lookup could only guess', () {
      expect(const MediaIdentity().isSearchable, isFalse);
      expect(const MediaIdentity(guid: '', title: '').isSearchable, isFalse);
    });
  });
}
