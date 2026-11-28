// The only code that calls the market server (AD-30). HTTP API: spec/market.md.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../drive/auth_gateway.dart' show IdToken;

/// Server address from `--dart-define-from-file` (MARKET_API_URL).
final marketApiUrlProvider = Provider<String>(
  (ref) => const String.fromEnvironment('MARKET_API_URL'),
);

final marketHttpProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Long enough for a sleeping server to wake.
const marketTimeout = Duration(seconds: 90);

/// [code] is a server error code, `offline`, `unauthorized` or `server`
/// (anything else that went wrong).
class MarketException implements Exception {
  const MarketException(this.code, [this.field]);
  final String code;

  /// The upload part a validation code is about.
  final String? field;
}

/// Up to 7.5 MB over a slow line, then re-encoded by a small server.
const marketUploadTimeout = Duration(minutes: 5);

typedef IdTokenSource = Future<IdToken?> Function({bool interactive});

/// The owner's view of a product (spec/market.md). Photo URLs are signed:
/// never stored or logged.
class MarketProduct {
  const MarketProduct({
    required this.productId,
    required this.kind,
    required this.title,
    required this.description,
    required this.hidden,
    required this.downloads,
    required this.likes,
    required this.photos,
  });

  final String productId, kind, title, description;
  final bool hidden;
  final int downloads, likes;
  final List<({String id, String url})> photos;

  static MarketProduct parse(Object? json) {
    if (json case {
      'productId': final String id,
      'kind': final String kind,
      'title': final String title,
      'description': final String description,
      'status': final String status,
      'downloads': final int downloads,
      'likes': final int likes,
      'photos': final List<Object?> photos,
    }) {
      return MarketProduct(
        productId: id,
        kind: kind,
        title: title,
        description: description,
        hidden: status == 'hidden',
        downloads: downloads,
        likes: likes,
        photos: [
          for (final p in photos)
            if (p case {'photoId': final String id, 'url': final String url})
              (id: id, url: url)
            else
              throw const MarketException('server'),
        ],
      );
    }
    throw const MarketException('server');
  }
}

http.MultipartFile _photoPart(int i, Uint8List p) =>
    http.MultipartFile.fromBytes(
      'photos',
      p,
      filename: 'photo${i + 1}.${p.first == 0x89 ? 'png' : 'jpg'}',
    );

/// One market visit: the ID token lives in this object only.
class MarketApi {
  MarketApi({
    required this.baseUrl,
    required this.client,
    required this.idToken,
  });

  final String baseUrl;
  final http.Client client;
  final IdTokenSource idToken;
  String? _token;
  String? _sub; // the account of this visit, pinned by its first token

  /// Set when the screen closes: no Google sheet may appear after that.
  bool closed = false;

  Future<void> health() => _send('GET', '/health', auth: false);

  Future<({String version, bool accepted})> terms() async {
    final j = (await _send('GET', '/v1/terms')).json;
    if (j case {'version': final String v, 'accepted': final bool a}) {
      return (version: v, accepted: a);
    }
    throw const MarketException('server');
  }

  Future<void> consent(String version) =>
      _send('POST', '/v1/terms/consent', body: {'version': version});

  /// `GET /v1/me`; the nickname is null when none is set.
  Future<({String? nickname, bool blocked, int usedBytes, int quotaBytes})>
  me() async {
    final j = (await _send('GET', '/v1/me')).json;
    if (j case {'nickname': final String? n}) {
      final used = (j as Map)['usedBytes'], quota = j['quotaBytes'];
      return (
        nickname: n,
        blocked: j['blocked'] == true,
        usedBytes: used is int ? used : 0,
        quotaBytes: quota is int ? quota : 209715200,
      );
    }
    throw const MarketException('server');
  }

  /// `POST /v1/products`. True: the server already had this `productId` (200)
  /// and changed nothing.
  Future<bool> upload({
    required Map<String, Object?> meta,
    required ({String name, Uint8List bytes}) file,
    required List<Uint8List> photos,
  }) async {
    final r = await _send(
      'POST',
      '/v1/products',
      // Built per attempt: a sent multipart request cannot be sent again.
      multipart: (uri) => http.MultipartRequest('POST', uri)
        ..fields['meta'] = jsonEncode(meta)
        ..files.addAll([
          http.MultipartFile.fromBytes('file', file.bytes, filename: file.name),
          for (final (i, p) in photos.indexed) _photoPart(i, p),
        ]),
    );
    if (r.json case {'productId': String _}) return r.status == 200;
    throw const MarketException('server');
  }

  /// Own products, newest first; [cursor] is the previous page's `nextCursor`.
  Future<({List<MarketProduct> items, String? nextCursor})> myProducts([
    String? cursor,
  ]) async {
    final j = (await _send(
      'GET',
      '/v1/me/products',
      query: cursor == null ? null : {'cursor': cursor},
    )).json;
    if (j case {
      'items': final List<Object?> items,
      'nextCursor': final String? next,
    }) {
      return (
        items: [for (final p in items) MarketProduct.parse(p)],
        nextCursor: next,
      );
    }
    throw const MarketException('server');
  }

  /// `PATCH`: only what changed. [photos] is the whole new list, each entry a
  /// kept `photoId` or the bytes of a new photo.
  Future<MarketProduct> update(
    String productId, {
    String? title,
    String? description,
    List<({String? keep, Uint8List? bytes})>? photos,
  }) async {
    final meta = {
      'title': ?title,
      'description': ?description,
      if (photos != null) 'photos': [for (final p in photos) p.keep],
    };
    final added = [for (final p in photos ?? const []) ?p.bytes];
    final r = await _send(
      'PATCH',
      '/v1/products/$productId',
      multipart: (uri) => http.MultipartRequest('PATCH', uri)
        ..fields['meta'] = jsonEncode(meta)
        ..files.addAll([for (final (i, p) in added.indexed) _photoPart(i, p)]),
    );
    return MarketProduct.parse(r.json);
  }

  Future<void> remove(String productId) =>
      _send('DELETE', '/v1/products/$productId');

  /// The stored form of [value].
  Future<String> setNickname(String value) async {
    final j = (await _send(
      'PUT',
      '/v1/me/nickname',
      body: {'nickname': value},
    )).json;
    if (j case {'nickname': final String n}) return n;
    throw const MarketException('server');
  }

  /// The account chooser, for the sign-in button. False: no usable token
  /// (cancelled, or another account).
  Future<bool> signIn() async =>
      (_token = await _fetch(interactive: true)) != null;

  Future<String?> _fetch({bool interactive = false}) async {
    if (closed) return null;
    try {
      final t = await idToken(interactive: interactive);
      // A retried write must never go out as someone else.
      if (t == null || t.sub != (_sub ??= t.sub)) return null;
      return t.token;
    } catch (_) {
      throw const MarketException('server');
    }
  }

  Future<({int status, Object? json})> _send(
    String method,
    String path, {
    Map<String, String>? body,
    Map<String, String>? query,
    bool auth = true,
    http.BaseRequest Function(Uri)? multipart,
  }) async {
    final base = Uri.tryParse(baseUrl.replaceFirst(RegExp(r'/+$'), ''));
    // Dart sockets ignore Android's cleartext block, so release checks here.
    if (base == null ||
        base.host.isEmpty ||
        !(base.scheme == 'https' || (!kReleaseMode && base.scheme == 'http'))) {
      throw const MarketException('server');
    }
    final uri = base.replace(path: '${base.path}$path', queryParameters: query);
    for (var retried = false; ; retried = true) {
      final request = multipart?.call(uri) ?? http.Request(method, uri);
      request.followRedirects = false; // the token goes to this host only
      if (auth) {
        final token = _token ??= await _fetch();
        if (token == null) throw const MarketException('unauthorized');
        request.headers['authorization'] = 'Bearer $token';
      }
      if (body != null && request is http.Request) {
        request.headers['content-type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      final http.Response response;
      try {
        response = await client
            .send(request)
            .then(http.Response.fromStream)
            .timeout(multipart == null ? marketTimeout : marketUploadTimeout);
      } on TimeoutException {
        throw const MarketException('server');
      } catch (_) {
        throw const MarketException('offline');
      }
      if (response.statusCode == 401) {
        _token = null;
        if (auth && !retried) continue;
        throw const MarketException('unauthorized');
      }
      if (response.statusCode == 204) return (status: 204, json: null);
      Object? json;
      try {
        json = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw const MarketException('server');
      }
      final status = response.statusCode;
      if (status == 200 || status == 201) return (status: status, json: json);
      if (json case {'error': final Map error}) {
        final code = error['code'], field = error['field'];
        // A 5xx other than serviceFull does not say whether it was stored.
        if (code is String && (status < 500 || status == 507)) {
          throw MarketException(code, field is String ? field : null);
        }
      }
      throw const MarketException('server');
    }
  }
}
