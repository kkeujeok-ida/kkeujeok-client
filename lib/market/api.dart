// The only code that calls the market server (AD-30). HTTP API: spec/market.md.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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
  const MarketException(this.code, [this.field, this.index, this.reason]);
  final String code;

  /// The icon (from 0) and its reason of a refused icon pack.
  final int? index;
  final String? reason;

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
        photos: _photos(photos),
      );
    }
    throw const MarketException('server');
  }
}

/// A comment or reply (spec/market.md Comments). [author] and [body] are null
/// for a deleted comment that still has replies.
class MarketComment {
  const MarketComment({
    required this.id,
    required this.author,
    required this.body,
    required this.mine,
    required this.byUploader,
    this.replies = const [],
  });

  final String id;
  final String? author, body;
  final bool mine, byUploader;
  final List<MarketComment> replies;

  MarketComment withReplies(List<MarketComment> replies) => MarketComment(
    id: id,
    author: author,
    body: body,
    mine: mine,
    byUploader: byUploader,
    replies: replies,
  );

  static MarketComment parse(Object? json) {
    if (json case {
      'commentId': final String id,
      'author': final String? author,
      'body': final String? body,
      'mine': final bool mine,
      'byUploader': final bool byUploader,
    }) {
      final replies = (json as Map)['replies'] ?? const <Object?>[];
      if (replies is! List) throw const MarketException('server');
      return MarketComment(
        id: id,
        author: author,
        body: body,
        mine: mine,
        byUploader: byUploader,
        replies: [for (final r in replies) parse(r)],
      );
    }
    throw const MarketException('server');
  }
}

/// A product in a list (spec/market.md Card). [photoUrl] is signed.
class MarketCard {
  const MarketCard({
    required this.productId,
    required this.kind,
    required this.title,
    required this.uploader,
    required this.photoUrl,
    required this.likes,
    required this.downloads,
  });

  final String productId, kind, title, uploader, photoUrl;
  final int likes, downloads;

  static MarketCard parse(Object? json) {
    if (json case {
      'productId': final String id,
      'kind': final String kind,
      'title': final String title,
      'uploader': final String uploader,
      'photoUrl': final String photo,
      'likes': final int likes,
      'downloads': final int downloads,
    }) {
      return MarketCard(
        productId: id,
        kind: kind,
        title: title,
        uploader: uploader,
        photoUrl: photo,
        likes: likes,
        downloads: downloads,
      );
    }
    throw const MarketException('server');
  }
}

typedef MarketDetail = ({
  MarketCard card,
  String description,
  List<({String id, String url})> photos,
  bool liked,
});

typedef MarketMain = ({
  List<MarketCard> popular,
  List<MarketCard> latest,
  List<MarketCard> brushes,
  List<MarketCard> papers,
  List<MarketCard> diaries,
  List<MarketCard> iconpacks,
});

List<({String id, String url})> _photos(List<Object?> photos) => [
  for (final p in photos)
    if (p case {'photoId': final String id, 'url': final String url})
      (id: id, url: url)
    else
      throw const MarketException('server'),
];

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

  /// `POST .../versions`: a new file for an own product. `existing`: the server
  /// already had this `uploadId` (200) and changed nothing.
  Future<({bool existing, MarketProduct product})> newVersion(
    String productId, {
    required Map<String, Object?> meta,
    required ({String name, Uint8List bytes}) file,
  }) async {
    final r = await _send(
      'POST',
      '/v1/products/$productId/versions',
      multipart: (uri) => http.MultipartRequest('POST', uri)
        ..fields['meta'] = jsonEncode(meta)
        ..files.add(
          http.MultipartFile.fromBytes('file', file.bytes, filename: file.name),
        ),
    );
    return (existing: r.status == 200, product: MarketProduct.parse(r.json));
  }

  /// The latest version of each visible product of [ids] (at most 100).
  Future<Map<String, int>> versions(List<String> ids) async {
    final j = (await _send(
      'GET',
      '/v1/versions',
      query: {'ids': ids.join(',')},
    )).json;
    if (j case {'items': final List<Object?> items}) {
      final found = <String, int>{};
      for (final i in items) {
        if (i case {
          'productId': final String id,
          'version': final int version,
        }) {
          found[id] = version;
        } else {
          throw const MarketException('server');
        }
      }
      return found;
    }
    throw const MarketException('server');
  }

  /// Top-level comments, newest first; `role` is what this user may write.
  Future<({List<MarketComment> items, String? nextCursor, String role})>
  comments(String productId, [String? cursor]) async {
    final j = (await _send(
      'GET',
      '/v1/products/$productId/comments',
      query: cursor == null ? null : {'cursor': cursor},
    )).json;
    if (j case {
      'items': final List<Object?> items,
      'nextCursor': final String? next,
      'role': final String role,
    }) {
      return (
        items: [for (final c in items) MarketComment.parse(c)],
        nextCursor: next,
        role: role,
      );
    }
    throw const MarketException('server');
  }

  Future<MarketComment> comment(
    String productId,
    String body, [
    String? parentId,
  ]) async => MarketComment.parse(
    (await _send(
      'POST',
      '/v1/products/$productId/comments',
      body: {'body': body, 'parentId': ?parentId},
    )).json,
  );

  Future<void> deleteComment(String commentId) =>
      _send('DELETE', '/v1/comments/$commentId');

  Future<void> reportComment(
    String commentId,
    String reason,
    String description,
  ) => _send(
    'POST',
    '/v1/comments/$commentId/reports',
    body: {'reason': reason, 'description': description},
  );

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

  /// The main screen's four rows.
  Future<MarketMain> market() async {
    final j = (await _send('GET', '/v1/market')).json;
    if (j case {
      'popular': final List<Object?> popular,
      'latest': final List<Object?> latest,
      'brushes': final List<Object?> brushes,
      'papers': final List<Object?> papers,
    }) {
      // A server from before the diary or icon packs has no list of them.
      final diaries = (j as Map)['diaries'] ?? const <Object?>[];
      if (diaries is! List) throw const MarketException('server');
      final iconpacks = j['iconpacks'] ?? const <Object?>[];
      if (iconpacks is! List) throw const MarketException('server');
      List<MarketCard> cards(List<Object?> l) => [
        for (final c in l) MarketCard.parse(c),
      ];
      return (
        popular: cards(popular),
        latest: cards(latest),
        brushes: cards(brushes),
        papers: cards(papers),
        diaries: cards(diaries),
        iconpacks: cards(iconpacks),
      );
    }
    throw const MarketException('server');
  }

  /// A page of visible products. A cursor belongs to its [kind], [q] and [sort].
  Future<({List<MarketCard> items, String? nextCursor})> products({
    String? kind,
    String? q,
    required String sort,
    String? cursor,
  }) async {
    final j = (await _send(
      'GET',
      '/v1/products',
      query: {'kind': ?kind, 'q': ?q, 'sort': sort, 'cursor': ?cursor},
    )).json;
    if (j case {
      'items': final List<Object?> items,
      'nextCursor': final String? next,
    }) {
      return (
        items: [for (final c in items) MarketCard.parse(c)],
        nextCursor: next,
      );
    }
    throw const MarketException('server');
  }

  Future<MarketDetail> detail(String productId) async {
    final j = (await _send('GET', '/v1/products/$productId')).json;
    if (j case {
      'description': final String description,
      'photos': final List<Object?> photos,
      'liked': final bool liked,
    }) {
      return (
        card: MarketCard.parse(j),
        description: description,
        photos: _photos(photos),
        liked: liked,
      );
    }
    throw const MarketException('server');
  }

  /// The signed URL of a product's file; asking records the download.
  /// `pages` is the page marks of a diary, as the server sent them.
  Future<({String url, String sha256, int version, Object? pages})> file(
    String productId,
  ) async {
    final j = (await _send('GET', '/v1/products/$productId/file')).json;
    if (j case {
      'url': final String url,
      'sha256': final String sha256,
      'version': final int version,
    }) {
      return (
        url: url,
        sha256: sha256,
        version: version,
        pages: (j as Map)['pages'],
      );
    }
    throw const MarketException('server');
  }

  /// The bytes of a signed URL, without the token. More than [max] bytes is
  /// `invalidFile`.
  Future<Uint8List> download(String url, int max) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !_allowed(uri)) throw const MarketException('server');
    Future<Uint8List> read() async {
      final r = await client.send(http.Request('GET', uri));
      if (r.statusCode != 200) throw const MarketException('server');
      final out = BytesBuilder(copy: false);
      await for (final chunk in r.stream) {
        out.add(chunk);
        if (out.length > max) throw const MarketException('invalidFile');
      }
      return out.takeBytes();
    }

    try {
      return await read().timeout(marketTimeout);
    } on MarketException {
      rethrow;
    } on TimeoutException {
      throw const MarketException('server');
    } catch (_) {
      throw const MarketException('offline');
    }
  }

  // Dart sockets ignore Android's cleartext block, so release checks here.
  static bool _allowed(Uri uri) =>
      uri.host.isNotEmpty &&
      (uri.scheme == 'https' || (!kReleaseMode && uri.scheme == 'http'));

  /// The state after the request.
  Future<({bool liked, int likes})> like(String productId, bool on) async {
    final j = (await _send(
      on ? 'PUT' : 'DELETE',
      '/v1/products/$productId/like',
    )).json;
    if (j case {'liked': final bool liked, 'likes': final int likes}) {
      return (liked: liked, likes: likes);
    }
    throw const MarketException('server');
  }

  Future<void> report(String productId, String reason, String description) =>
      _send(
        'POST',
        '/v1/products/$productId/reports',
        body: {'reason': reason, 'description': description},
      );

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
    if (base == null || !_allowed(base)) {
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
          final index = error['index'], reason = error['reason'];
          throw MarketException(
            code,
            field is String ? field : null,
            index is int ? index : null,
            reason is String ? reason : null,
          );
        }
      }
      throw const MarketException('server');
    }
  }
}
