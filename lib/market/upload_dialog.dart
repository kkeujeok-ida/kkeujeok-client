// Story 64.9: the upload popup (spec/market.md `POST /v1/products`).
// Everything entered stays through a failure, and one popup keeps one
// `productId`, so a retry cannot make a second product.
// Story 64.11: with `edit`, the same popup changes title, description and
// photos (`PATCH`).
// Story 68.3: with `replace`, it sends a new file of one product (`POST
// .../versions`); its id is then the `uploadId`.
import 'dart:async';

import 'package:flutter/foundation.dart' show compute, listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/ids.dart';
import '../model/user_icon.dart';
import '../ui/tool_icons_screen.dart';
import '../storage/user_assets.dart';
import '../ui/custom_assets.dart';
import '../ui/providers.dart';
import 'api.dart';
import 'diary.dart' show DiaryPages;
import 'draft.dart';
import 'my_products.dart' show MarketPhoto;
import 'upload_photos.dart';
import 'upload_sources.dart';
import 'validation.dart';

/// How the popup closed. [unapplied]: an earlier send had been published, so
/// the later changes are not in it. [stale]: the screen behind must load again.
/// [gone]: the edited product is no longer there. A saved edit pops the new
/// [MarketProduct] instead, and so does a replaced file.
enum UploadResult { done, unapplied, stale, gone }

const _maxPhotos = 5;
const _maxDescription = 1000;
const _staleCodes = {'termsRequired', 'nicknameRequired', 'blocked'};

/// The words of an icon pack refusal; null for the other codes. [index] counts
/// from 0.
String? _iconpackErrorText(
  AppLocalizations l,
  String code,
  int? index,
  String? reason,
) {
  final n = (index ?? 0) + 1;
  final text = switch (code) {
    'tooLarge' => l.marketErrorPackTooLarge,
    'notJson' => l.marketErrorPackNotJson,
    'wrongFormat' => l.marketErrorPackWrongFormat,
    'unsupportedVersion' => l.marketErrorPackUnsupportedVersion,
    'badIconCount' => l.marketErrorPackBadIconCount,
    'badName' => l.marketErrorPackBadName(n),
    'badIcon' => l.marketErrorPackBadIcon(n),
    _ => null,
  };
  if (text == null || reason == null) return text;
  return '$text (${iconErrorText(l, reason)})';
}

/// The words of an upload error code (the same as the web's).
String uploadErrorText(AppLocalizations l, String code) => switch (code) {
  'badIconCount' => l.marketErrorPackBadIconCount,
  'tooLarge' => l.marketErrorTooLarge,
  'badIcon' => l.marketErrorBadIcon,
  'unsupported' => l.marketErrorUnsupported,
  'tooSmall' => l.marketErrorTooSmall,
  'tooManyPixels' => l.marketErrorTooManyPixels,
  'notOnDevice' => l.marketErrorNotOnDevice,
  'badPhoto' => l.marketErrorBadPhoto,
  'notPdf' => l.marketErrorNotPdf,
  'encrypted' => l.marketErrorEncrypted,
  'corrupt' => l.marketErrorCorrupt,
  'tooManyPages' => l.marketErrorTooManyPages,
  'pageOutOfRange' => l.marketErrorPageOutOfRange,
  'pageDuplicate' => l.marketErrorPageDuplicate,
  'pageOrder' => l.marketErrorPageOrder,
  'badPhotoCount' => l.marketErrorBadPhotoCount,
  'badTitle' => l.marketErrorBadTitle,
  'badDescription' => l.marketErrorBadDescription,
  'rightsRequired' => l.marketErrorRightsRequired,
  'blocked' => l.marketErrorBlocked,
  'serviceFull' => l.marketErrorServiceFull,
  'userQuotaExceeded' => l.marketErrorUserQuotaExceeded,
  'rateLimited' => l.marketErrorUploadRateLimited,
  'termsRequired' => l.marketErrorTermsRequired,
  'nicknameRequired' => l.marketErrorNicknameRequired,
  'productIdTaken' => l.marketErrorProductIdTaken,
  'offline' => l.marketOffline,
  'unauthorized' => l.marketSignInAgain,
  // The brush file codes have the app's words already.
  'unsupportedVersion' => l.brushFileNewer,
  'notGzip' ||
  'notJson' ||
  'wrongFormat' ||
  'badTool' ||
  'badName' ||
  'badBrush' => l.brushFileInvalid,
  'badAssets' ||
  'tooManyAssets' ||
  'assetMissing' ||
  'hashMismatch' ||
  'assetRejected' => l.brushFileAssetBad,
  _ => l.marketFailed,
};

/// A description is counted in code points, as the server does.
final descriptionFormatter = TextInputFormatter.withFunction(
  (_, next) => next.text.runes.length <= _maxDescription ? next : _cut(next),
);

TextEditingValue _cut(TextEditingValue value) {
  final text = String.fromCharCodes(value.text.runes.take(_maxDescription));
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(
      offset: value.selection.end.clamp(0, text.length),
    ),
  );
}

String _itemErrorText(AppLocalizations l, MarketKind kind, MarketItem item) {
  if (kind == MarketKind.iconpack) {
    final pack = _iconpackErrorText(l, item.error!, item.index, item.reason);
    if (pack != null) return pack;
  }
  final text = uploadErrorText(l, item.error!);
  if (item.error != 'assetRejected') return text;
  final reason = switch (item.reason) {
    'tooLarge' => l.brushImageTooLarge,
    'tooManyPixels' => l.brushImageTooManyPixels,
    'unreadable' => l.brushImageUnreadable,
    'blank' => l.brushImageBlank,
    _ => l.brushImageUnsupported,
  };
  return '$text $reason';
}

class UploadDialog extends ConsumerStatefulWidget {
  const UploadDialog({
    super.key,
    required this.api,
    this.edit,
    this.replace,
    this.reload,
  });

  final MarketApi api;

  /// The product whose file is replaced.
  final MarketProduct? replace;

  /// The product to change; null for a new upload.
  final MarketProduct? edit;

  /// Loads the list behind an edit again; the edited product in it, null when
  /// it is gone.
  final Future<MarketProduct?> Function()? reload;

  @override
  ConsumerState<UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends ConsumerState<UploadDialog> {
  /// What an edit is compared with; a `badRequest` reads it again.
  late MarketProduct? _before = widget.edit;
  String _productId = newId();

  /// What the first send under [_productId] carried.
  List<Object?>? _firstSent;

  /// Some send under [_productId] got no clear answer: it may be stored.
  bool _unknownSent = false;
  late MarketKind _kind = widget.replace == null
      ? MarketKind.brush
      : MarketKind.values.byName(widget.replace!.kind);
  late final _presets = ref.read(penSlotsStoreProvider).readPresets();

  /// The chosen preset id, image hash or `file`; [_item] is its checked bytes.
  String _choice = '';
  MarketItem? _item;
  DiaryMarks _marks = noDiaryMarks;
  int _pick = 0; // only the newest choice counts
  late final _title = TextEditingController(text: widget.edit?.title);
  late final _description = TextEditingController(
    text: widget.edit?.description,
  );

  /// A photo without bytes is one the server has: `id` is its `photoId`.
  late final _photos = <({String id, Uint8List? bytes})>[
    for (final p in widget.edit?.photos ?? const []) (id: p.id, bytes: null),
  ];
  String? _photoError;
  int _shrinking = 0;
  bool _rights = false;
  bool _busy = false;
  bool _asking = false;
  bool _stale = false;
  MarketException? _error;

  late final _drafts = MarketDraftStore(ref.read(noteDataProvider).rootDir);
  late final _account = ref.read(authGatewayProvider).account?.sub ?? '';

  /// What the stored draft holds, to tell whether anything changed since.
  List<Object?>? _saved;

  /// What to say about the draft: `saved`, `restored` or `failed`.
  String? _draftNote;

  /// Something was entered: a draft read late must not cover it.
  bool _touched = false;

  List<Object?> get _snapshot => [
    _kind,
    _choice,
    _item?.file?.bytes,
    _marks.cover,
    _marks.papers.join(','),
    _title.text,
    _description.text,
    for (final p in _photos) p.id,
  ];

  bool get _entered =>
      _choice.isNotEmpty ||
      _title.text.isNotEmpty ||
      _description.text.isNotEmpty ||
      _photos.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (widget.edit == null && widget.replace == null) unawaited(_restore());
  }

  Future<void> _restore() async {
    final d = await _drafts.read(_account);
    if (d == null || !mounted || _touched) return;
    setState(() {
      _productId = d.productId;
      _kind = d.kind;
      _choice = d.choice;
      final file = d.file;
      _item = file == null
          ? null
          : (file: file, error: null, reason: null, index: null);
      _marks = d.marks;
      _title.text = d.title;
      _description.text = d.description;
      _photos
        ..clear()
        ..addAll([for (final p in d.photos) (id: p.id, bytes: p.bytes)]);
      _saved = _snapshot;
      _draftNote = 'restored';
    });
  }

  Future<void> _saveDraft() async {
    _touched = true;
    final now = _snapshot;
    var note = 'saved';
    try {
      await _drafts.write(
        _account,
        UploadDraft(
          productId: _productId,
          kind: _kind,
          choice: _choice,
          file: _item?.file,
          marks: _marks,
          title: _title.text,
          description: _description.text,
          photos: [
            for (final p in _photos)
              if (p.bytes case final bytes?) (id: p.id, bytes: bytes),
          ],
        ),
      );
    } catch (_) {
      note = 'failed';
    }
    if (!mounted) return;
    setState(() {
      if (note == 'saved') _saved = now;
      _draftNote = note;
    });
  }

  void _clearDraft() {
    unawaited(_drafts.delete(_account));
    _edit(() {
      _pick++;
      _productId = newId();
      _firstSent = null;
      _choice = '';
      _item = null;
      _marks = noDiaryMarks;
      _title.clear();
      _description.clear();
      _photos.clear();
      _photoError = null;
      _rights = false;
      _saved = null;
      _draftNote = null;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  bool get _photosChanged => !listEquals(
    [for (final p in _photos) p.id],
    [for (final p in _before!.photos) p.id],
  );

  bool get _dirty => switch (_before) {
    final before? =>
      _title.text != before.title ||
          _description.text != before.description ||
          _photosChanged ||
          _shrinking > 0,
    null when widget.replace != null => _choice.isNotEmpty || _rights,
    null =>
      !(_saved != null &&
              !_rights &&
              _shrinking == 0 &&
              listEquals(_saved, _snapshot)) &&
          (_entered || _shrinking > 0 || _rights),
  };

  bool get _ready => widget.replace != null
      ? _item?.file != null && _rights
      : _title.text.trim().isNotEmpty &&
            _photos.isNotEmpty &&
            _shrinking == 0 &&
            (widget.edit != null ? _dirty : _item?.file != null && _rights);

  void _edit(VoidCallback change) => setState(() {
    _touched = true;
    change();
    _error = null;
  });

  /// ×, a tap outside and Android back all come here.
  Future<void> _requestClose() async {
    if (_asking) return;
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    if (_dirty) {
      final l = AppLocalizations.of(context);
      _asking = true;
      final close = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          content: Text(
            !_busy
                ? l.marketUploadDiscard
                : widget.edit != null
                ? l.marketMineDiscardBusy
                : l.marketUploadDiscardBusy,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.marketUploadKeep),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l.marketUploadClose),
            ),
          ],
        ),
      );
      _asking = false;
      if (close != true || !route.isActive) return;
    }
    // The edit on the way may already be stored.
    if (_busy) unawaited(widget.reload?.call());
    navigator.pop(_stale ? UploadResult.stale : null);
  }

  Future<void> _choose(
    String choice,
    Future<MarketItem> Function() make,
  ) async {
    final mine = ++_pick;
    _edit(() {
      _choice = choice;
      _item = null;
      _marks = noDiaryMarks; // the marks belong to the pages of one file
    });
    MarketItem item;
    try {
      item = await make();
    } catch (_) {
      item = (file: null, error: 'failed', reason: null, index: null);
    }
    if (mounted && mine == _pick) setState(() => _item = item);
  }

  /// An icon pack's choice is the chosen hashes.
  void _toggleIcon(List<CatalogIcon> mine, String hash) {
    final picked = _choice.split(',').toSet();
    if (!picked.remove(hash)) picked.add(hash);
    final next = [
      for (final c in mine)
        if (picked.contains(c.sha256)) c,
    ];
    if (next.isEmpty) {
      _edit(() {
        _pick++;
        _choice = '';
        _item = null;
      });
      return;
    }
    final l = AppLocalizations.of(context);
    unawaited(
      _choose(
        next.map((c) => c.sha256).join(','),
        () => iconsItem(next, l.iconUnnamed),
      ),
    );
  }

  Future<void> _pickFile() async {
    final kind = _kind;
    final List<MarketFile> files;
    try {
      files = await ref.read(marketPickerProvider)(kind);
    } catch (_) {
      if (mounted) {
        _edit(
          () =>
              _item = (file: null, error: 'failed', reason: null, index: null),
        );
      }
      return;
    }
    if (!mounted || files.isEmpty || kind != _kind) return;
    await _choose('file', () => checkItem(kind, files.first));
  }

  Future<void> _addPhotos() async {
    final List<MarketFile> files;
    try {
      files = await ref.read(marketPickerProvider)(
        MarketKind.cover,
        photos: true,
      );
    } catch (_) {
      if (mounted) _edit(() => _photoError = 'badPhoto');
      return;
    }
    if (!mounted || files.isEmpty) return;
    final room = _maxPhotos - _photos.length - _shrinking;
    final taken = files.take(room < 0 ? 0 : room).toList();
    _edit(() {
      _photoError = files.length > taken.length ? 'badPhotoCount' : null;
      _shrinking += taken.length;
    });
    for (final f in taken) {
      Uint8List? small;
      try {
        small = await compute(shrinkPhoto, f.bytes);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _shrinking--;
        if (small != null) {
          _photos.add((id: newId(), bytes: small));
        } else {
          _photoError = 'badPhoto';
        }
      });
    }
  }

  Future<void> _publish() async {
    if (!_ready || _busy) return;
    if (widget.replace case final product?) return _replaceFile(product);
    final title = marketText('title', _title.text);
    final description = marketText('description', _description.text);
    for (final check in [title, description]) {
      if (check['ok'] != true) {
        setState(() => _error = MarketException(check['error'] as String));
        return;
      }
    }
    final edit = _before;
    if (edit != null) {
      return _save(
        edit,
        title['value'] as String,
        description['value'] as String,
      );
    }
    final file = _item?.file;
    if (file == null) return;
    // Byte lists compare by identity: another file or photo is a change.
    final sending = [
      _kind,
      file.bytes,
      _marks.cover,
      _marks.papers.join(','),
      title['value'],
      description['value'],
      for (final p in _photos) p.bytes,
    ];
    final changed = !listEquals(_firstSent ??= sending, sending);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final existing = await widget.api.upload(
        meta: {
          'productId': _productId,
          'kind': _kind.name,
          'title': title['value'],
          'description': description['value'],
          'rightsConfirmed': _rights,
          if (_kind == MarketKind.diary)
            'pages': {'cover': _marks.cover, 'papers': _marks.papers},
        },
        file: file,
        photos: [for (final p in _photos) p.bytes!],
      );
      unawaited(_drafts.delete(_account));
      if (!mounted || !route.isActive) return;
      navigator.popUntil((r) => r == route); // an open "close?" goes too
      navigator.pop(
        existing && changed ? UploadResult.unapplied : UploadResult.done,
      );
    } on MarketException catch (e) {
      if (!mounted) return;
      if (e.code == 'productIdTaken') {
        _productId = newId(); // that id can never succeed
        _firstSent = null;
        _unknownSent = false;
      } else if (e.code == 'offline' || e.code == 'server') {
        _unknownSent = true;
      } else if (!_unknownSent) {
        _firstSent = null; // refused: nothing was created
      }
      if (_staleCodes.contains(e.code)) _stale = true;
      setState(() {
        _error = e;
        _busy = false;
      });
    }
  }

  Future<void> _replaceFile(MarketProduct product) async {
    final file = _item!.file!;
    final sending = [file.bytes, _marks.cover, _marks.papers.join(',')];
    final changed = !listEquals(_firstSent ??= sending, sending);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    final reload = widget.reload;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.api.newVersion(
        product.productId,
        meta: {
          'uploadId': _productId,
          'rightsConfirmed': _rights,
          if (_kind == MarketKind.diary)
            'pages': {'cover': _marks.cover, 'papers': _marks.papers},
        },
        file: file,
      );
      // Closed while sending: the list reads what this answer changed.
      if (!mounted || !route.isActive) {
        unawaited(reload?.call());
        return;
      }
      navigator.popUntil((r) => r == route); // an open "close?" goes too
      navigator.pop(r.existing && changed ? UploadResult.unapplied : r.product);
    } on MarketException catch (e) {
      if (!mounted || !route.isActive) return;
      if (e.code == 'notFound' || e.code == 'notOwner') {
        navigator.popUntil((r) => r == route);
        navigator.pop(UploadResult.gone);
        return;
      }
      if (e.code == 'offline' || e.code == 'server') {
        _unknownSent = true;
      } else if (!_unknownSent) {
        _firstSent = null; // refused: nothing was stored
      }
      if (_staleCodes.contains(e.code)) _stale = true;
      setState(() {
        _error = e;
        _busy = false;
      });
    }
  }

  Future<void> _save(
    MarketProduct before,
    String title,
    String description,
  ) async {
    final newTitle = title == before.title ? null : title;
    final newDescription = description == before.description
        ? null
        : description;
    final photos = _photosChanged
        ? [
            for (final p in _photos)
              (keep: p.bytes == null ? p.id : null, bytes: p.bytes),
          ]
        : null;
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    final reload = widget.reload;
    void close(Object? result) {
      // Closed while sending: the list reads what this answer changed.
      if (!mounted || !route.isActive) {
        unawaited(reload?.call());
        return;
      }
      navigator.popUntil((r) => r == route); // an open "close?" goes too
      navigator.pop(result);
    }

    // Only spaces around the title.
    if (newTitle == null && newDescription == null && photos == null) {
      return close(null);
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      close(
        await widget.api.update(
          before.productId,
          title: newTitle,
          description: newDescription,
          photos: photos,
        ),
      );
    } on MarketException catch (e) {
      if (!mounted || !route.isActive) return close(null);
      if (e.code == 'notFound' || e.code == 'notOwner') {
        return close(UploadResult.gone);
      }
      // The product may have changed since it was read (a stale `photoId`).
      if (e.code == 'badRequest' && reload != null) {
        final fresh = await reload();
        if (!mounted || !route.isActive) return;
        if (fresh == null) return close(UploadResult.gone);
        _rebase(fresh);
      }
      if (_staleCodes.contains(e.code)) _stale = true;
      setState(() {
        _error = e;
        _busy = false;
      });
    }
  }

  /// What was not touched follows [fresh]; what was entered stays.
  void _rebase(MarketProduct fresh) {
    final old = _before!;
    if (_title.text == old.title) _title.text = fresh.title;
    if (_description.text == old.description) {
      _description.text = fresh.description;
    }
    final kept = {for (final p in fresh.photos) p.id};
    if (_photosChanged) {
      _photos.removeWhere((p) => p.bytes == null && !kept.contains(p.id));
    } else {
      _photos
        ..clear()
        ..addAll([for (final id in kept) (id: id, bytes: null)]);
    }
    _before = fresh;
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    var ok = false;
    try {
      ok = await widget.api.signIn();
    } on MarketException catch (_) {}
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    const gap = SizedBox(height: KkjTokens.spacing4);
    Widget live(String text, [TextStyle? style]) => Semantics(
      liveRegion: true,
      container: true,
      child: Text(text, style: style),
    );
    Widget alert(String text) =>
        live(text, TextStyle(color: theme.colorScheme.error));
    Widget section(String title, List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: theme.textTheme.titleSmall),
        ),
        const SizedBox(height: KkjTokens.spacing2),
        ...children,
      ],
    );
    Widget choice(
      String label,
      bool selected,
      VoidCallback onTap, [
      Widget? art,
    ]) => ChoiceChip(
      avatar: art,
      label: Text(label),
      selected: selected,
      onSelected: _busy ? null : (_) => onTap(),
    );
    Widget chips(List<Widget> children) => Wrap(
      spacing: KkjTokens.spacing2,
      runSpacing: KkjTokens.spacing2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );

    final store = ref.read(assetStoreProvider);
    final kind = _kind;
    final edit = _before;
    final replacing = widget.replace != null;
    final List<Widget> appItems;
    if (edit != null) {
      appItems = const [];
    } else if (kind == MarketKind.diary) {
      appItems = const [];
    } else if (kind == MarketKind.iconpack) {
      final mine = [
        for (final c
            in ref.watch(userIconsProvider).value?.catalog ??
                const <CatalogIcon>[])
          if (c.productId == null) c,
      ];
      final picked = _choice.split(',');
      appItems = [
        for (final (i, c) in mine.indexed)
          choice(
            iconLabel(l, c, i),
            picked.contains(c.sha256),
            () => _toggleIcon(mine, c.sha256),
            IconPreview(c.icon),
          ),
      ];
    } else if (kind == MarketKind.brush) {
      appItems = [
        for (final p in _presets)
          choice(
            p.name,
            _choice == p.id,
            () => _choose(p.id, () => presetItem(p, store)),
          ),
      ];
    } else {
      final list = kind == MarketKind.paper
          ? CustomKind.paper
          : CustomKind.cover;
      final mine =
          ref.watch(userAssetListProvider(list)).value ?? const <UserAsset>[];
      appItems = [
        for (final (i, a) in mine.indexed)
          choice(
            userAssetName(l, a, i),
            _choice == a.hash,
            () => _choose(a.hash, () => userItem(kind, a, store)),
            UserImage(a.hash),
          ),
      ];
    }
    final error = _error;
    final item = _item;
    final busyText = edit != null
        ? l.marketMineSaving
        : l.marketUploadPublishing;
    String errorText(MarketException e) {
      final pack =
          kind == MarketKind.iconpack && edit == null && e.field != 'photos'
          ? _iconpackErrorText(l, e.code, e.index, e.reason)
          : null;
      final text = edit != null && e.code == 'rateLimited'
          ? l.marketRateLimited
          : pack ?? uploadErrorText(l, e.code);
      return e.field == 'photos' ? l.marketUploadPhotoError(text) : text;
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_requestClose());
      },
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(
          horizontal: KkjTokens.spacing6,
          vertical: KkjTokens.spacing5,
        ),
        child: SizedBox(
          width: double.maxFinite,
          height: double.maxFinite,
          child: Padding(
            padding: const EdgeInsets.all(KkjTokens.spacing5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          replacing
                              ? l.marketReplaceFile
                              : edit != null
                              ? l.marketMineEdit
                              : l.marketUpload,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l.marketUploadClose,
                      icon: const Icon(Icons.close),
                      onPressed: _requestClose,
                    ),
                  ],
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (edit == null) ...[
                          if (!replacing)
                            section(l.marketUploadKind, [
                              chips([
                                for (final k in MarketKind.values)
                                  choice(
                                    switch (k) {
                                      MarketKind.brush =>
                                        l.marketUploadKindBrush,
                                      MarketKind.paper =>
                                        l.marketUploadKindPaper,
                                      MarketKind.cover =>
                                        l.marketUploadKindCover,
                                      MarketKind.diary =>
                                        l.marketUploadKindDiary,
                                      MarketKind.iconpack =>
                                        l.marketUploadKindIconpack,
                                    },
                                    _kind == k,
                                    () {
                                      if (_kind == k) return;
                                      _edit(() {
                                        _pick++;
                                        _kind = k;
                                        _choice = '';
                                        _item = null;
                                        _marks = noDiaryMarks;
                                      });
                                    },
                                  ),
                              ]),
                            ]),
                          gap,
                          section(l.marketUploadItem, [
                            chips([
                              ...appItems,
                              if (appItems.isEmpty && kind != MarketKind.diary)
                                Text(l.marketUploadNoItems),
                              OutlinedButton(
                                onPressed: _busy ? null : _pickFile,
                                child: Text(l.marketUploadPickFile),
                              ),
                            ]),
                            if (_choice == 'file' && item?.file != null)
                              Text(l.marketUploadPicked(item!.file!.name)),
                            if (item?.error != null)
                              alert(_itemErrorText(l, kind, item!)),
                          ]),
                          if (kind == MarketKind.diary)
                            if (item?.file case final f?) ...[
                              gap,
                              DiaryPages(
                                bytes: f.bytes,
                                marks: _marks,
                                onChanged: _busy
                                    ? null
                                    : (m) => _edit(() => _marks = m),
                              ),
                            ],
                          gap,
                        ],
                        if (!replacing) ...[
                          TextField(
                            controller: _title,
                            enabled: !_busy,
                            decoration: InputDecoration(
                              labelText: l.marketUploadName,
                            ),
                            onChanged: (_) => _edit(() {}),
                          ),
                          gap,
                          TextField(
                            controller: _description,
                            enabled: !_busy,
                            minLines: 3,
                            maxLines: 6,
                            inputFormatters: [descriptionFormatter],
                            decoration: InputDecoration(
                              labelText: l.marketUploadDescription,
                            ),
                            onChanged: (_) => _edit(() {}),
                          ),
                          gap,
                          section(l.marketUploadPhotos, [
                            chips([
                              for (final (i, p) in _photos.indexed)
                                Row(
                                  key: ValueKey(p.id),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (p.bytes case final bytes?)
                                      Image.memory(
                                        bytes,
                                        width: KkjTokens.spacing7,
                                        height: KkjTokens.spacing7,
                                        cacheWidth: 200,
                                        fit: BoxFit.cover,
                                        semanticLabel: l.marketUploadPhotoAlt(
                                          _title.text,
                                          i + 1,
                                          _photos.length,
                                        ),
                                      )
                                    else
                                      SizedBox.square(
                                        dimension: KkjTokens.spacing7,
                                        child: MarketPhoto(
                                          edit!.photos
                                              .firstWhere((x) => x.id == p.id)
                                              .url,
                                          label: l.marketUploadPhotoAlt(
                                            _title.text,
                                            i + 1,
                                            _photos.length,
                                          ),
                                          cacheWidth: 200,
                                        ),
                                      ),
                                    IconButton(
                                      tooltip: l.marketUploadRemovePhoto(i + 1),
                                      icon: const Icon(Icons.close),
                                      onPressed: _busy
                                          ? null
                                          : () => _edit(() {
                                              _photos.remove(p);
                                              _photoError = null;
                                            }),
                                    ),
                                  ],
                                ),
                              if (_photos.length < _maxPhotos)
                                OutlinedButton(
                                  onPressed: _busy ? null : _addPhotos,
                                  child: Text(l.marketUploadAddPhoto),
                                ),
                            ]),
                            if (_shrinking > 0) live(l.marketUploadPreparing),
                            if (_photoError != null)
                              alert(uploadErrorText(l, _photoError!)),
                          ]),
                        ],
                        if (edit == null) ...[
                          gap,
                          CheckboxListTile(
                            value: _rights,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(l.marketUploadRights),
                            onChanged: _busy
                                ? null
                                : (v) => _edit(() => _rights = v ?? false),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // Outside the scroll: always in sight after [게시하기].
                if (error != null) alert(errorText(error)),
                if (error?.code == 'unauthorized')
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _busy ? null : _signIn,
                      child: Text(l.signInWithGoogle),
                    ),
                  ),
                if (_busy) ...[
                  live(busyText),
                  LinearProgressIndicator(semanticsLabel: busyText),
                ],
                if (edit == null && !replacing)
                  if (_draftNote case final note?)
                    live(switch (note) {
                      'saved' => l.marketDraftSaved,
                      'restored' => l.marketDraftRestored,
                      _ => l.marketDraftFailed,
                    }),
                const SizedBox(height: KkjTokens.spacing3),
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: KkjTokens.spacing2,
                  children: [
                    if (edit == null && !replacing) ...[
                      if (_saved != null)
                        TextButton(
                          onPressed: _busy ? null : _clearDraft,
                          child: Text(l.marketDraftClear),
                        ),
                      TextButton(
                        onPressed: _entered && _shrinking == 0 && !_busy
                            ? _saveDraft
                            : null,
                        child: Text(l.marketDraftSave),
                      ),
                    ],
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(
                          0,
                          KkjTokens.spacingHitMinAndroid,
                        ),
                      ),
                      onPressed: _ready && !_busy ? _publish : null,
                      child: Text(
                        replacing
                            ? l.marketReplaceFile
                            : edit != null
                            ? l.marketSave
                            : l.marketUploadPublish,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
