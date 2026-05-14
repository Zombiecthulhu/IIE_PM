import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/core/baserow_media.dart';
import 'package:iie_pm/core/constants.dart';

void main() {
  test('resolveBaserowFileUrl preserves absolute URLs', () {
    expect(
      resolveBaserowFileUrl('https://example.com/media/x.jpg'),
      'https://example.com/media/x.jpg',
    );
  });

  test('resolveBaserowFileUrl prepends API origin for root-relative paths', () {
    final origin = Uri.parse(AppConstants.baserowBaseUrl).origin;
    expect(resolveBaserowFileUrl('/media/foo.jpg'), '$origin/media/foo.jpg');
  });

  test('baserowFileAuthHeaders adds Authorization only for API host', () {
    final origin = Uri.parse(AppConstants.baserowBaseUrl).origin;
    final ours = '$origin/media/x.jpg';
    final h = baserowFileAuthHeaders(
      resolvedUrl: ours,
      authorizationHeader: 'Token test-token',
    );
    expect(h, isNotNull);
    expect(h!['Authorization'], startsWith('Token '));
    expect(
      baserowFileAuthHeaders(
        resolvedUrl: 'https://other.example/x.jpg',
        authorizationHeader: 'Token x',
      ),
      isNull,
    );
  });

  test('isHeicOrHeifMime recognises common types', () {
    expect(isHeicOrHeifMime('image/heic'), isTrue);
    expect(isHeicOrHeifMime('image/HEIF'), isTrue);
    expect(isHeicOrHeifMime('image/jpeg'), isFalse);
  });
}
