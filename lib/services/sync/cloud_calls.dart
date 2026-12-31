import 'dart:io';

import 'cloud_tokens.dart';
import 'place.dart';
import 'place_http.dart';

/// Calls a cloud with a token, and gets another one where that has run out.
/// Waits and asks again where the cloud says that it is busy, for as long as a
/// run can take that.
// policy: allow-public-api what all clouds use.
final class CloudCalls {
  CloudCalls(
    this._tokens, {
    PlaceHttp? http,
    this.isBusy = _never,
    this.wait = Future<void>.delayed,
  }) : _http = http ?? PlaceHttp();

  final AccessTokens _tokens;
  final PlaceHttp _http;

  /// Whether an answer other than 429 and 5xx says the same.
  final bool Function(PlaceAnswer answer) isBusy;
  final Future<void> Function(Duration) wait;

  static const _tries = 4;

  /// The next run does what would take longer.
  static const _mostWait = Duration(seconds: 30);

  static bool _never(PlaceAnswer answer) => false;
  static Map<String, String>? _nowhere(Uri from, Uri to) => null;

  /// Returns every answer but 401 and those of a cloud that is busy. A call
  /// that [isOnce] is not repeated if it may have been done.
  Future<PlaceAnswer> call(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    List<int> body = const [],
    int most = 4 * 1024 * 1024,
    Onward onward = _nowhere,
    bool isOnce = false,
  }) async {
    var token = await _tokens.token();
    var isRenewed = false;
    var tries = 0;
    while (true) {
      final answer = await _http.call(
        method,
        uri,
        headers: {...headers, HttpHeaders.authorizationHeader: 'Bearer $token'},
        body: body,
        most: most,
        onward: onward,
      );
      if (answer.status == HttpStatus.unauthorized) {
        if (isRenewed) throw const PlaceError(PlaceProblem.refused);
        isRenewed = true;
        token = await _tokens.token(refused: token);
        continue;
      }
      final isDown =
          answer.status >= 500 &&
          answer.status != HttpStatus.insufficientStorage;
      final hasToWait =
          answer.status == HttpStatus.tooManyRequests || isBusy(answer);
      if (!isDown && !hasToWait) return answer;
      final pause = _pauseOf(answer) ?? Duration(seconds: 1 << tries);
      if (++tries >= _tries || pause > _mostWait || isDown && isOnce) {
        throw const PlaceError(PlaceProblem.offline);
      }
      await wait(pause);
    }
  }

  /// `Retry-After`, in seconds or as a date.
  static Duration? _pauseOf(PlaceAnswer answer) {
    final text = answer.headers.value(HttpHeaders.retryAfterHeader)?.trim();
    if (text == null) return null;
    if (int.tryParse(text) case final seconds? when seconds >= 0) {
      return Duration(seconds: seconds);
    }
    try {
      final pause = HttpDate.parse(text).difference(DateTime.now());
      return pause.isNegative ? Duration.zero : pause;
    } on HttpException {
      return null;
    }
  }
}
