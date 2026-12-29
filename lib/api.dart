import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Default port of the Playtime Guard service running on the PS4.
const int kGuardPort = 34288;

/// Snapshot of `GET /api/status`. Field names mirror the C service JSON.
class GuardStatus {
  const GuardStatus({
    required this.version,
    required this.state,
    required this.mode,
    required this.scope,
    required this.limitSeconds,
    required this.remainingSeconds,
    required this.dailyRemainingSeconds,
    required this.usedTodaySeconds,
    required this.defaultMinutes,
    required this.powerAction,
    required this.closeGame,
    required this.gameRunning,
    required this.gameActive,
    required this.gameTitleId,
    required this.parentalEnabled,
    required this.autorunEnabled,
    required this.lastError,
  });

  final String version;
  final String state;
  final String mode;
  final String scope;
  final int limitSeconds;
  final int remainingSeconds;
  final int dailyRemainingSeconds;
  final int usedTodaySeconds;
  final int defaultMinutes;
  final String powerAction;
  final bool closeGame;
  final bool gameRunning;
  final bool gameActive;
  final String gameTitleId;
  final bool parentalEnabled;
  final bool autorunEnabled;
  final String lastError;

  factory GuardStatus.fromJson(Map<String, dynamic> json) {
    int asInt(dynamic value, [int fallback = 0]) =>
        value is num ? value.toInt() : fallback;
    bool asBool(dynamic value) => value == true;
    String asText(dynamic value, [String fallback = '']) =>
        value is String ? value : fallback;

    return GuardStatus(
      version: asText(json['version'], '-'),
      state: asText(json['state'], 'idle'),
      mode: asText(json['mode'], 'in_game'),
      scope: asText(json['scope'], 'session'),
      limitSeconds: asInt(json['limitSeconds']),
      remainingSeconds: asInt(json['remainingSeconds']),
      dailyRemainingSeconds: asInt(json['dailyRemainingSeconds']),
      usedTodaySeconds: asInt(json['usedTodaySeconds']),
      defaultMinutes: asInt(json['defaultMinutes'], 60),
      powerAction: asText(json['powerAction'], 'turn_off'),
      closeGame: asBool(json['closeGame']),
      gameRunning: asBool(json['gameRunning']),
      gameActive: asBool(json['gameActive']),
      gameTitleId: asText(json['gameTitleId']),
      parentalEnabled: asBool(json['parentalEnabled']),
      autorunEnabled: asBool(json['autorunEnabled']),
      lastError: asText(json['lastError']),
    );
  }

  bool get isIdle => state == 'idle';
  bool get isArmed => state == 'armed';
  bool get isRunning => state == 'running';
  bool get isPaused => state == 'paused';
  bool get isExpiring => state == 'expiring';

  /// Any timer that can be paused / extended / cancelled.
  bool get hasActiveTimer =>
      state == 'armed' || state == 'running' || state == 'paused';

  /// 0.0 .. 1.0 fraction of the original limit still remaining.
  double get progress {
    if (limitSeconds <= 0) return 0;
    return (remainingSeconds / limitSeconds).clamp(0.0, 1.0).toDouble();
  }

  String get gameStatusText {
    if (gameRunning && gameActive) {
      final String id = gameTitleId.isEmpty ? '' : ' ($gameTitleId)';
      return 'اللعبة تعمل الآن$id';
    }
    if (gameRunning) {
      return 'اللعبة مفتوحة لكنها متوقفة على القائمة الرئيسية';
    }
    return 'لا توجد لعبة تعمل حالياً';
  }
}

class GuardApiException implements Exception {
  GuardApiException(this.message, {this.statusCode, this.isNetwork = false});

  factory GuardApiException.network() {
    return GuardApiException(
      'تعذر الاتصال بالبلايستيشن. تأكد أن الهاتف والبلايستيشن على نفس شبكة الواي فاي، وأن خدمة Playtime Guard تعمل عليه.',
      isNetwork: true,
    );
  }

  final String message;
  final int? statusCode;
  final bool isNetwork;

  @override
  String toString() => message;
}

/// Minimal async client for the Playtime Guard HTTP API on port 34288.
///
/// Every request uses its own short-lived connection that is closed in a
/// `finally` block. The PS4 service accepts one connection at a time and
/// closes it after a single response, and a shared keep-alive client made the
/// app hang on abandoned sockets after timeouts or flaky Wi-Fi blips.
class GuardApi {
  GuardApi(this.host, {this.pin = ''});

  final String host;

  /// Parental-control PIN sent with protected actions. Empty means "do not
  /// send a PIN". Ignored by the PS4 service while the parental lock is off.
  String pin;

  static const Duration _statusTimeout = Duration(seconds: 3);
  static const Duration _actionTimeout = Duration(seconds: 8);
  static const Duration _retryDelay = Duration(milliseconds: 250);
  static const int _statusAttempts = 2;

  /// Accepts values like `192.168.1.20`, `http://192.168.1.20:34288/` or
  /// `ps4.local` and returns a bare host name.
  static String normalizeHost(String raw) {
    String value = raw.trim();
    if (value.isEmpty) return value;
    value = value.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '');
    final int slash = value.indexOf('/');
    if (slash >= 0) value = value.substring(0, slash);
    if (!value.contains('::')) {
      final int colon = value.indexOf(':');
      if (colon > 0 && RegExp(r'^\d+$').hasMatch(value.substring(colon + 1))) {
        value = value.substring(0, colon);
      }
    }
    return value.trim();
  }

  static bool isValidHost(String host) {
    if (host.isEmpty || host.length > 253) return false;
    return RegExp(r'^[A-Za-z0-9.\-]+$').hasMatch(host) &&
        !host.startsWith('.') &&
        !host.endsWith('.') &&
        !host.contains('..');
  }

  /// The PS4 service accepts a 4 to 8 digit PIN. An empty value is allowed
  /// and simply means no PIN is sent.
  static bool isValidPin(String pin) {
    return pin.isEmpty || RegExp(r'^\d{4,8}$').hasMatch(pin);
  }

  Uri _uri(String path) => Uri(
        scheme: 'http',
        host: host,
        port: kGuardPort,
        path: path,
      );

  /// Runs a single HTTP exchange on a brand-new connection.
  ///
  /// `client.close()` force-closes the socket, so even when the request times
  /// out nothing stays pending in the background.
  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    required Duration timeout,
  }) async {
    final http.Client client = http.Client();
    try {
      final Uri uri = _uri(path);
      final Future<http.Response> pending;
      if (method == 'GET') {
        pending = client.get(uri);
      } else {
        pending = client.post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(body ?? const <String, dynamic>{}),
        );
      }
      return await pending.timeout(timeout);
    } finally {
      client.close();
    }
  }

  /// Fetches the dashboard state. Network failures and timeouts are retried
  /// once on a fresh connection, which hides short Wi-Fi hiccups. HTTP error
  /// responses from the service are never retried.
  Future<GuardStatus> status() async {
    GuardApiException? lastError;
    for (int attempt = 1; attempt <= _statusAttempts; attempt++) {
      try {
        final http.Response response = await _send(
          'GET',
          '/api/status',
          timeout: _statusTimeout,
        );
        return _decode(response);
      } on GuardApiException catch (e) {
        if (!e.isNetwork) rethrow;
        lastError = e;
      } on TimeoutException {
        lastError = GuardApiException.network();
      } catch (_) {
        lastError = GuardApiException.network();
      }
      if (attempt < _statusAttempts) {
        await Future<void>.delayed(_retryDelay);
      }
    }
    throw lastError ?? GuardApiException.network();
  }

  Future<GuardStatus> start({
    required int minutes,
    required String mode,
    required String scope,
  }) {
    return _post('/api/start', {
      'minutes': minutes,
      'mode': mode,
      'scope': scope,
    });
  }

  Future<GuardStatus> extend(int minutes) =>
      _post('/api/extend', {'minutes': minutes});

  Future<GuardStatus> togglePause() => _post('/api/pause');

  Future<GuardStatus> cancel() => _post('/api/cancel');

  Future<GuardStatus> testNotify() => _post('/api/test-notify', null, false);

  Future<GuardStatus> _post(
    String path, [
    Map<String, dynamic>? body,
    bool includePin = true,
  ]) async {
    final Map<String, dynamic> payload = <String, dynamic>{...?body};
    if (includePin && pin.isNotEmpty) {
      payload['pin'] = pin;
    }
    try {
      // Actions are sent exactly once: retrying could double-extend a timer
      // or toggle pause twice.
      final http.Response response = await _send(
        'POST',
        path,
        body: payload,
        timeout: _actionTimeout,
      );
      return _decode(response);
    } on GuardApiException {
      rethrow;
    } on TimeoutException {
      throw GuardApiException.network();
    } catch (_) {
      throw GuardApiException.network();
    }
  }

  GuardStatus _decode(http.Response response) {
    Map<String, dynamic>? data;
    try {
      final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {
      data = null;
    }

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        data != null) {
      return GuardStatus.fromJson(data);
    }

    final String? serverError =
        data != null && data['error'] is String ? data['error'] as String : null;
    throw GuardApiException(
      translateServerError(serverError, response.statusCode),
      statusCode: response.statusCode,
    );
  }

  /// Quick reachability check used when scanning the local network.
  ///
  /// Returns the device status when [host] answers `GET /api/status` with a
  /// Playtime Guard payload, or null for anything else (closed port, timeout,
  /// another web server, malformed JSON...). Never throws and never retries,
  /// so a scan of a whole subnet finishes quickly.
  static Future<GuardStatus?> probe(
    String host, {
    Duration timeout = const Duration(milliseconds: 800),
  }) async {
    if (!isValidHost(host)) return null;
    final HttpClient client = HttpClient()
      ..connectionTimeout = timeout
      ..idleTimeout = const Duration(seconds: 1);
    try {
      final HttpClientRequest request = await client
          .getUrl(Uri(
            scheme: 'http',
            host: host,
            port: kGuardPort,
            path: '/api/status',
          ))
          .timeout(timeout);
      request.headers.set(HttpHeaders.connectionHeader, 'close');
      final HttpClientResponse response =
          await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) return null;
      final List<int> bytes = await response
          .fold<List<int>>(
            <int>[],
            (List<int> acc, List<int> chunk) => acc..addAll(chunk),
          )
          .timeout(timeout);
      final dynamic decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) return null;
      // Require the core fields of the Playtime Guard status payload so a
      // random service on the same port is not mistaken for a PS4.
      if (decoded['version'] is! String ||
          decoded['state'] is! String ||
          decoded['remainingSeconds'] is! num) {
        return null;
      }
      return GuardStatus.fromJson(decoded);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Kept for callers that dispose an API instance. Each request already
  /// closes its own connection, so there is nothing to release here.
  void dispose() {}
}

/// Maps English error strings from the C service to friendly Arabic text.
String translateServerError(String? serverError, int statusCode) {
  switch (serverError) {
    case 'No active timer to extend.':
      return 'لا يوجد مؤقت نشط لإضافة وقت.';
    case 'No active timer to pause or resume.':
      return 'لا يوجد مؤقت نشط لإيقافه أو استئنافه.';
    case 'Shutdown is already in progress.':
      return 'جاري إنهاء الوقت بالفعل على البلايستيشن.';
    case 'Incorrect Parental PIN.':
      return 'الرقم السري للمراقبة الأبوية غير صحيح. راجع الرقم السري من الإعدادات.';
    case 'Parental PIN required.':
      return 'هذه العملية تحتاج الرقم السري للمراقبة الأبوية. اكتبه من الإعدادات.';
    case 'PIN must be 4 to 8 digits.':
      return 'الرقم السري يجب أن يكون من 4 إلى 8 أرقام.';
    case 'Current PIN required.':
    case 'Incorrect current PIN.':
      return 'الرقم السري الحالي غير صحيح. راجعه من الإعدادات.';
    case 'Limit must be between 1 and 720 minutes.':
      return 'المدة يجب أن تكون بين دقيقة و720 دقيقة (12 ساعة).';
    case 'Extension must be between 1 and 240 minutes.':
      return 'التمديد يجب أن يكون بين دقيقة و240 دقيقة.';
    case 'Failed to send PS4 notification.':
    case 'Notification service unavailable.':
      return 'تعذر إرسال الإشعار من البلايستيشن.';
    case 'Endpoint not found.':
      return 'الخدمة على PS4 لا تدعم هذا الأمر.';
    case null:
      break;
    default:
      return 'تعذر تنفيذ الطلب: $serverError';
  }
  if (statusCode == 404) {
    return 'تأكد أن خدمة Playtime Guard تعمل على البلايستيشن وأن العنوان صحيح.';
  }
  return 'تعذر تنفيذ الطلب (رمز $statusCode).';
}
