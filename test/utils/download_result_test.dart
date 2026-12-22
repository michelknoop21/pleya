import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/utils/download_utils.dart';

void main() {
  // The detail page only confirms a download when the notice says more than
  // the download button already shows.
  group('DownloadResult.saysMoreThanTheButton', () {
    test('one film or episode in the queue is on the button already', () {
      expect(const DownloadResult(count: 1).saysMoreThanTheButton, isFalse);
    });

    test('nothing queued leaves the button as it was, so it still answers', () {
      expect(const DownloadResult(count: 0).saysMoreThanTheButton, isTrue);
    });

    test('several episodes carry a count the button does not show', () {
      expect(const DownloadResult(count: 8).saysMoreThanTheButton, isTrue);
    });

    test('a sync rule is not visible on the button', () {
      expect(const DownloadResult(count: 1, syncRuleCreated: true).saysMoreThanTheButton, isTrue);
      expect(const DownloadResult(count: 0, syncRuleUpdated: true).saysMoreThanTheButton, isTrue);
    });
  });
}
