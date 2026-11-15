// Spec rules of spec/custom.md: custom.accept, custom.coverId. Pure.

const customMaxBytes = 2097152;
const customSideMin = 64, customSideMax = 4096;
const customLimit = 20;

final _hex64 = RegExp(r'^[0-9a-f]{64}$');

/// `custom.accept`: `{ext}` or `{error}`. [head] is the first 12 bytes as hex.
Map<String, Object?> customAccept(
  String head,
  int size,
  int width,
  int height,
  int count,
) {
  final String ext;
  if (head.startsWith('ffd8ff')) {
    ext = 'jpg';
  } else if (head.startsWith('89504e470d0a1a0a')) {
    ext = 'png';
  } else {
    return {'error': 'unsupported'};
  }
  if (size > customMaxBytes) return {'error': 'tooLarge'};
  if (width < customSideMin || height < customSideMin) {
    return {'error': 'tooSmall'};
  }
  if (width > customSideMax || height > customSideMax) {
    return {'error': 'tooManyPixels'};
  }
  if (count >= customLimit) return {'error': 'limitReached'};
  return {'ext': ext};
}

const userCoverPrefix = 'cover:user-';

/// The asset hash of a `cover:user-<sha256>` id, else null (`custom.coverId`).
String? userCoverAsset(Object? coverId) {
  if (coverId is! String || !coverId.startsWith(userCoverPrefix)) return null;
  final h = coverId.substring(userCoverPrefix.length);
  return _hex64.hasMatch(h) ? h : null;
}
