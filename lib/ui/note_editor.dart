import 'dart:async';
import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show compute;

import 'package:flutter/gestures.dart';

import 'kk.dart';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart'
    show
        HardwareKeyboard,
        KeyDownEvent,
        KeyEvent,
        KeyUpEvent,
        HapticFeedback,
        LogicalKeyboardKey,
        PhysicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'snack.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/element_clipboard.dart';
import '../model/brush.dart' show brushResolve;
import '../model/eraser.dart';
import '../model/gestures.dart'
    show gestureAxis, gestureDoubleTap, gestureTwoFinger, gestureValue;
import '../model/fill_region.dart';
import '../export/page_raster.dart';
import '../model/ids.dart';
import '../model/image_rules.dart';
import '../model/note.dart';
import '../model/number.dart';
import '../model/page_view_mode.dart';
import '../model/pen.dart';
import '../model/pen_only.dart';
import '../model/layers.dart';
import '../model/link.dart';
import '../model/select.dart';
import '../model/shape.dart';
import '../model/sticky.dart';
import '../model/tape_hit.dart';
import '../model/straighten.dart';
import '../model/text_layout.dart';
import '../model/toolbar_pos.dart';
import '../platform/gesture_exclusion.dart';
import '../platform/pen_key.dart';
import '../ops/history.dart';
import '../ops/ops.dart';
import '../ops/resolve_conflict.dart';
import '../model/brush_advanced.dart';
import '../render/asset_images.dart';
import '../render/brush_assets.dart';
import '../render/pdf_pages.dart';
import '../model/pdf_rules.dart'
    show isPdfBackground, pdfLinkHit, pdfLinkTarget;
import '../model/canvas_rules.dart';
import '../export/canvas_png.dart';
import '../render/page_painter.dart';
import '../render/selection_painter.dart';
import '../render/zoom_snap.dart';
import '../storage/image_intake.dart';
import '../sync/merge_step.dart';
import '../sync/version_history.dart' show RestoreFailure;
import 'conflict_sheet.dart';
import 'page_overview.dart';
import 'dock_dialog.dart';
import 'eraser_dialog.dart';
import 'sticky_dialog.dart';
import 'tool_visibility_screen.dart';
import 'laser.dart';
import 'fill_dialog.dart';
import 'layer_panel.dart';
import 'link_dialog.dart';
import 'note_order.dart';
import 'page_layout.dart';
import '../model/puck_pos.dart';
import '../model/toolbar_options.dart';
import '../model/tool_visibility.dart';
import 'pen_toolbar.dart';
import '../storage/hint_store.dart';
import '../storage/last_view_store.dart';
import 'export_save.dart';
import 'providers.dart';
import 'received.dart';
import 'selection_menu.dart';
import 'view_options.dart';
import 'sync_banner.dart';
import 'sync_display.dart';
import 'sync_indicator.dart';
import 'text_edit.dart';
import 'text_format_bar.dart';
import '../model/split_pens.dart';
import 'split_controls.dart';
import 'pen_color_picker.dart';
import '../model/pen_palette.dart';
import 'puck.dart';
import 'toolbar_dock.dart';
import 'export_screen.dart';
import 'version_history.dart';

/// The writing screen: page, toolbar and the top-left `editor-corner`.
/// Input goes through `History.doOp(addStroke)`; every stroke is saved
/// through one serial queue.
class NoteEditor extends ConsumerStatefulWidget {
  const NoteEditor({
    super.key,
    required this.note,
    this.openResolveSheet = false,
    this.onHop,
    this.arrival,
  });

  final Note note;

  /// Moves to another note (the library replaces this route); null when the
  /// editor was not opened from the library.
  final NoteHop? onHop;

  /// Set when this editor was reached by a hop from another note.
  final NoteArrival? arrival;

  /// The library card of a conflicted note opens the resolve sheet at once.
  final bool openResolveSheet;

  @override
  ConsumerState<NoteEditor> createState() => _NoteEditorState();
}

// Toolbar height: the 34 dp buttons of the pen toolbar.
const double _toolbarHeight = 34;

/// Who owns the touches right now. The first input keeps them until every
/// contact is up; a stylus/mouse is the one exception and takes over.
enum _Mode { none, touchStroke, touchIdle, gesture, ignored, pen }

/// A PDF link on note page [pageId]: a PDF page number or a web address.
/// A PDF link goes to the PDF page [page], a link of the note to [toId].
typedef _PageLink = ({String pageId, int? page, String? toId, String? uri});

/// True once a stylus has been seen (hover or contact) in this app run: from
/// then on a finger never draws, it only pinches and pans. A device that has a
/// pen is a pen device; fingers and palms must not leave ink next to it.
bool _stylusSeen = false;

@visibleForTesting
void resetStylusSeen() => _stylusSeen = false;

enum _Tool { pen, lasso, text, eraser, shape, fill, pick, laser, sticky }

/// A press on a sticky's band, corner or ⋯ (spec/sticky.md): [from] and
/// [screen] are the press (document, screen), [rect] the place shown now.
class _StickyDrag {
  _StickyDrag(this.pageId, this.sticky, this.part, this.from, this.screen)
    : rect = stickyRect(sticky);

  final String pageId;
  final Map<String, dynamic> sticky;
  final StickyPart part;
  final Offset from, screen;
  Rect rect;
  bool moved = false;

  Map<String, dynamic> get shown => {
    ...sticky,
    'x': rect.left,
    'y': rect.top,
    'width': rect.width,
    'height': rect.height,
  };
}

enum _XKind { move, scale, rotate, width, reshape }

// A selection drag: [box] is the selection's document box, [down] where it
// began (document coordinates), [last] the latest pointer position (screen).
class _Xf {
  _Xf(this.kind, this.corner, this.box, this.down, this.last, [this.angle = 0]);
  final _XKind kind;
  final int corner; // scale: 0 top-left, clockwise
  // The selection frame (document coordinates, centered where the frame is)
  // and the angle in radians the frame is turned by.
  final Rect box;
  final double angle;
  final Offset down;
  Offset last;
}

// No resize goes below this factor (the op rejects non-positive ones).
const _minScale = 0.05;

/// The text box being edited: nothing is stored until it is confirmed.
/// [element] is null for a new box.
class _TextEdit {
  _TextEdit({
    required this.pageId,
    this.stickyId,
    required this.element,
    required this.base,
    required this.x,
    required this.y,
    required this.width,
    required this.rotation,
    required this.ctl,
  });

  final String pageId;

  /// The sticky the box is in; [x], [y] are then relative to it.
  final String? stickyId;
  final Map<String, dynamic>? element;
  final Map<String, dynamic> base;
  final double x, y, rotation;

  /// Changes while a side handle is dragged.
  double width;
  final StyledTextController ctl;
  final focus = FocusNode();
}

/// What the view does when the screen size changes.
enum _Fit { width, page, free }

// A second finger this soon after the first turns the stroke into a gesture.
const _secondFinger = Duration(milliseconds: 150);
const _zoomStep = 1.25;

class _NoteEditorState extends ConsumerState<NoteEditor>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final History _history = _sessionHistory();
  late final _store = ref.read(noteStoreProvider);
  late final _openNote = ref.read(openNoteProvider);
  late final _coordinator = ref.read(uploadCoordinatorProvider);
  late final _hosts = ref.read(mergeHostsProvider);
  late final MergeHost _host = _applyMerge;

  /// `lastSeenRemoteSeq` of `sync.json` (spec `merge.seqAfterMerge`): the
  /// next operation takes `max(page.seq, this) + 1`.
  int _lastSeen = 0;
  // One outline cache per page: a shared one would drop the other pages'.
  final _caches = <String, StrokePathCache>{};
  final _tick = ValueNotifier<int>(0);

  /// The stored part of a page repaints on [_tick] except while a plain pen
  /// stroke is being drawn: that stroke has its own layer ([PaintPart.live]),
  /// so a pen move does not redraw the paper and every stroke.
  late final _baseTick = ValueNotifier<int>(0);
  void _forwardTick() {
    if (_pointer != null &&
        !_erasing &&
        !_lassoing &&
        _xf == null &&
        _sd == null &&
        _selPinchPreview() == null) {
      return;
    }
    _baseTick.value++;
  }

  /// True when the pen or fountain pen (no pencil grain) is the tool: its
  /// live stroke is drawn in a layer above the page.
  bool get _splitLive {
    if (_tool != _Tool.pen || (_pen.tool != 'pen' && _pen.tool != 'fountain')) {
      return false;
    }
    return !brushDraw({
      'tool': _pen.tool,
      'brush': _pen.brush,
      'points': const [],
      'usePressure': _pen.usePressure,
    }).grain;
  }

  late final _assetSync = ref.read(assetSyncProvider);
  late final _assetStore = ref.read(assetStoreProvider);
  late final _images = AssetImages(_assetStore, _assetSync);
  late final _pdf = PdfPages(_assetStore, _assetSync);

  // Saves coalesce: at most one write runs, and only the newest snapshot
  // waits behind it. [_failed] is the snapshot the last write could not save.
  Future<void>? _running;
  Note? _latest;
  Note? _failed;
  bool _leaving = false;
  bool _hopping = false;
  final _menu = MenuController();
  final _three = _ThreeTouch();
  // The content pushed aside when a swipe finds no neighbour (Story 5.13).
  double _bx = 0;
  String? _chip;
  Timer? _chipTimer;
  Timer? _backTimer;
  NoteArrival? _back;

  int? _pointer; // the one pointer that is drawing
  String? _liveId; // id of the stroke being drawn
  // The page the stroke in progress belongs to and that page's top-left in
  // document coordinates (strokes use the touched page's coordinates).
  String? _strokePageId;
  Offset _origin = Offset.zero;
  // Completed when the stroke in progress ends (value: its page id), so a
  // merge waits for it and the finished stroke is in the sidecar (Story 3.19).
  Completer<String?>? _strokeDone;
  // The pre-merge version of a page whose stroke was in progress when a
  // conflict locked it: shown, never saved, gone with the editor.
  Map<String, dynamic>? _held;
  // A write on a locked page: the banner stressed for a moment, and the
  // assertive notice at most once a second.
  bool _emphasis = false;
  Timer? _emphasisTimer;
  DateTime? _announcedAt;
  Duration _t0 = Duration.zero;
  final _points = <List<num>>[];
  // Line straightening of the stroke in progress (spec/pen-feel.md):
  // [_holdAnchor] is the still-detection anchor, [_holdDead] once a second
  // pointer or a palm came.
  bool _holdOn = false, _straight = false, _holdDead = false;
  // The pen draws only straight lines (Pen.lineMode), fixed at the press.
  bool _line = false;
  // Story 26.6: the shape a held stroke would become (shown, made on up), and
  // a short flash of the preview when it appears.
  // Story 26.12: [_heldShape] follows the pen (`shape.holdResize`) from
  // [_heldShape0] as recognized, with [_heldP0] the pen then.
  Map<String, dynamic>? _heldShape, _heldShape0;
  List<num>? _heldP0;
  bool _flash = false;
  // The shape tool (Story 26.4): the stroke in progress is a shape dragged
  // from the first point; the kind and the toolbar ratio lock are UI state.
  bool _shaping = false;
  String _shapeKind = 'rect';
  final _shapeBtn = GlobalKey();
  final _eraserBtn = GlobalKey();
  final _fillBtn = GlobalKey();
  final _pickBtn = GlobalKey();
  final _laserBtn = GlobalKey();
  final _toolsBtn = GlobalKey();
  final _addBtn = GlobalKey();
  // Paint bucket options (spec/fill.md): a device choice, not stored in the note.
  int _fillTol = 16, _fillGap = 0;
  List<num>? _holdAnchor;
  Timer? _holdTimer;
  PageViewport? _vp;
  late final _lastViews = ref.read(lastViewStoreProvider);
  // Where the note was last looked at, and the view made from it: while [_vp]
  // is still that view, a new layout or document places it again.
  LastView? _resumeAt;
  PageViewport? _resumed;
  // The scale badge at the top right: whole percent, null when hidden.
  final _zoomBadge = ValueNotifier<int?>(null);
  Timer? _zoomBadgeTimer;
  _Fit _fit = _Fit.width;
  Size _size = Size.zero;
  EdgeInsets _padding = EdgeInsets.zero;

  _Mode _mode = _Mode.none;
  final _touches = <int, Offset>{}; // every touch down, by pointer

  // Canvas view rotation (Story 40.2): display only, never saved or exported.
  // The page layer is turned by [_viewRot] about the view center; every pointer
  // event is turned back before the editor sees it. [_raw] keeps the touches
  // as the screen gives them: the twist angle is read from those.
  double _viewRot = 0;
  final _raw = <int, Offset>{};
  double _rotAcc = 0, _rotPrev = 0, _rot0 = 0;
  bool _rotLock = false;
  static const _rotDead = 0.1; // rad: a twist under this is not a rotation

  Offset _unrot(Offset p) {
    if (_viewRot == 0) return p;
    final c = _size.center(Offset.zero), d = p - c;
    final co = math.cos(-_viewRot), si = math.sin(-_viewRot);
    return c + Offset(d.dx * co - d.dy * si, d.dx * si + d.dy * co);
  }

  T _mapEv<T extends PointerEvent>(T e) {
    final u = _unrot(e.localPosition);
    if (u == e.localPosition) return e;
    return e.copyWith(position: e.position + (u - e.localPosition)) as T;
  }

  void _rotAngle() {
    final a = _raw[_gA], b = _raw[_gB];
    if (a == null || b == null) return;
    final ang = (b - a).direction;
    var d = ang - _rotPrev;
    while (d > math.pi) {
      d -= 2 * math.pi;
    }
    while (d < -math.pi) {
      d += 2 * math.pi;
    }
    _rotPrev = ang;
    _rotAcc += d;
    if (!_rotLock && _rotAcc.abs() < _rotDead) return;
    _rotLock = true;
    _viewRot = _rot0 + _rotAcc;
    for (final id in _touches.keys.toList()) {
      final r = _raw[id];
      if (r != null) _touches[id] = _unrot(r);
    }
  }

  void _onDown(PointerDownEvent e) {
    if (!_isCanvas) return _down(e);
    _raw[e.pointer] = e.localPosition;
    // No ink while the canvas is being turned.
    if (e.kind != PointerDeviceKind.touch && _mode == _Mode.gesture) return;
    _down(_mapEv(e));
  }

  void _onMove(PointerMoveEvent e) {
    if (!_isCanvas) return _move(e);
    _raw[e.pointer] = e.localPosition;
    if (_mode == _Mode.gesture && (e.pointer == _gA || e.pointer == _gB)) {
      _rotAngle();
    }
    _move(_mapEv(e));
  }

  void _onUp(PointerUpEvent e) {
    if (!_isCanvas) return _up(e);
    final m = _mapEv(e);
    _raw.remove(e.pointer);
    _up(m);
  }

  void _onCancel(PointerCancelEvent e) {
    if (!_isCanvas) return _cancel(e);
    final m = _mapEv(e);
    _raw.remove(e.pointer);
    _cancel(m);
  }

  int _firstId = -1, _gA = -1, _gB = -1;
  Duration _firstDown = Duration.zero;
  double _s0 = 1, _d0 = 1;
  String _two = 'undecided'; // gestures.twoFinger of this gesture
  String _twoNext = 'undecided'; // its answer to the last event
  Offset _a0 = Offset.zero, _b0 = Offset.zero; // the fingers at start
  Offset _f0 = Offset.zero; // screen center of the fingers at start
  Offset _p0 = Offset.zero; // page point under the fingers' center at start

  late final _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  )..addListener(_animate);
  PageViewport? _from, _to;
  double? _rotFrom; // a running animation also turns the rotation to 0

  // Double tap (Story 49.2): the last one-finger tap, and the most fingers
  // down since the tap before it began.
  ({Offset at, int up})? _dtFirst;
  int _dtFingers = 0;

  // Page turn (spec pageview.snap): the unit shown when a move began, whether
  // a finger moved the view, the pan speed along the axis (px/s) and when.
  bool _turned = false;
  int _turnFrom = 0;
  double _turnVel = 0;
  Duration _turnT = Duration.zero, _upT = Duration.zero;

  final _slotFocus = FocusNode();
  final _canvasFocus = FocusNode();
  bool _sheetOpen = false;

  _Tool _tool = _Tool.pen;
  // The selection is UI state only: no op, no save. One page (Epic 4).
  String? _selPage;
  Set<String> _selected = {};
  // The lasso in progress (document coordinates) and whether the pointer has
  // left the tap slop since it went down.
  bool _lassoing = false;
  // The stroke in progress erases (eraser tool, stylus button, eraser end).
  bool _erasing = false;
  // Eraser cursor: screen point (hover or stroke), null when not shown.
  final _eraserAt = ValueNotifier<Offset?>(null);
  bool _erasedNote = false; // the last erase changed the note
  final _lassoPts = <Offset>[];
  Offset _lassoDown = Offset.zero;
  bool _lassoMoved = false;

  // ---- images (Story 4.12) ----------------------------------------------

  void _onAssets() {
    if (!mounted) return;
    _tick.value++;
    _baseTick.value++;
    setState(() {});
  }

  /// Fetches the assets the note lacks and asks Drive about the others.
  void _syncAssets() {
    final m = <String, String>{};
    for (final p in _pages) {
      for (final e in p['elements'] as List) {
        if (e is Map && e['type'] == 'image' && e['asset'] is String) {
          m[e['asset'] as String] = '${e['ext']}';
        }
      }
      final bg = p['background'];
      if (bg is Map && bg['type'] == 'pdf' && bg['asset'] is String) {
        m[bg['asset'] as String] = 'pdf';
      }
      if (isCustomBackground(bg)) m[bg['asset'] as String] = '';
    }
    // Tip and texture images of the brushes (a missing one only changes the look).
    for (final h in brushReferencedAssets(_pages)) {
      m.putIfAbsent(h, () => 'png');
    }
    if (m.isNotEmpty) unawaited(_assetSync.ensure(m));
  }

  /// [이미지]: the gallery, then the insert (no camera).
  Future<void> _chooseImage() async {
    _commitText();
    final id = _page?['id'] as String?;
    if (id == null || !_canEditPage(id)) {
      _blocked();
      return;
    }
    await _insertImage(IntakeSource.gallery, id);
  }

  /// One image into the page the sheet was opened for, at the center of what
  /// is in view, selected. One `insertImage` = one undo step. The bytes are
  /// stored first: the element is never put in without them.
  Future<void> _insertImage(IntakeSource src, String pageId) async {
    final l10n = AppLocalizations.of(context);
    final r = await ref.read(imageIntakeProvider).pick(src);
    if (!mounted) return;
    final failure = r.failure;
    if (failure != null) {
      switch (failure) {
        case IntakeFailure.cancelled:
          break;
        case IntakeFailure.denied:
          await _permissionDialog();
        case IntakeFailure.tooLarge:
          _snack(l10n.imageTooLarge);
        case IntakeFailure.unsupported:
          _snack(l10n.imageUnsupported);
        case IntakeFailure.convertFailed:
          _snack(l10n.imageConvertFailed);
      }
      return;
    }
    final img = r.image!;
    final String hash;
    try {
      hash = await _assetStore.write(img.bytes, img.ext);
    } catch (_) {
      if (mounted) _snack(l10n.imageStoreFailed);
      return;
    }
    if (!mounted) return;
    _assetSync.markLocal(hash);
    final i = _pages.indexWhere((p) => p['id'] == pageId);
    if (i < 0 || !_canEditPage(pageId)) {
      _blocked();
      return;
    }
    final pw = (_pages[i]['width'] as num).toDouble();
    final ph = (_pages[i]['height'] as num).toDouble();
    final fit = imageInitialSize(img.pxWidth, img.pxHeight, pw, ph);
    final w = fit['width']!.toDouble(), h = fit['height']!.toDouble();
    // Centered on what is in view, kept on the page.
    final vp = _vp;
    final view = vp == null
        ? Offset(pw / 2, ph / 2)
        : vp.toPage(
                Offset(
                  _padding.left + (_size.width - _padding.horizontal) / 2,
                  _padding.top + (_size.height - _padding.vertical) / 2,
                ),
              ) -
              _geometry().rects[i].topLeft;
    final cx = view.dx.clamp(w / 2, math.max(w / 2, pw - w / 2));
    final cy = view.dy.clamp(h / 2, math.max(h / 2, ph - h / 2));
    final id = newId();
    final err = _history.doOp({
      'op': 'insertImage',
      'pageId': pageId,
      'asset': hash,
      'ext': img.ext,
      'pxWidth': img.pxWidth,
      'pxHeight': img.pxHeight,
      'x': cx - w / 2,
      'y': cy - h / 2,
      'width': w,
      'height': h,
      'layerId': ?_layerIdFor(pageId),
    }, _ctx(ids: [id]));
    if (err != null) {
      _snack(l10n.strokeNotAdded);
      return;
    }
    if (img.converted) _snack(l10n.imageConverted);
    _setTool(_Tool.lasso);
    _select(pageId, {id});
    _tick.value++;
    _commit();
  }

  Future<void> _permissionDialog() async {
    final l10n = AppLocalizations.of(context);
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.imagePermissionTitle),
        content: Text(l10n.imagePermissionReason),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.openSettings),
          ),
        ],
      ),
    );
    if (open == true) await ref.read(imageIntakeProvider).openSettings();
  }

  /// A [다시 시도] over each placeholder whose fetch failed.
  List<Widget> _retryButtons(AppLocalizations l10n) {
    final vp = _vp;
    if (vp == null) return const [];
    final rects = _geometry().rects;
    return [
      for (var i = 0; i < _pages.length; i++)
        if (isPdfBackground(_pages[i]['background']) &&
            _pdf.display(_pages[i])['state'] == 'failed')
          Positioned(
            left:
                vp.offset.dx +
                (rects[i].left + (_pages[i]['width'] as num) / 2) * vp.scale -
                56,
            top:
                vp.offset.dy +
                (rects[i].top + (_pages[i]['height'] as num) / 2) * vp.scale +
                20,
            width: 112,
            height: KkjTokens.spacingHitMinAndroid,
            child: TextButton(
              onPressed: () =>
                  _pdf.retry('${(_pages[i]['background'] as Map)['asset']}'),
              child: Text(l10n.imageRetry),
            ),
          ),
      for (var i = 0; i < _pages.length; i++)
        for (final e in _pages[i]['elements'] as List)
          if (drawableImage(e) &&
              _images.state('${(e as Map)['asset']}') == AssetState.failed)
            () {
              final m = e as Map<String, dynamic>;
              final c =
                  vp.offset +
                  (rects[i].topLeft +
                          Offset(
                            (m['x'] as num).toDouble() +
                                (m['width'] as num).toDouble() / 2,
                            (m['y'] as num).toDouble() +
                                (m['height'] as num).toDouble() / 2,
                          )) *
                      vp.scale;
              return Positioned(
                left: c.dx - 56,
                top: c.dy + 8,
                width: 112,
                height: KkjTokens.spacingHitMinAndroid,
                child: TextButton(
                  onPressed: () =>
                      _assetSync.retry('${m['asset']}', '${m['ext']}'),
                  child: Text(l10n.imageRetry),
                ),
              );
            }(),
    ];
  }

  // The laser overlay (spec/laser.md): never [_pointer], [_points] or an op.
  late final _laser = LaserTrail(this);

  // The tool to return to when the pen button toggles the eraser off.
  _Tool _beforeEraser = _Tool.pen;

  // Lenovo pen button (a key tap, never a hold): eraser <-> the tool before.
  void _penButtonToggle() {
    if (_readOnly || _isOff('eraser')) return;
    if (_tool == _Tool.eraser) return _setTool(_beforeEraser);
    _beforeEraser = _tool;
    _setTool(_Tool.eraser);
  }

  void _setTool(_Tool t) {
    if (t == _tool || _pointer != null) return;
    _commitText();
    _laser.clear();
    setState(() => _tool = t);
    _select(null, {});
  }

  // ---- text boxes (Story 4.9) -------------------------------------------

  // The text box being edited: nothing is stored until it is confirmed.
  _TextEdit? _te;
  // A text-tool press that becomes a new box when it ends as a tap.
  ({int pointer, String pageId, Offset page})? _textTap;
  // The press that may become the first tap of a double tap.
  int _tapPointer = -1;
  Offset _tapAt = Offset.zero;
  Duration _tapTime = Duration.zero;

  static const _tapSlop = 10.0;

  // Answer tapes that are open: screen state only (spec/pen-kinds.md), never
  // saved. The set is replaced, not edited, so the painter sees the change.
  Set<String> _openTapes = const {};
  // A press that began on a tape and may end as its toggle.
  ({int pointer, String id, Offset at, Duration t})? _tapeTap;

  // ---- links (spec/pdf.md "Following a link", spec/link.md) --------------

  // A press that began on a link and may end as following it.
  ({int pointer, _PageLink link, Offset at, Duration t})? _linkTap;

  /// The link a press at a screen point would follow: none when the tool, a
  /// sticky, tape or text box takes it. The lasso's handles only exist on an
  /// editable page, where the lasso follows no link.
  _PageLink? _linkUnder(Offset local) {
    if (_tool == _Tool.laser) return null;
    final doc = _vp!.toPage(local);
    final i = _pageAt(doc);
    if (i < 0) return null;
    final page = _pages[i], bg = page['background'];
    final pageId = page['id'] as String;
    if (_tool != _Tool.pen &&
        _tool != _Tool.shape &&
        !_readOnly &&
        !_receiving &&
        !_history.isLocked(pageId)) {
      return null;
    }
    final p = doc - _geometry().rects[i].topLeft;
    // A link of the note goes before a PDF's (spec/link.md).
    final own = linkHit(page, p);
    if (own != null) {
      final sticky = _stickyAt(doc), text = _textAtDoc(doc);
      final inLink =
          text == null || _stickyCovered(doc) || linkOf(text.$2)?.id == own.id;
      if ((sticky != null && sticky.part != StickyPart.body) ||
          _tapeUnder(local) != null ||
          !inLink) {
        return null;
      }
      return (
        pageId: pageId,
        page: null,
        toId: own.to['page'],
        uri: own.to['url'],
      );
    }
    if (!isPdfBackground(bg)) return null;
    final map = bg as Map;
    final read = _pdf.links(map);
    if (read == null) return null;
    final to = pdfLinkHit({
      'box': map['box'],
      'rotate': (map['rotate'] as num).toInt(),
      'userUnit': map['userUnit'],
      'pageCount': read.pageCount,
      'links': read.links,
      'point': [p.dx, p.dy],
    });
    if (to == null ||
        _stickyAt(doc) != null ||
        _stickyCovered(doc) ||
        _tapeUnder(local) != null ||
        _textAtDoc(doc) != null) {
      return null;
    }
    return (
      pageId: pageId,
      page: to['page'] as int?,
      toId: null,
      uri: to['uri'] as String?,
    );
  }

  void _followLink(_PageLink link) {
    final uri = link.uri;
    if (uri != null) {
      unawaited(_askLink(uri));
      return;
    }
    final l10n = AppLocalizations.of(context);
    final from = _pages.indexWhere((p) => p['id'] == link.pageId);
    final to = link.page == null
        ? _pages.indexWhere((p) => p['id'] == link.toId)
        : pdfLinkTarget(_pages, from, link.page!) ?? -1;
    if (to < 0) {
      _snack(l10n.linkNotInNote);
      return;
    }
    if (to == from) return;
    _goTo(_laidOut(_Fit.width, to), _Fit.width);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        appSnackBar(
          content: Text(l10n.linkMoved),
          action: SnackBarAction(
            label: l10n.linkBack,
            onPressed: () {
              if (!mounted) return;
              // By id: the page may have moved or gone since.
              final i = _pages.indexWhere((p) => p['id'] == link.pageId);
              if (i >= 0) _goTo(_laidOut(_Fit.width, i), _Fit.width);
            },
          ),
        ),
      );
  }

  /// A web address opens only after a yes that shows all of it.
  Future<void> _askLink(String address) async {
    final l10n = AppLocalizations.of(context);
    final open = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.linkConfirm),
        content: SingleChildScrollView(child: Text(address)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l10n.linkOpen),
          ),
        ],
      ),
    );
    if (open != true || !mounted) return;
    var ok = false;
    try {
      ok = await ref.read(urlOpenerProvider)(Uri.parse(address));
    } catch (_) {
      ok = false;
    }
    if (!ok) _snack(l10n.linkOpenFailed);
  }

  void _toggleTape(String id) => setState(
    () => _openTapes = _openTapes.contains(id)
        ? ({..._openTapes}..remove(id))
        : {..._openTapes, id},
  );

  // ---- sticky notes (spec/sticky.md) -------------------------------------

  _StickyDrag? _sd;

  /// The sticky the stroke or erase in progress is in, and the one a text
  /// tool press landed on; null: the page.
  String? _inSticky, _textTapSticky;

  /// The sticky part under a document point, with its page.
  ({int page, Map<String, dynamic> sticky, StickyPart part})? _stickyAt(
    Offset doc,
  ) {
    final slack = stickyHitPx / _vp!.scale;
    final rects = _geometry().rects;
    for (var i = 0; i < _pages.length; i++) {
      if (!rects[i].inflate(slack).contains(doc)) continue;
      final hit = stickyHit(
        _pages[i]['elements'] as List,
        doc - rects[i].topLeft,
        slack,
      );
      if (hit != null) return (page: i, sticky: hit.sticky, part: hit.part);
    }
    return null;
  }

  bool _stickyCovered(Offset doc) {
    final i = _pageAt(doc);
    return i >= 0 &&
        stickyCovers(
          _pages[i]['elements'] as List,
          doc - _geometry().rects[i].topLeft,
        );
  }

  /// Takes a press on a band, corner or ⋯: the tool does not get it.
  bool _beginSticky(PointerDownEvent e, Offset doc) {
    if (_tool == _Tool.laser || _tool == _Tool.lasso || _pointer != null) {
      return false;
    }
    final hit = _stickyAt(doc);
    if (hit == null || hit.part == StickyPart.body) return false;
    final pageId = _pages[hit.page]['id'] as String;
    if (!_canEditPage(pageId)) return false;
    _tapeTap = null;
    _linkTap = null;
    _pointer = e.pointer;
    _strokePageId = pageId;
    _sd = _StickyDrag(pageId, hit.sticky, hit.part, doc, e.localPosition);
    _tick.value++;
    return true;
  }

  void _moveSticky(Offset local) {
    final d = _sd!;
    // A tap with a little jitter changes nothing.
    d.moved = d.moved || (local - d.screen).distance > 4;
    final i = _pages.indexWhere((p) => p['id'] == d.pageId);
    if (!d.moved || i < 0) return;
    d.rect = stickyDrag(
      stickyRect(d.sticky),
      d.part,
      _vp!.toPage(local) - d.from,
      (_pages[i]['width'] as num).toDouble(),
      (_pages[i]['height'] as num).toDouble(),
    );
    _tick.value++;
  }

  void _finishSticky(Offset local) {
    _moveSticky(local);
    final d = _sd!;
    _discardStroke();
    if (_mode == _Mode.pen || _mode == _Mode.touchStroke) _mode = _Mode.none;
    final id = d.sticky['id'] as String;
    if (d.part == StickyPart.more) {
      if (!d.moved) unawaited(_stickyMenu(d.pageId, id));
    } else if (d.rect != stickyRect(d.sticky)) {
      _stickyOp({
        'op': 'editSticky',
        'pageId': d.pageId,
        'stickyId': id,
        'x': d.rect.left,
        'y': d.rect.top,
        'width': d.rect.width,
        'height': d.rect.height,
      });
    }
  }

  /// One undoable sticky operation; false when nothing was done.
  bool _stickyOp(Map<String, dynamic> op) {
    if (!mounted || _leaving || !_canEditPage(op['pageId'] as String)) {
      return false;
    }
    final err = _history.doOp(op, _ctx());
    if (err == 'pageReadOnly') {
      _blocked();
    } else if (err != null && err != 'stickyNotFound') {
      _snack(AppLocalizations.of(context).strokeNotAdded);
    }
    setState(() {});
    _tick.value++;
    if (err == null) _commit();
    return err == null;
  }

  void _createSticky(String pageId, Offset doc) {
    final i = _pages.indexWhere((p) => p['id'] == pageId);
    if (i < 0) return;
    final r = stickyCreateAt(
      doc - _geometry().rects[i].topLeft,
      (_pages[i]['width'] as num).toDouble(),
      (_pages[i]['height'] as num).toDouble(),
    );
    _stickyOp({
      'op': 'createSticky',
      'pageId': pageId,
      'sticky': {
        'id': newId(),
        'type': 'sticky',
        'x': r.left,
        'y': r.top,
        'width': r.width,
        'height': r.height,
        'color': stickyDefaultColor,
        'elements': <dynamic>[],
      },
    });
  }

  Map? _storedSticky(String pageId, String id) {
    for (final e in (_pageById(pageId)?['elements'] as List?) ?? const []) {
      if ((e as Map)['id'] == id && isValidSticky(e)) return e;
    }
    return null;
  }

  /// The ⋯ bubble: colors and delete.
  Future<void> _stickyMenu(String pageId, String id) async {
    final s = _storedSticky(pageId, id);
    if (s == null ||
        _leaving ||
        _tool == _Tool.laser ||
        _tool == _Tool.lasso ||
        !_canEditPage(pageId)) {
      return;
    }
    PenBubbleAnchor anchor() {
      final now = _storedSticky(pageId, id);
      final i = _pages.indexWhere((p) => p['id'] == pageId);
      final at = now == null || i < 0
          ? _size.center(Offset.zero)
          : _vp!.offset +
                (_geometry().rects[i].topLeft +
                        stickyMoreCenter(stickyRect(now))) *
                    _vp!.scale;
      final r = Rect.fromCircle(center: at, radius: stickyHitPx);
      return PenBubbleAnchor(r, r, vertical: false);
    }

    await showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (_) => StickyDialog(
        anchor: anchor,
        color: s['color'] as String,
        onColor: (c) => _stickyOp({
          'op': 'editSticky',
          'pageId': pageId,
          'stickyId': id,
          'color': c,
        }),
        onDelete: () =>
            _stickyOp({'op': 'removeStroke', 'pageId': pageId, 'strokeId': id}),
      ),
    );
  }

  /// The topmost tape under a screen point, or null.
  String? _tapeUnder(Offset local) {
    final doc = _vp!.toPage(local);
    final at = _pageAt(doc);
    if (at < 0 || _stickyCovered(doc)) return null;
    final o = _geometry().rects[at].topLeft;
    final p = doc - o;
    return tapeAt(_pages[at]['elements'] as List, (p.dx, p.dy));
  }

  static const _caretGap = 24.0;

  bool _canEditPage(String pageId) =>
      !_readOnly && !_receiving && !_history.isLocked(pageId);

  /// The element the edit shows now (stored fields, current text and runs).
  Map<String, dynamic> _teElement(_TextEdit te) => {
    ...te.base,
    'type': 'text',
    'x': te.x,
    'y': te.y,
    'width': te.width,
    'rotation': te.rotation,
    'text': te.ctl.text,
    'runs': te.ctl.runs,
  };

  /// Where the edit's coordinates start on its page; null: its sticky is gone.
  Offset? _teOrigin(String pageId, String? stickyId) {
    if (stickyId == null) return Offset.zero;
    final s = _storedSticky(pageId, stickyId);
    return s == null ? null : stickyRect(s).topLeft;
  }

  void _beginText(
    String pageId,
    Offset at, [
    Map<String, dynamic>? el,
    String? stickyId,
  ]) {
    _commitText();
    if (!_canEditPage(pageId) || !_pages.any((p) => p['id'] == pageId)) return;
    final page = _pages.firstWhere((p) => p['id'] == pageId);
    final base = <String, dynamic>{
      'size': el?['size'] is num
          ? (el!['size'] as num).toDouble().clamp(sizeMin, sizeMax)
          : ref.read(textSizeProvider),
      'color': el?['color'] is String ? el!['color'] : colorDefault,
      'bold': el?['bold'] == true,
      'italic': el?['italic'] == true,
    };
    final text = el?['text'] as String? ?? '';
    final ctl = StyledTextController(
      text: text,
      runs: el?['runs'] is List ? el!['runs'] as List : const [],
      base: base,
      scale: _vp?.scale ?? 1,
    )..hideGlyphs = true;
    ctl.selection = TextSelection.collapsed(offset: text.length);
    var x = at.dx, width = (page['width'] as num).toDouble() / 2;
    final sticky = stickyId == null ? null : _storedSticky(pageId, stickyId);
    if (sticky != null) {
      (x, width) = stickyTextBox(x, stickyRect(sticky).width, width);
    }
    final te = _TextEdit(
      pageId: pageId,
      stickyId: stickyId,
      element: el,
      base: base,
      x: el == null ? x : (el['x'] as num).toDouble(),
      y: el == null ? at.dy : (el['y'] as num).toDouble(),
      width: el == null ? width : (el['width'] as num).toDouble(),
      rotation: ((el?['rotation'] as num?) ?? 0).toDouble(),
      ctl: ctl,
    );
    ctl.addListener(_teChanged);
    _select(null, {});
    setState(() => _te = te);
    _tick.value++;
  }

  void _teChanged() {
    if (!mounted) return;
    setState(() {});
    _tick.value++;
  }

  /// Confirms the box being edited: one op, one undo step (none for an
  /// unchanged box or a blank new one).
  /// A new box takes the gesture-set default text size (Story 48.3): the box
  /// size is fixed by the op, so the size travels as run sizes.
  List _runsAtDefaultSize(List runs, int len) {
    final size = ref.read(textSizeProvider);
    if (size == sizeDefault || len == 0) return runs;
    final out = <Map<String, dynamic>>[];
    var at = 0;
    for (final r
        in runs.cast<Map>()
          ..sort((a, b) => (a['start'] as int) - (b['start'] as int))) {
      final a = r['start'] as int, b = r['end'] as int;
      if (a > at) out.add({'start': at, 'end': a, 'size': size});
      out.add({...r.cast<String, dynamic>(), 'size': r['size'] ?? size});
      at = b;
    }
    if (at < len) out.add({'start': at, 'end': len, 'size': size});
    return out;
  }

  void _commitText() {
    final te = _te;
    if (te == null) return;
    _te = null;
    te.ctl.removeListener(_teChanged);
    te.focus.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      te.ctl.dispose();
      te.focus.dispose();
    });
    final text = te.ctl.text, runs = te.ctl.runs, el = te.element;
    final ids = <String>[];
    Map<String, dynamic>? op;
    if (el == null) {
      ids.add(newId());
      op = {
        'op': 'createTextBox',
        'pageId': te.pageId,
        'x': te.x,
        'y': te.y,
        'width': te.width,
        'text': text,
        'runs': _runsAtDefaultSize(runs, cpLen(text)),
        if (te.stickyId == null) 'layerId': ?_layerIdFor(te.pageId),
      };
    } else if (text != el['text'] ||
        !jsonEqual(
          runs,
          normalizeRuns(el['runs'] as List? ?? const [], cpLen(text)),
        )) {
      op = {
        'op': 'editText',
        'pageId': te.pageId,
        'id': el['id'],
        'text': text,
        'runs': runs,
      };
    }
    // A new width on a stored box is its own op (and undo step).
    final widthOp = el != null && (te.width - (el['width'] as num)).abs() > 0.01
        ? {
            'op': 'setTextBoxWidth',
            'pageId': te.pageId,
            'id': el['id'],
            'width': te.width,
          }
        : null;
    // A sticky that went away takes the edit with it: nothing goes on the page.
    final gone = _teOrigin(te.pageId, te.stickyId) == null;
    final can = !gone && _canEditPage(te.pageId);
    String? err;
    if (op != null && can) {
      err = _history.doOp(
        _onTarget(te.pageId, te.stickyId, op),
        _ctx(ids: ids),
      );
    }
    if (err == null && widthOp != null && can) {
      err = _history.doOp(
        _onTarget(te.pageId, te.stickyId, widthOp),
        _ctx(ids: ids),
      );
      op ??= widthOp;
    }
    if (err == 'pageReadOnly') {
      _blocked();
    } else if (err != null) {
      _snack(AppLocalizations.of(context).strokeNotAdded);
    }
    // The keyboard is gone: the view may sit past the page end again.
    if (_vp != null && _fit == _Fit.free) _vp = _clamp(_vp!);
    setState(() {});
    _tick.value++;
    if (!gone && op != null && err == null) _commit();
  }

  /// [inner] as it applies to the page, or into the sticky [stickyId].
  Map<String, dynamic> _onTarget(
    String pageId,
    String? stickyId,
    Map<String, dynamic> inner,
  ) => stickyId == null
      ? inner
      : {
          'op': 'inSticky',
          'pageId': pageId,
          'stickyId': stickyId,
          'inner': inner,
        };

  /// The text box under [p] (document space), topmost, with its page.
  (String, Map<String, dynamic>)? _textAtDoc(Offset p) {
    final i = _pageAt(p);
    if (i < 0) return null;
    final page = _pages[i], o = p - _geometry().rects[i].topLeft;
    final hid = hiddenLayerIds(page);
    final texts = [
      for (final e in page['elements'] as List)
        if ((e as Map)['type'] == 'text' &&
            e['text'] is String &&
            !hid.contains(e['id']))
          e.cast<String, dynamic>(),
    ];
    final id = selectTap(texts, (o.dx, o.dy), 0);
    if (id == null) return null;
    return (page['id'] as String, texts.firstWhere((e) => e['id'] == id));
  }

  /// Scrolls so that the caret ends [_caretGap] above the keyboard.
  void _revealCaret(double keyboard) {
    final te = _te, vp = _vp;
    if (te == null || vp == null || keyboard <= 0) return;
    final i = _pages.indexWhere((p) => p['id'] == te.pageId);
    final from = _teOrigin(te.pageId, te.stickyId);
    if (i < 0 || from == null) return;
    final lay = layoutText(_teElement(te));
    final cp = te.ctl.caretCp;
    final line = lay.lines.firstWhere(
      (l) => cp < l.end,
      orElse: () => lay.lines.last,
    );
    final doc =
        _geometry().rects[i].topLeft +
        from +
        Offset(te.x, te.y + line.top + line.height);
    final y = vp.offset.dy + doc.dy * vp.scale;
    final over = y - (_size.height - keyboard - _caretGap);
    if (over > 0.5) {
      _fit = _Fit.free;
      setState(() => _vp = PageViewport(vp.scale, vp.offset - Offset(0, over)));
    }
  }

  /// A side handle of the box in edit: dragging it sets the width (the left
  /// one only narrows or widens, like the lasso's side handle).
  Widget _widthHandle(
    _TextEdit te,
    double s, {
    required bool right,
    required Object? pageWidth,
  }) {
    final a = te.rotation * math.pi / 180;
    return Positioned(
      top: 0,
      bottom: 0,
      left: right ? null : 0,
      right: right ? 0 : null,
      width: 22,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (d) {
          final along =
              (d.delta.dx * math.cos(a) + d.delta.dy * math.sin(a)) / s;
          final max = (pageWidth as num).toDouble();
          te.width = (te.width + (right ? along : -along)).clamp(widthMin, max);
          setState(() {});
          _tick.value++;
        },
        child: Align(
          alignment: right ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 6,
            height: 28,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: Kk.componentsSelectionOutline,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }

  /// Overlay widgets of the box being edited: the field and the format bar.
  List<Widget> _editOverlay(EdgeInsets pad, double keyboard) {
    final te = _te!, vp = _vp!;
    final i = _pages.indexWhere((p) => p['id'] == te.pageId);
    final from = _teOrigin(te.pageId, te.stickyId);
    if (i < 0 || from == null) {
      // The page or the sticky went away: the edit is gone with it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _te == te) {
          _te = null;
          te.ctl.removeListener(_teChanged);
          te.focus.unfocus();
          te.ctl.dispose();
          te.focus.dispose();
          setState(() {});
          _tick.value++;
        }
      });
      return const [];
    }
    final s = vp.scale;
    te.ctl.scale = s;
    final tl =
        vp.offset +
        (_geometry().rects[i].topLeft + from + Offset(te.x, te.y)) * s;
    final boxMax = te.stickyId == null
        ? _pages[i]['width']
        : _storedSticky(te.pageId, te.stickyId!)!['width'];
    final h = layoutText(_teElement(te)).height * s;
    final bar = textFormatBarSize;
    final minTop = _padding.top;
    final maxBottom = _size.height - math.max(keyboard, pad.bottom);
    final aboveRoom = tl.dy - 8 - bar.height >= minTop;
    final left = tl.dx
        .clamp(
          pad.left,
          math.max(pad.left, _size.width - pad.right - bar.width),
        )
        .toDouble();
    final base = te.base;
    final color = parseColor(base['color']);
    return [
      Positioned(
        left: tl.dx,
        top: tl.dy,
        width: te.width * s,
        child: Transform.rotate(
          angle: te.rotation * math.pi / 180,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: Border.all(color: Kk.componentsSelectionOutline),
            ),
            child: Stack(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: h),
                  child: TextField(
                    controller: te.ctl,
                    focusNode: te.focus,
                    autofocus: true,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    decoration: const InputDecoration.collapsed(hintText: null),
                    scrollPadding: EdgeInsets.zero,
                    cursorColor: color,
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontSize: (base['size'] as double) * s,
                      height: lineHeight,
                      color: color,
                    ),
                  ),
                ),
                _widthHandle(te, s, right: false, pageWidth: boxMax),
                _widthHandle(te, s, right: true, pageWidth: boxMax),
              ],
            ),
          ),
        ),
      ),
      if (aboveRoom)
        Positioned(
          left: left,
          bottom: _size.height - tl.dy + 8,
          child: TextFormatBar(controller: te.ctl, panelFirst: true),
        )
      else
        Positioned(
          left: left,
          top: math.min(
            tl.dy + h + 8,
            math.max(minTop, maxBottom - bar.height),
          ),
          child: TextFormatBar(controller: te.ctl),
        ),
    ];
  }

  // Where a blank lasso tap landed (page id, document point): the small
  // paste / select-all menu hangs there until anything else happens.
  (String, Offset)? _blank;

  void _select(String? pageId, Set<String> ids) {
    _blank = null;
    final same = ids.length == _selected.length && _selected.containsAll(ids);
    if (!same) _selTurn = 0;
    setState(() {
      _selPage = ids.isEmpty ? null : pageId;
      _selected = ids;
    });
    if (!same && ids.isNotEmpty && mounted) {
      final l10n = AppLocalizations.of(context);
      Map? one;
      if (ids.length == 1 && pageId != null) {
        for (final p in _pages) {
          if (p['id'] != pageId) continue;
          for (final e in p['elements'] as List) {
            if ((e as Map)['id'] == ids.first) one = e;
          }
        }
      }
      final stroke = one != null && one['type'] == 'stroke';
      _announce(
        stroke && isKnownShape(one['shape'])
            ? l10n.shapeSelected
            : stroke &&
                  one['shape'] == null &&
                  (one['points'] as List).length == 2
            ? l10n.lineSelected
            : l10n.selectedCount(ids.length),
      );
    }
  }

  /// Document-space box of the selection. Ids that are gone (undo, a merge,
  /// a removed page) are pruned here; an empty selection is cleared.
  Rect? _selectionBox() {
    if (_selected.isEmpty) return null;
    final i = _pages.indexWhere((p) => p['id'] == _selPage);
    final els = i < 0
        ? <Map<String, dynamic>>[]
        : [
            for (final e in _pages[i]['elements'] as List)
              if (_selected.contains((e as Map)['id']))
                e.cast<String, dynamic>(),
          ];
    if (els.length != _selected.length) {
      _selected = {for (final e in els) e['id'] as String};
      if (_selected.isEmpty) _selPage = null;
    }
    return selectionBounds(els)?.shift(_geometry().rects[i].topLeft);
  }

  // How far the selection was turned since it was picked (radians): the angle
  // of the frame of strokes and groups. A single box element uses its own.
  double _selTurn = 0;

  Offset _rot(Offset v, double a) => Offset(
    v.dx * math.cos(a) - v.dy * math.sin(a),
    v.dx * math.sin(a) + v.dy * math.cos(a),
  );

  /// A lone sticky is never resized or turned: no handles, move only.
  bool _loneSticky() =>
      _selected.length == 1 && _selEls().firstOrNull?['type'] == 'sticky';

  double _selAngle() {
    if (_loneSticky()) return 0;
    final els = _selEls();
    final sh = els.length == 1 ? els.first['shape'] : null;
    if (isKnownShape(sh) && (sh as Map)['kind'] != 'triangle') {
      return (sh['rotation'] as num).toDouble() * math.pi / 180;
    }
    if (els.length == 1 &&
        els.first['type'] != 'stroke' &&
        els.first['rotation'] is num) {
      return (els.first['rotation'] as num).toDouble() * math.pi / 180;
    }
    return _selTurn;
  }

  /// The selection box turned with the selection: a rect centered where the
  /// selection is (document coordinates) and the angle it is turned by.
  ({Rect rect, double angle})? _selFrame() {
    if (_selectionBox() == null) return null; // also prunes the selection
    final i = _pages.indexWhere((p) => p['id'] == _selPage);
    final a = _selAngle();
    final f = selectionFrame(_selEls(), a);
    if (f == null || i < 0) return null;
    final c = f.center + _geometry().rects[i].topLeft;
    return (
      rect: Rect.fromCenter(
        center: c,
        width: f.size.width,
        height: f.size.height,
      ),
      angle: a,
    );
  }

  void _clearSelection() {
    if (_selected.isNotEmpty) {
      _select(null, {});
    } else if (_blank != null) {
      setState(() => _blank = null);
    }
  }

  List<Map<String, dynamic>> _selEls() => [
    for (final e
        in (_pages.firstWhere(
              (p) => p['id'] == _selPage,
              orElse: () => {'elements': []},
            )['elements']
            as List))
      if (_selected.contains((e as Map)['id'])) e.cast<String, dynamic>(),
  ];

  void _copy() => ref.read(elementClipboardProvider.notifier).set(_selEls());

  void _cut() {
    if (!_canEditSel) return;
    _copy();
    _delete();
  }

  void _delete() {
    final page = _selPage;
    if (page == null) return;
    _doSel({'op': 'delete', 'ids': _selected.toList()}, page);
    _clearSelection();
  }

  Future<void> _pickColor() async {
    final page = _selPage, ids = _selected.toList();
    final c = await pickStrokeColor(context);
    if (c != null && page != null && mounted) {
      _doSel({'op': 'setStrokeColor', 'ids': ids, 'color': c}, page);
    }
  }

  Future<void> _editLink() async {
    final page = _selPage, ids = _selected.toList();
    final r = await showDialog<LinkChoice>(
      context: context,
      builder: (_) => LinkDialog(
        link: _selLink(),
        pages: _isCanvas ? const [] : _pages,
        current: _pages.indexWhere((p) => p['id'] == page),
        pdf: _pdf,
      ),
    );
    if (r != null && page != null && mounted) {
      _doSel({'op': 'setLink', 'ids': ids, 'link': r.to}, page, ids: [newId()]);
    }
  }

  /// Where the (first) link of the selection goes.
  LinkTo? _selLink() =>
      _selEls().map((e) => linkOf(e)?.to).nonNulls.firstOrNull;

  Future<void> _pickWidth() async {
    final page = _selPage, ids = _selected.toList();
    final first = _selEls().where((e) => e['type'] == 'stroke').firstOrNull;
    final w = await pickStrokeWidth(
      context,
      ((first?['width'] as num?) ?? 2).toDouble(),
    );
    if (w != null && page != null && mounted) {
      _doSel({'op': 'setStrokeWidth', 'ids': ids, 'width': w}, page);
    }
  }

  bool get _canPasteBlank {
    final b = _blank;
    return b != null &&
        !_readOnly &&
        !_receiving &&
        !_history.isLocked(b.$1) &&
        ref.read(elementClipboardProvider).isNotEmpty;
  }

  /// The blank-tap spot, or null (and cleared) when a merge removed its page.
  (String, Offset)? _liveBlank() {
    final b = _blank;
    if (b != null && !_pages.any((p) => p['id'] == b.$1)) _blank = null;
    return _blank;
  }

  void _pasteBlank() {
    final b = _liveBlank(), clip = ref.read(elementClipboardProvider);
    if (b == null || !_canPasteBlank) return;
    final at = b.$2 - _pageOrigin(b.$1);
    final all = [for (var i = 0; i < pasteIdCount(clip); i++) newId()];
    final ids = all.sublist(0, clip.length);
    final err = _history.doOp({
      'op': 'paste',
      'pageId': b.$1,
      'layerId': ?_layerIdFor(b.$1),
      'elements': clip,
      'target': {
        'pageId': b.$1,
        'center': [at.dx, at.dy],
      },
    }, _ctx(ids: all));
    if (err != null) {
      _snack(AppLocalizations.of(context).strokeNotAdded);
      return;
    }
    _select(b.$1, ids.toSet());
    _tick.value++;
    _commit();
  }

  void _selectAllBlank() {
    final b = _liveBlank();
    if (b == null) return;
    final els = _pages.firstWhere((p) => p['id'] == b.$1)['elements'] as List;
    _select(b.$1, {
      for (final e in els)
        if ((e as Map)['type'] != 'sticky' || isValidSticky(e))
          e['id'] as String,
    });
  }

  // The aspect lock of the selection menu: UI state only, kept when the
  // selection goes away.
  bool _ratioLock = true;
  // The drag of the selection in progress (move, scale or rotate).
  _Xf? _xf;

  bool get _canEditSel =>
      _selPage != null &&
      !_readOnly &&
      !_receiving &&
      !_history.isLocked(_selPage);

  Offset _pageOrigin(String? pageId) =>
      _geometry().rects[_pages.indexWhere((p) => p['id'] == pageId)].topLeft;

  /// Starts a move, scale or rotate when [e] lands on the selection box or a
  /// handle. Screen-space hits: handles are 48 dp wide, the box itself moves.
  bool _beginXform(PointerDownEvent e) {
    if (_tool != _Tool.lasso || _pointer != null || !_canEditSel) return false;
    final fr = _selFrame(), vp = _vp;
    if (fr == null || vp == null) return false;
    final r = Rect.fromCenter(
      center: vp.offset + fr.rect.center * vp.scale,
      width: fr.rect.width * vp.scale,
      height: fr.rect.height * vp.scale,
    );
    const reach = KkjTokens.spacingHitMinAndroid / 2;
    final at = e.localPosition;
    // The tests of the corners, the rotate handle and the inside are made in
    // the frame of the selection, so a turned box is hit where it is drawn.
    final atL = _rot(at - r.center, -fr.angle) + r.center;
    final corners = [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft];
    final corner = corners.indexWhere((c) => (atL - c).distance <= reach);
    final inside = r.inflate(reach / 2).contains(atL); // flat strokes too
    // A box smaller than the handles moves first; handles only outside it.
    final small = r.width < reach * 2 || r.height < reach * 2;
    // The side handles of a single text box change its width.
    final ts = _textSel();
    // A corner at least as near as a side handle wins (short boxes).
    final nearCorner = corners.map((c) => (atL - c).distance).reduce(math.min);
    final dl = ts == null
        ? double.infinity
        : (at - (vp.offset + ts.l * vp.scale)).distance;
    final dr = ts == null
        ? double.infinity
        : (at - (vp.offset + ts.r * vp.scale)).distance;
    final wk = math.min(dl, dr) > reach || math.min(dl, dr) >= nearCorner
        ? -1
        : (dl <= dr ? 0 : 1);
    var xc = corner;
    _XKind kind;
    if (_loneSticky()) {
      if (!inside) return false;
      kind = _XKind.move;
    } else if (wk >= 0) {
      kind = _XKind.width;
      xc = wk;
    } else if ((atL - Offset(r.center.dx, r.top - selectionRotateGap))
            .distance <=
        reach) {
      kind = _XKind.rotate;
    } else if (corner >= 0 && !(small && inside)) {
      kind = _XKind.scale;
    } else if (inside) {
      kind = _XKind.move;
    } else {
      return false;
    }
    // A single line or shape: its own handles (spec/shape.md, Editing).
    final rs = _reshapeEl();
    if (rs != null) {
      if (_isVertexShape(rs)) {
        final d = [
          for (final v in _vertexDoc(rs))
            (vp.offset + v * vp.scale - at).distance,
        ];
        final best = d.reduce(math.min);
        if (best <= reach) {
          kind = _XKind.reshape;
          xc = d.indexOf(best);
        } else if (kind == _XKind.scale || kind == _XKind.rotate) {
          if (!inside) return false;
          kind = _XKind.move;
        }
      } else if (kind == _XKind.scale || kind == _XKind.rotate) {
        xc = kind == _XKind.rotate ? 4 : xc;
        kind = _XKind.reshape;
      }
    }
    _pointer = e.pointer;
    _strokePageId = _selPage;
    _origin = _pageOrigin(_selPage);
    _xf = _Xf(kind, xc, fr.rect, vp.toPage(at), at, fr.angle);
    _tick.value++;
    return true;
  }

  /// The one selected stroke that is a 2-point line or a known shape: its
  /// handles reshape it (`reshapeStroke`).
  Map<String, dynamic>? _reshapeEl() {
    if (_tool != _Tool.lasso || _selected.length != 1 || !_canEditSel) {
      return null;
    }
    final el = _selEls().firstOrNull;
    if (el == null || el['type'] != 'stroke') return null;
    if (isKnownShape(el['shape'])) return el;
    final p = el['points'];
    return el['shape'] == null && p is List && p.length == 2 ? el : null;
  }

  /// Lines and triangles have vertex handles; rect and circle a frame.
  bool _isVertexShape(Map el) {
    final s = el['shape'];
    return s == null || (s as Map)['kind'] == 'triangle';
  }

  /// The vertex handles of [el] in document coordinates, from [op] when a
  /// reshape drag is under way.
  List<Offset> _vertexDoc(Map el, [Map? op]) {
    final o = _pageOrigin(_selPage);
    final s = (op ?? el)['shape'];
    final List v = s is Map
        ? s['vertices'] as List
        : (op ?? el)['points'] as List;
    return [
      for (final p in v)
        o + Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
    ];
  }

  /// A single selected text box that can be edited: the element and the
  /// points of its two side handles (document coordinates).
  ({Map<String, dynamic> el, Offset l, Offset r, double angle})? _textSel() {
    if (_tool != _Tool.lasso || _selected.length != 1 || !_canEditSel) {
      return null;
    }
    final el = _selEls().firstOrNull;
    if (el == null || el['type'] != 'text' || el['text'] is! String) {
      return null;
    }
    final w = math.max(widthMin, (el['width'] as num).toDouble());
    final c =
        _pageOrigin(_selPage) +
        Offset(
          (el['x'] as num).toDouble() + w / 2,
          (el['y'] as num).toDouble() + layoutText(el).height / 2,
        );
    final a = ((el['rotation'] as num?) ?? 0).toDouble() * math.pi / 180;
    final u = Offset(math.cos(a), math.sin(a)) * (w / 2);
    return (el: el, l: c - u, r: c + u, angle: a);
  }

  /// What the drag to [local] would do: the op, and the box it would leave
  /// (document coordinates, turned by `angle` radians). Null when it changes
  /// nothing.
  ({Map<String, dynamic> op, Rect box, double angle})? _xfResult(
    _Xf x,
    Offset local,
  ) {
    final p = _vp!.toPage(local), b = x.box, ang = x.angle;
    switch (x.kind) {
      case _XKind.move:
        final d = p - x.down;
        if (d.distance * _vp!.scale < 1) return null;
        return (
          op: {'op': 'move', 'dx': d.dx, 'dy': d.dy},
          box: b.shift(d),
          angle: ang,
        );
      case _XKind.scale:
        if (ang != 0) return _turnedScale(x, p);
        final cs = [b.topLeft, b.topRight, b.bottomRight, b.bottomLeft];
        final c = cs[x.corner], anchor = cs[(x.corner + 2) % 4];
        final v0 = c - anchor;
        final v = p - x.down + v0; // dragged corner, from the anchor
        var sx = 1.0, sy = 1.0;
        if (_ratioLock) {
          final l2 = v0.dx * v0.dx + v0.dy * v0.dy;
          if (l2 > 0) sx = sy = (v.dx * v0.dx + v.dy * v0.dy) / l2;
        } else {
          if (v0.dx != 0) sx = v.dx / v0.dx;
          if (v0.dy != 0) sy = v.dy / v0.dy;
        }
        sx = math.max(sx, _minScale);
        sy = math.max(sy, _minScale);
        if (sx == 1 && sy == 1) return null;
        Offset m(Offset q) =>
            anchor + Offset((q.dx - anchor.dx) * sx, (q.dy - anchor.dy) * sy);
        final a = anchor - _origin;
        return (
          op: {
            'op': 'scale',
            'sx': sx,
            'sy': sy,
            'anchor': [a.dx, a.dy],
          },
          box: Rect.fromPoints(m(b.topLeft), m(b.bottomRight)),
          angle: 0.0,
        );
      case _XKind.width:
        final t = _textSel();
        if (t == null) return null;
        final w = math.max(widthMin, (t.el['width'] as num).toDouble());
        final d = p - x.down;
        final along = d.dx * math.cos(t.angle) + d.dy * math.sin(t.angle);
        final nw = math.max(widthMin, w + (x.corner == 1 ? along : -along));
        if ((nw - w).abs() < 0.01) return null;
        final o = _pageOrigin(_selPage);
        return (
          op: {'op': 'setTextBoxWidth', 'id': t.el['id'], 'width': nw},
          box: Rect.fromLTWH(
            o.dx + (t.el['x'] as num).toDouble(),
            o.dy + (t.el['y'] as num).toDouble(),
            nw,
            layoutText({...t.el, 'width': nw}).height,
          ),
          angle: t.angle,
        );
      case _XKind.reshape:
        return _reshapeResult(x, p - _origin);
      case _XKind.rotate:
        final o = b.center;
        var a =
            math.atan2(p.dy - o.dy, p.dx - o.dx) -
            math.atan2(x.down.dy - o.dy, x.down.dx - o.dx);
        a = math.atan2(math.sin(a), math.cos(a)); // into (-pi, pi]
        // Near a multiple of 45 degrees (turned since the pick) it snaps there.
        const step = math.pi / 4, near = 4 * math.pi / 180;
        final total = ang + a, snapped = (total / step).roundToDouble() * step;
        if ((total - snapped).abs() <= near) a = snapped - ang;
        final deg = a * 180 / math.pi;
        if (deg.abs() < 0.01) return null;
        // The op turns the elements about the center of their plain bounds.
        final pivot = _selectionBox()?.center ?? o;
        return (
          op: {'op': 'rotate', 'angle': deg},
          box: Rect.fromCenter(
            center: pivot + _rot(o - pivot, a),
            width: b.width,
            height: b.height,
          ),
          angle: ang + a,
        );
    }
  }

  /// A handle drag of a line or shape to [to] (page coordinates): the
  /// `reshapeStroke` op and the box it leaves. Null when nothing changes.
  ({Map<String, dynamic> op, Rect box, double angle})? _reshapeResult(
    _Xf x,
    Offset to,
  ) {
    final el = _reshapeEl();
    if (el == null) return null;
    final t = [to.dx, to.dy];
    final sh = el['shape'];
    Map<String, dynamic>? ns;
    List<List<num>> pts;
    if (sh is Map) {
      if (x.corner == 4) {
        ns = {...sh.cast<String, dynamic>(), 'rotation': shapeRotate(sh, t)};
      } else {
        const names = ['nw', 'ne', 'se', 'sw'];
        ns = shapeResize(
          sh,
          sh['kind'] == 'triangle' ? 'v${x.corner}' : names[x.corner],
          t,
          _ratioLock,
        );
      }
      final np = ns == null ? null : shapeCorners(ns);
      if (np == null) return null;
      pts = np;
    } else {
      final old = (el['points'] as List).cast<List>();
      final (nx, ny) = lineSnapEnd(old[1 - x.corner].cast<num>(), t);
      pts = [
        for (var i = 0; i < 2; i++)
          i == x.corner
              ? <num>[round2(nx), round2(ny), ...old[i].skip(2).cast<num>()]
              : old[i].cast<num>().toList(),
      ];
    }
    if (jsonEqual(pts, el['points']) && jsonEqual(ns, el['shape'])) {
      return null;
    }
    final op = <String, dynamic>{
      'op': 'reshapeStroke',
      'id': el['id'],
      if (ns != null) 'shape': ns,
      'points': pts,
    };
    final o = _origin;
    if (ns != null && ns['kind'] != 'triangle') {
      return (
        op: op,
        box: Rect.fromLTWH(
          o.dx + (ns['x'] as num),
          o.dy + (ns['y'] as num),
          (ns['width'] as num).toDouble(),
          (ns['height'] as num).toDouble(),
        ),
        angle: (ns['rotation'] as num).toDouble() * math.pi / 180,
      );
    }
    var b = Rect.fromLTWH(pts[0][0].toDouble(), pts[0][1].toDouble(), 0, 0);
    for (final p in pts) {
      b = b.expandToInclude(
        Rect.fromLTWH(p[0].toDouble(), p[1].toDouble(), 0, 0),
      );
    }
    return (op: op, box: b.shift(o), angle: 0.0);
  }

  /// A corner drag on a turned selection: the box keeps its shape (the op
  /// scales both axes alike), the opposite corner stays.
  ({Map<String, dynamic> op, Rect box, double angle})? _turnedScale(
    _Xf x,
    Offset p,
  ) {
    final b = x.box, a = x.angle, cen = b.center;
    Offset toL(Offset q) => _rot(q - cen, -a) + cen;
    final cs = [b.topLeft, b.topRight, b.bottomRight, b.bottomLeft];
    final c = cs[x.corner], anchorL = cs[(x.corner + 2) % 4];
    final v0 = c - anchorL;
    final v = toL(p) - toL(x.down) + v0;
    final l2 = v0.dx * v0.dx + v0.dy * v0.dy;
    if (l2 == 0) return null;
    final sc = math.max(_minScale, (v.dx * v0.dx + v.dy * v0.dy) / l2);
    if ((sc - 1).abs() < 0.001) return null;
    final anchor = _rot(anchorL - cen, a) + cen;
    final ao = anchor - _origin;
    return (
      op: {
        'op': 'scale',
        'sx': sc,
        'sy': sc,
        'anchor': [ao.dx, ao.dy],
      },
      box: Rect.fromCenter(
        center: anchor + (cen - anchor) * sc,
        width: b.width * sc,
        height: b.height * sc,
      ),
      angle: a,
    );
  }

  /// Ends the drag: one op, one undo step; nothing for a zero change.
  void _finishXform(Offset local) {
    final x = _xf, pageId = _selPage;
    final r = x == null ? null : _xfResult(x, local);
    final ids = _selected.toList();
    _xf = null;
    _pointer = null;
    if (_mode == _Mode.pen || _mode == _Mode.ignored) _mode = _Mode.none;
    if (r != null && pageId != null) {
      if (r.op['op'] == 'rotate') {
        _selTurn += (r.op['angle'] as num).toDouble() * math.pi / 180;
      }
      _doSel({...r.op, 'ids': ids}, pageId);
    }
    setState(() {});
    _tick.value++;
    _strokeEnded(pageId);
  }

  /// Applies a selection op to [pageId] and saves it.
  void _doSel(
    Map<String, dynamic> op,
    String pageId, {
    List<String> ids = const [],
  }) {
    if (!_canEditSel) return;
    final err = _history.doOp({...op, 'pageId': pageId}, _ctx(ids: ids));
    if (err == 'pageReadOnly') {
      _blocked();
    } else if (err == 'elementNotFound') {
      _clearSelection(); // a merge took the element away
    } else if (err != null) {
      _snack(AppLocalizations.of(context).strokeNotAdded);
    }
    setState(() {});
    _tick.value++;
    if (err == null) _commit();
  }

  /// A menu step about the selection center: scale by [f], or rotate 90.
  void _step(_XKind kind, [double f = 1]) {
    final b = _selectionBox(), page = _selPage;
    if (b == null || page == null || _xf != null || _pointer != null) return;
    final o = b.center - _pageOrigin(page);
    if (kind == _XKind.rotate) _selTurn += math.pi / 2;
    _doSel({
      'ids': _selected.toList(),
      ...kind == _XKind.rotate
          ? {'op': 'rotate', 'angle': 90}
          : {
              'op': 'scale',
              'sx': f,
              'sy': f,
              'anchor': [o.dx, o.dy],
            },
    }, page);
  }

  /// Top-left of the floating menu: above the box (below when there is no
  /// room), clamped into the screen.
  Offset _menuAt(Rect box, EdgeInsets pad, Size size) {
    final vp = _vp!;
    final r = Rect.fromPoints(
      vp.offset + box.topLeft * vp.scale,
      vp.offset + box.bottomRight * vp.scale,
    );
    const m = selectionHandleRadius + 8;
    final min = _padding.top;
    final max = math.max(min, _size.height - pad.bottom - size.height);
    final above = r.top - selectionRotateGap - m - size.height;
    final below = r.bottom + m;
    final top =
        selectionMenuPrefersAbove(leftHanded: ref.read(leftHandedProvider))
        ? (above >= min ? above : below)
        : (below <= max ? below : above);
    final left = ((r.center.dx - size.width / 2).clamp(
      pad.left,
      math.max(pad.left, _size.width - pad.right - size.width),
    )).toDouble();
    return Offset(left, top.clamp(min, max).toDouble());
  }

  final _puckKey = GlobalKey<DrawingPuckState>();

  /// The drawing puck, in place of the toolbar (Stories 38.2,
  /// 38.4): its radial menu runs the same actions as the toolbar buttons.
  Widget _puck(Size win, {required bool canEdit}) {
    final l10n = AppLocalizations.of(context);
    ref.watch(penSlotsProvider);
    ref.watch(selectedPenSlotProvider);
    ref.watch(splitPensProvider);
    final pen = _pen;
    final shape = ref.watch(shapePenProvider);
    final (tool, color, size) = switch (_tool) {
      _Tool.pen => (pen.tool, pen.color, pen.width),
      _Tool.shape => ('shape', shape.color, shape.width),
      _Tool.eraser => ('eraser', pen.color, ref.watch(eraserWidthProvider)),
      _Tool.text => ('text', pen.color, ref.watch(textSizeProvider)),
      _Tool.fill => ('fill', ref.watch(fillColorProvider), null),
      _Tool.lasso => ('lasso', pen.color, null),
      _Tool.pick => ('pick', pen.color, null),
      // Not reachable with the puck: it has no laser or sticky item.
      _Tool.laser || _Tool.sticky => ('lasso', pen.color, null),
    };
    final opacity = _tool == _Tool.pen
        ? brushResolve(pen.tool, pen.brush).opacity
        : 1.0;
    final name = puckToolName(l10n, tool);
    final sizeText = size == null ? null : puckSizeText(size);
    // A received brush keeps its own icon here too.
    final own = slotBrush(
      ref.watch(libraryRecordsProvider).value ?? const [],
      pen,
    )?.icon;
    PuckItem item(
      String id,
      String label,
      PuckKind kind,
      Widget Function(Color) glyph, {
      bool on = true,
      bool current = false,
    }) => PuckItem(
      id: id,
      name: label,
      kind: kind,
      icon: glyph,
      enabled: on,
      current: current,
    );
    Widget Function(Color) tinted(IconData i) =>
        (c) => Icon(i, size: 24, color: c);
    const imm = PuckKind.immediate;
    final items = [
      item(
        'brush',
        l10n.puckItemBrush,
        imm,
        (c) => puckGlyph(
          _tool == _Tool.pen || _isOff('pen') ? pen.tool : 'pen',
          c,
          _tool == _Tool.pen ? own : null,
        ),
        current: _tool == _Tool.pen,
      ),
      item(
        'eraser',
        l10n.eraserTool,
        imm,
        (c) => puckGlyph('eraser', c),
        current: _tool == _Tool.eraser,
      ),
      item(
        'fill',
        l10n.fillTool,
        imm,
        (c) => puckGlyph('fill', c),
        current: _tool == _Tool.fill,
      ),
      item(
        'eyedropper',
        l10n.eyedropperTool,
        imm,
        (c) => puckGlyph('pick', c),
        current: _tool == _Tool.pick,
      ),
      item(
        'shape',
        l10n.shapeTool,
        PuckKind.open,
        (c) => puckGlyph('shape', c),
        current: _tool == _Tool.shape,
      ),
      item(
        'lasso',
        l10n.lassoTool,
        imm,
        (c) => puckGlyph('lasso', c),
        current: _tool == _Tool.lasso,
      ),
      item('color', l10n.puckItemColor, PuckKind.open, tinted(Icons.palette)),
      item(
        'size',
        l10n.puckItemSize,
        PuckKind.value,
        tinted(Icons.format_size),
        on: _gvTarget('brushSize') != null,
      ),
      item(
        'opacity',
        l10n.puckItemOpacity,
        PuckKind.value,
        tinted(Icons.opacity),
        on: _gvTarget('opacity') != null,
      ),
      item(
        'undo',
        l10n.undo,
        imm,
        tinted(Icons.undo),
        on: canEdit && _history.undoDepth > 0,
      ),
      item(
        'redo',
        l10n.redo,
        imm,
        tinted(Icons.redo),
        on: canEdit && _history.redoDepth > 0,
      ),
    ];
    return DrawingPuck(
      key: _puckKey,
      viewport: win,
      icon: (ink) => puckGlyph(tool, ink, _tool == _Tool.pen ? own : null),
      color: parseColor(color),
      opacity: opacity,
      sizeText: sizeText,
      label: sizeText == null
          ? l10n.puckLabelBare(name)
          : l10n.puckLabel(name, sizeText, (opacity * 100).round()),
      items: [
        for (final i in items)
          if (!_isOff(i.id == 'eyedropper' ? 'pick' : i.id)) i,
      ],
      busy: () => _pointer != null,
      onApply: _puckApply,
      rangeOf: (id) {
        // Size as is, opacity in percent (spec puck.value).
        if (id == 'opacity') {
          final g = _gvTarget('opacity')!;
          return (start: g.start * 100, lo: 0, hi: 100, step: 1);
        }
        final g = _gvTarget('brushSize')!;
        return (start: g.start, lo: g.lo, hi: g.hi, step: g.step);
      },
      onValue: (id, v) {
        if (id == 'opacity') {
          _gvApply('opacity', math.max(5, v) / 100);
        } else {
          _gvApply(_gvTarget('brushSize')!.kind, v);
        }
        setState(() {});
      },
      valueText: (id, v) =>
          id == 'opacity' ? '${math.max(5, v).round()}%' : puckSizeText(v),
    );
  }

  /// A puck menu item released or tapped (spec/toolbar-draw.md "Items").
  void _puckApply(String id) {
    switch (id) {
      case 'brush':
        _slotTap(_penIndex);
      case 'eraser':
        _setTool(_Tool.eraser);
      case 'fill':
        _setTool(_Tool.fill);
      case 'eyedropper':
        _pickBtnTap();
      case 'shape':
        unawaited(_shapeTap(open: true));
      case 'lasso':
        _setTool(_Tool.lasso);
      case 'color':
        if (_tool == _Tool.fill) {
          unawaited(_fillBtnTap());
        } else if (_tool == _Tool.shape) {
          unawaited(_shapeTap());
        } else if (_isSplit) {
          unawaited(_pickPenColor());
        } else {
          unawaited(_editPen(_penIndex));
        }
      case 'undo':
        _undo();
      case 'redo':
        _redo();
    }
  }

  /// The puck's [color] on a split pen: its pen popover has no colors.
  Future<void> _pickPenColor() async {
    if (_leaving || _pointer != null || _mode != _Mode.none) return;
    final hex = await showPenColorPicker(context, _pen.color);
    if (hex == null || !mounted) return;
    _setPenColor(hex);
    ref.read(recentPenColorsProvider.notifier).useColor(hex);
  }

  /// The one-line pen hint beside the toolbar: below a top bar, above a bottom
  /// bar, beside a side bar. Never takes a touch.
  Widget _penHint(Rect bar, Size win, EdgeInsets pad) {
    const gap = KkjTokens.spacing2;
    final dock = ref.read(toolbarPosProvider).dock;
    final side = dock == ToolbarDock.left || dock == ToolbarDock.right;
    final maxW = side
        ? 160.0
        : math.min(360.0, win.width - 2 * gap - pad.horizontal);
    final text = IgnorePointer(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: math.max(0, maxW)),
        child: Text(
          _isSplit
              ? AppLocalizations.of(context).hintSplitPenEdit
              : AppLocalizations.of(context).hintPenEdit,
          textAlign: side ? TextAlign.start : TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Kk.colorInkSecondary),
        ),
      ),
    );
    return switch (dock) {
      ToolbarDock.left => Positioned(
        left: bar.right + gap,
        top: bar.top,
        child: text,
      ),
      ToolbarDock.right => Positioned(
        right: win.width - bar.left + gap,
        top: bar.top,
        child: text,
      ),
      ToolbarDock.bottom => Positioned(
        left: bar.center.dx - maxW / 2,
        bottom: win.height - bar.top + gap,
        child: text,
      ),
      _ => Positioned(
        left: bar.center.dx - maxW / 2,
        top: bar.bottom + gap,
        child: text,
      ),
    };
  }

  // The split toolbar (spec/toolbar-split.md) keeps its own pens: everything
  // that reads or writes "the current pen" goes through these.
  bool get _isSplit => ref.read(toolbarOptionsProvider)['style'] == 'split';

  List<Pen> get _pens => _isSplit
      ? [
          for (final p in ref.read(splitPensProvider)['pens'] as List)
            splitPenOf(p as Map),
        ]
      : ref.read(penSlotsProvider);

  int get _penIndex => _isSplit
      ? ref.read(splitPensProvider)['selected'] as int
      : ref
            .read(selectedPenSlotProvider)
            .clamp(0, ref.read(penSlotsProvider).length - 1);

  Pen get _pen => _pens[_penIndex];

  SplitPensNotifier get _splitPens => ref.read(splitPensProvider.notifier);

  void _selectPen(int i) => _isSplit
      ? _splitPens.apply({'type': 'selectPen', 'index': i})
      : _slots.select(i);

  void _setPenColor(String hex) => _isSplit
      ? _splitPens.setColor(hex)
      : unawaited(_slots.setColor(_penIndex, hex));

  PenSlotsNotifier get _slots => ref.read(penSlotsProvider.notifier);

  /// A tap on slot [i]: pick it (and the pen tool); on the picked one, open
  /// its popover. Not while a stroke is going on.
  void _slotTap(int i) {
    if (_pointer != null) return;
    if (_tool == _Tool.pen && i == _penIndex) {
      _editPen(i);
      return;
    }
    _pickSlot(i);
    _setTool(_Tool.pen); // a pen ends the shape tool
  }

  /// Eraser button: picks the tool; on the picked one, opens its options.
  void _eraserTap() {
    if (_pointer != null || _mode != _Mode.none || _leaving) return;
    if (_tool != _Tool.eraser) return _setTool(_Tool.eraser);
    unawaited(
      showDialog<void>(
        context: context,
        useSafeArea: false, // the bubble is placed in window coordinates
        builder: (_) => EraserDialog(anchor: () => _toolAnchor(_eraserBtn)),
      ),
    );
  }

  /// Laser button: picks the tool; on the picked one, opens its settings.
  void _laserTap() {
    if (_pointer != null || _mode != _Mode.none || _leaving) return;
    if (_tool != _Tool.laser) return _setTool(_Tool.laser);
    unawaited(
      showDialog<void>(
        context: context,
        useSafeArea: false,
        builder: (_) => LaserDialog(anchor: () => _toolAnchor(_laserBtn)),
      ),
    );
  }

  /// Paint bucket button: picks the tool; on the picked one, opens its options.
  Future<void> _fillBtnTap() async {
    if (_pointer != null || _mode != _Mode.none || _leaving) return;
    if (_tool != _Tool.fill) return _setTool(_Tool.fill);
    await showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (_) => FillDialog(
        tolerance: _fillTol,
        gap: _fillGap,
        allVisible: _fillAllVisible,
        // Layers are for a canvas only: a note fills from everything visible.
        onSource: _isCanvas ? (v) => _fillAllVisible = v : null,
        color: ref.read(fillColorProvider),
        onColor: (hex) {
          ref.read(fillColorProvider.notifier).set(hex);
          ref.read(recentPenColorsProvider.notifier).useColor(hex);
        },
        leftHanded: ref.read(leftHandedProvider),
        anchor: () => _toolAnchor(_fillBtn),
        onChanged: (t, g) {
          _fillTol = t;
          _fillGap = g;
        },
      ),
    );
  }

  /// Eyedropper button: just picks the tool (it has no options).
  void _pickBtnTap() {
    if (_pointer != null || _mode != _Mode.none || _leaving) return;
    if (_tool != _Tool.pick) _pickFrom = _tool;
    _setTool(_Tool.pick);
  }

  // The tool the eyedropper came from; it is selected again when a press ends
  // (spec/fill.md `tools.fillEyedropper`).
  _Tool _pickFrom = _Tool.pen;
  void _pickBack() {
    if (_tool == _Tool.pick) _setTool(_pickFrom);
    _pickFrom = _Tool.pen;
  }

  // The eyedropper press going on (spec/fill.md `fill.pick`): the Light raster
  // of the page under the finger is read at the finger, a loupe shows it.
  _Pick? _pick;

  void _pickBegin(PointerDownEvent e, Offset doc, String pageId) {
    final i = _pages.indexWhere((p) => p['id'] == pageId);
    if (i < 0) return;
    var page = _canvasShown(_pages[i]);
    if (_isCanvas && !_fillAllVisible && page['layers'] is List) {
      // [활성 레이어]: only that layer's elements are in the picture the region is found in.
      final lid = _activeOf(page), ls = pageLayers(page);
      page = {
        for (final e in page.entries)
          if (e.key != 'layers') e.key: e.value,
        'elements': [
          for (final e in page['elements'] as List)
            if (e is Map && layerOf(ls, e) == lid) e,
        ],
      };
    }
    final w = (page['width'] as num).toDouble();
    final h = (page['height'] as num).toDouble();
    final scale = math.min(2.0, math.sqrt(4e6 / (w * h)));
    final pk = _pick =
        _Pick(
            e.pointer,
            _pageOrigin(pageId),
            scale,
            (w * scale).ceil(),
            (h * scale).ceil(),
          )
          ..doc = doc
          ..screen = _raw[e.pointer] ?? e.localPosition;
    pk.loaded = () async {
      try {
        final bg = page['background'];
        final pdf = isPdfBackground(bg)
            ? await _assetStore.pdfPath((bg as Map)['asset'] as String)
            : null;
        pk.px = await renderPageRaster(
          page,
          pk.w,
          pk.h,
          readAsset: (hash) async {
            final b = await _assetStore.read(hash);
            return b == null ? null : Uint8List.fromList(b);
          },
          pdfPath: pdf == null ? null : (_) => pdf,
          scale: scale,
          keepAlpha: true,
        );
      } catch (_) {}
      if (mounted) _tick.value++;
    }();
    _tick.value++;
  }

  /// The press ended: the colour under it becomes the pen colour.
  Future<void> _pickEnd(_Pick pk) async {
    await pk.loaded;
    if (_pick == pk) _pick = null;
    _tick.value++;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final px = pk.px, o = pk.pixel();
    if (px == null) {
      _pickBack();
      return _snack(l10n.fillFailed);
    }
    final c = o == null
        ? null
        : fillPick(px[o], px[o + 1], px[o + 2], px[o + 3]);
    final toFill = _pickFrom == _Tool.fill;
    _pickBack();
    if (c == null) return _snack(l10n.eyedropperTransparent);
    if (toFill) {
      ref.read(fillColorProvider.notifier).set(c);
    } else {
      _setPenColor(c);
    }
    ref.read(recentPenColorsProvider.notifier).useColor(c);
  }

  /// A paint bucket tap: rasters the page in Light colors, finds the region
  /// (`fill.region`) and adds one `fill` element (one undo step).
  Future<void> _fillTapped(
    ({int pointer, String pageId, Offset page}) tt,
  ) async {
    final l10n = AppLocalizations.of(context);
    final pageId = tt.pageId;
    final i = _pages.indexWhere((p) => p['id'] == pageId);
    if (i < 0 || _fillBusy) return;
    final page = _canvasShown(_pages[i]);
    final w = (page['width'] as num).toDouble();
    final h = (page['height'] as num).toDouble();
    final at = tt.page - _pageOrigin(pageId);
    final scale = math.min(2.0, math.sqrt(4e6 / (w * h)));
    final wPx = (w * scale).ceil(), hPx = (h * scale).ceil();
    final color = ref.read(fillColorProvider).substring(0, 7);
    final tol = _fillTol, gap = _fillGap;
    _fillBusy = true;
    try {
      final bg = page['background'];
      final pdf = isPdfBackground(bg)
          ? await _assetStore.pdfPath((bg as Map)['asset'] as String)
          : null;
      final px = await renderPageRaster(
        page,
        wPx,
        hPx,
        readAsset: (hash) async {
          final b = await _assetStore.read(hash);
          return b == null ? null : Uint8List.fromList(b);
        },
        pdfPath: pdf == null ? null : (_) => pdf,
        scale: scale,
        keepAlpha: true,
      );
      if (px == null) {
        if (mounted) _snack(l10n.fillFailed);
        return;
      }
      final out = await compute(_runFill, (
        px,
        wPx,
        hPx,
        (at.dx * scale).floor(),
        (at.dy * scale).floor(),
        color,
        tol,
        gap,
      ));
      if (!mounted ||
          _readOnly ||
          _receiving ||
          _history.isLocked(pageId) ||
          !_pages.any((p) => p['id'] == pageId)) {
        return;
      }
      if (out.path.isEmpty) return; // same colour or off the page: no op
      final err = _history.doOp({
        'op': 'addFill',
        'pageId': pageId,
        'fill': {
          'id': newId(),
          'type': 'fill',
          'color': color,
          'path': fillPathToPage(out.path, scale),
          'tolerance': tol,
          'layerId': ?_layerIdFor(pageId),
        },
      }, _ctx());
      setState(() {});
      _tick.value++;
      _strokeEnded(pageId);
      if (err != null) {
        _snack(l10n.fillFailed);
      } else {
        _commit();
        if (out.simplified) _snack(l10n.fillSimplified);
      }
    } catch (_) {
      if (mounted) _snack(l10n.fillFailed);
    } finally {
      _fillBusy = false;
    }
  }

  bool _fillBusy = false;

  // ---- layers (Stories 37.2, 37.4, 37.8, 37.10) ---------------------------

  // The active layer per page: client state, not in the note. Unknown or
  // missing means the top layer.
  final _activeLayer = <String, String>{};
  final _layerTick = ValueNotifier<int>(0);
  // Paint bucket region source (spec/fill.md, 37.10): the active layer only,
  // or everything visible (the Epic 35 screen-based behaviour).
  bool _fillAllVisible = true;

  Map<String, dynamic>? _pageById(String? id) =>
      _pages.where((p) => p['id'] == id).firstOrNull;

  /// `layerId` for a new element on [pageId]; null on a page without layers.
  String? _layerIdFor(String pageId) {
    final p = _pageById(pageId);
    return p == null ? null : targetLayerId(p, _activeLayer[pageId]);
  }

  /// The layer the panel marks active on [page] (the top layer by default).
  String _activeOf(Map<String, dynamic> page) {
    final ls = pageLayers(page);
    final a = _activeLayer[page['id']];
    return ls.any((l) => l['id'] == a) ? a! : ls.last['id'] as String;
  }

  /// One layer operation through the history: one undo step. Error code or null.
  String? _layerOp(Map<String, dynamic> op, {List<String> ids = const []}) {
    if (_leaving || !mounted || _readOnly || _receiving || _pointer != null) {
      return 'busy';
    }
    _commitText();
    if (_history.isLocked(op['pageId'] as String?)) {
      _blocked();
      return 'pageReadOnly';
    }
    final err = _history.doOp(op, _ctx(ids: ids));
    if (err != null) {
      final l10n = AppLocalizations.of(context);
      _snack(
        err == 'limit'
            ? l10n.layerLimit
            : err == 'lastLayer'
            ? l10n.layerLast
            : l10n.historyNotApplied,
      );
      return err;
    }
    setState(() {});
    _tick.value++;
    _layerTick.value++;
    _commit();
    return null;
  }

  // The layer panel is open while its button is on (Story 54.2); it is not
  // modal, so the pen keeps drawing under it.
  bool _layersOpen = false;
  Timer? _layerTimer;

  // The panel redraws once the editor has been quiet (stroke end, zoom end),
  // not on every pointer point: thumbnails are cached and cost nothing then.
  void _layerSettle() {
    if (!_layersOpen) return;
    _layerTimer?.cancel();
    _layerTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted && _layersOpen) _layerTick.value++;
    });
  }

  LayerPanelHost? _layerHost;

  void _openLayers() {
    if (_leaving) return;
    if (_layersOpen) {
      setState(() => _layersOpen = false);
      return;
    }
    final pageId = _pages[_activeIndex()]['id'] as String;
    Map<String, dynamic> page() => _pageById(pageId) ?? _pages.first;
    _layerHost = LayerPanelHost(
      changed: _layerTick,
      page: page,
      active: () => _activeOf(page()),
      onActive: (id) {
        _activeLayer[pageId] = id;
        _layerTick.value++;
      },
      onAdd: () {
        final id = newId();
        final r = _layerOp({
          'op': 'addLayer',
          'pageId': pageId,
          'id': id,
          'above': _activeOf(page()),
        });
        if (r == null) {
          _activeLayer[pageId] = id;
          _layerTick.value++;
        }
      },
      onDuplicate: (id) {
        final n = normalizeLayers(
          page(),
        )['elements'].where((e) => (e as Map)['layerId'] == id).length;
        final nid = newId();
        final r = _layerOp(
          {'op': 'duplicateLayer', 'pageId': pageId, 'id': id, 'newId': nid},
          ids: [for (var i = 0; i < n; i++) newId()],
        );
        if (r == null) {
          _activeLayer[pageId] = nid;
          _layerTick.value++;
        }
      },
      onMerge: (id) => unawaited(_layerMerge(pageId, id)),
      onDelete: (id) {
        final r = _layerOp({'op': 'deleteLayer', 'pageId': pageId, 'id': id});
        if (r == null) _clearSelection();
      },
      onRename: (id, name) => _layerOp({
        'op': 'renameLayer',
        'pageId': pageId,
        'id': id,
        'name': name,
      }),
      onMove: (id, index) => _layerOp({
        'op': 'moveLayer',
        'pageId': pageId,
        'id': id,
        'index': index,
      }),
      onVisible: (id, v) => _layerOp({
        'op': 'setLayerVisible',
        'pageId': pageId,
        'id': id,
        'visible': v,
      }),
      onOpacity: (id, v) => _layerOp({
        'op': 'setLayerOpacity',
        'pageId': pageId,
        'id': id,
        'opacity': v,
      }),
      onBlend: (id, b) => _layerOp({
        'op': 'setLayerBlend',
        'pageId': pageId,
        'id': id,
        'blend': b,
      }),
    );
    setState(() => _layersOpen = true);
  }

  /// The panel beside the toolbar's free edge: right, or left when the toolbar
  /// is docked right or the layout is left-handed and the bar is not left.
  Widget _layerPanelOverlay(Rect bar, Size win, EdgeInsets pad) {
    final host = _layerHost;
    if (host == null) return const SizedBox.shrink();
    final dock = ref.read(toolbarPosProvider).dock;
    final left = dock == ToolbarDock.right;
    final top = (dock == ToolbarDock.top ? bar.bottom : pad.top) + 56;
    final bottom = dock == ToolbarDock.bottom
        ? win.height - bar.top + 8
        : pad.bottom + 8;
    return Positioned(
      top: top,
      bottom: bottom,
      left: left ? pad.left + 8 : null,
      right: left ? null : pad.right + 8,
      child: Align(
        alignment: Alignment.topCenter,
        child: LayerPanel(host: host),
      ),
    );
  }

  /// Merge down; when the picture changes, asks first (spec/layers.md).
  Future<void> _layerMerge(String pageId, String id) async {
    final page = _pageById(pageId);
    if (page == null) return;
    final op = {'op': 'mergeDown', 'pageId': pageId, 'id': id};
    final dry = applyLayerOpToPage(
      page,
      op,
      rev: '',
      now: '',
      editedBy: '',
      lastSeenRemoteSeq: 0,
      ids: const [],
    );
    if (dry.error != null) return;
    if (dry.warning == 'visualChange') {
      final l10n = AppLocalizations.of(context);
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(l10n.layerMergeWarnTitle),
          content: Text(l10n.layerMergeWarnBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(l10n.layerMergeConfirm),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    if (_layerOp(op) == null) {
      // The merged layer is the active one (spec/layers.md "After a merge").
      final keep = dry.activeLayerId;
      if (keep == null) {
        _activeLayer.remove(pageId);
      } else {
        _activeLayer[pageId] = keep;
      }
      _layerTick.value++;
    }
  }

  /// [레이어로 이동]: the selected elements go to a layer picked from a list.
  Future<void> _moveSelToLayer() async {
    final pageId = _selPage, page = _pageById(pageId);
    if (pageId == null || page == null || !_canEditSel || _selected.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final ls = pageLayers(page);
    final to = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(l10n.layerMoveToTitle),
        children: [
          for (var i = ls.length - 1; i >= 0; i--)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, ls[i]['id'] as String),
              child: Text(layerLabel(l10n, ls[i], i)),
            ),
        ],
      ),
    );
    if (to == null || !mounted) return;
    _layerOp({
      'op': 'moveElements',
      'pageId': pageId,
      'ids': _selected.toList(),
      'layerId': to,
    });
  }

  /// A canvas has no toolbar: its bubbles point at the puck.
  PenBubbleAnchor _puckAnchor() {
    final c = puckCenter(
      ref.read(puckPosProvider),
      _size,
      leftHanded: ref.read(leftHandedProvider),
    );
    final r = Rect.fromCircle(center: c, radius: puckRadius);
    return PenBubbleAnchor(r, r, vertical: false);
  }

  PenBubbleAnchor _toolAnchor(GlobalKey key) {
    if (_usePuck) return _puckAnchor();
    final pos = ref.read(toolbarPosProvider);
    final bar = _barRect(pos, _size, _safe);
    // With the tools behind one button, their own buttons are not on the bar.
    final box =
        (key.currentContext ?? _toolsBtn.currentContext)?.findRenderObject()
            as RenderBox?;
    final tool = box != null && box.attached
        ? box.localToGlobal(Offset.zero) & box.size
        : bar;
    return PenBubbleAnchor(tool, bar, vertical: pos.vertical);
  }

  /// Shape button: picks the tool; on the picked one, opens the shape bubble.
  Future<void> _shapeTap({bool open = false}) async {
    if (_pointer != null || _mode != _Mode.none || _leaving) return;
    if (_tool != _Tool.shape) {
      _setTool(_Tool.shape);
      if (!open) return;
    }
    await showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (_) => ShapeToolDialog(
        kind: _shapeKind,
        anchor: () => _toolAnchor(_shapeBtn),
        onPick: (k) => setState(() => _shapeKind = k),
      ),
    );
  }

  /// [+]: a copy of the picked slot at the end, then its popover.
  /// The split toolbar asks for the kind instead.
  Future<void> _addSlot() async {
    if (_leaving || _pointer != null || _mode != _Mode.none) return;
    if (_isSplit) {
      final kind = await showDialog<String>(
        context: context,
        useSafeArea: false, // the bubble is placed in window coordinates
        builder: (_) => AddPenDialog(anchor: () => _toolAnchor(_addBtn)),
      );
      if (kind == null || !mounted) return;
      _splitPens.apply({'type': 'addPen', 'tool': kind});
      _setTool(_Tool.pen);
      return;
    }
    final i = _slots.add();
    _setTool(_Tool.pen);
    await _editPen(i);
  }

  /// Opens the pen popover; not while a stroke or a gesture is going on.
  Future<void> _editPen(int index) async {
    if (_leaving || _pointer != null || _mode != _Mode.none) return;
    // A speech bubble on the tool button; re-read at every layout (rotation).
    PenBubbleAnchor anchor() {
      if (_usePuck) return _puckAnchor();
      final pos = ref.read(toolbarPosProvider);
      final bar = _barRect(pos, _size, _safe);
      final tool = _slotFocus.context?.findRenderObject() != null
          ? _slotFocus.rect
          : bar;
      return PenBubbleAnchor(tool, bar, vertical: pos.vertical);
    }

    ref.read(hintsProvider.notifier).done(Hint.penEdit);
    final split = _isSplit;
    final delete = await showDialog<bool>(
      context: context,
      useSafeArea: false, // the bubble is placed in window coordinates
      builder: (_) => split
          ? ProviderScope(
              overrides: [
                penSlotsProvider.overrideWith(SplitPenSlotsNotifier.new),
              ],
              child: PenEditDialog(index: index, anchor: anchor, split: true),
            )
          : PenEditDialog(index: index, anchor: anchor),
    );
    if (!mounted) return;
    _slotFocus.requestFocus();
    if (delete != true) return;
    final VoidCallback restore;
    if (split) {
      final pens = ref.read(splitPensProvider)['pens'] as List;
      if (pens.length <= 1) return;
      final pen = pens[index] as Map;
      final splitPens = _splitPens; // the snackbar may outlive this editor
      splitPens.apply({'type': 'deletePen', 'index': index});
      restore = () => splitPens.restore(index, pen, index);
    } else {
      final removed = _slots.remove(index);
      if (removed == null) return;
      final slots = _slots;
      restore = () => slots.restore(index, removed.pen, removed.selected);
    }
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        appSnackBar(
          content: Text(l10n.penSlotDeleted),
          action: SnackBarAction(label: l10n.undo, onPressed: restore),
        ),
      );
  }

  /// The session's history for this note, unless the saved note differs
  /// from it in any way (a failed save, another edit): then start fresh
  /// rather than undo into state that is not on disk.
  History _sessionHistory() {
    final map = ref.read(noteHistoriesProvider);
    final id = widget.note.noteId;
    final h = map[id];
    if (h != null && _same(h.note.copyJson(), widget.note.copyJson())) {
      h.note = widget.note;
      return h;
    }
    return map[id] = History(widget.note);
  }

  static bool _same(Object? a, Object? b) {
    if (a is Map && b is Map) {
      return a.length == b.length &&
          a.keys.every((k) => b.containsKey(k) && _same(a[k], b[k]));
    }
    if (a is List && b is List) {
      return a.length == b.length &&
          Iterable<int>.generate(a.length).every((i) => _same(a[i], b[i]));
    }
    return a == b;
  }

  Ctx _ctx({List<String> ids = const []}) => Ctx(
    ids: ids,
    rev: newId(),
    now: canonicalNow(DateTime.now()),
    editedBy: deviceEditedBy,
    lastSeenRemoteSeq: _lastSeen,
    revs: LazyIds(newId),
    pageIds: LazyIds(newId),
    elementIds: LazyIds(newId),
    orderRev: newId(),
  );

  /// Queues the history's current note for saving.
  void _commit() {
    _syncAssets();
    _latest = _history.note;
    _saveSoon();
  }

  /// A save runs after the pen has been still for a moment, never while a
  /// stroke is being drawn: a save of a big note takes long enough to hold
  /// the next stroke up. [_flush], leaving and pausing save at once.
  Timer? _saveTimer;
  void _saveSoon() {
    _saveTimer?.cancel();
    if (_running != null) return; // the running save takes [_latest] next
    _saveTimer = Timer(const Duration(milliseconds: 700), () {
      if (_pointer != null) return _saveSoon();
      _saveNow();
    });
  }

  void _saveNow() {
    _saveTimer?.cancel();
    if (_latest != null) {
      _running ??= _drain().whenComplete(() => _running = null);
    }
  }

  void _undo() => _replay(true);
  void _redo() => _replay(false);

  void _replay(bool undo) {
    _commitText();
    if (!mounted || _pointer != null || _leaving || _readOnly) return;
    if (_pageLocked) {
      _blocked();
      return;
    }
    final depth = undo ? _history.undoDepth : _history.redoDepth;
    if (depth == 0) return;
    _selTurn = 0; // the frame of a turned group is forgotten
    final shape = _shape(), at = _activeIndex(), cur = _curId(at);
    final err = undo ? _history.undo(_ctx()) : _history.redo(_ctx());
    if (err != null) {
      _snack(AppLocalizations.of(context).historyNotApplied);
      return;
    }
    if (shape != _shape())
      _relayoutAt(_follow(cur, at)); // made, removed, turned
    setState(() {});
    _tick.value++;
    _commit();
  }

  // ---- page operations (Stories 6.4, 6.6, 6.8) ---------------------------

  /// Pages, their order and sizes: what changes the layout.
  String _shape() =>
      [for (final p in _pages) '${p['id']}:${p['width']}x${p['height']}']
          .join(',');

  String? _curId(int i) =>
      i < _pages.length ? _pages[i]['id'] as String? : null;

  /// Where the page [id] is now; [at] (clamped later) when it is gone.
  int _follow(String? id, int at) {
    final j = _pages.indexWhere((p) => p['id'] == id);
    return j < 0 ? at : j;
  }

  /// The view after the page list changed, with page [i] kept in view.
  void _relayoutAt(int i) {
    if (_vp == null || _pages.isEmpty) return;
    _stopAnim();
    final a = i.clamp(0, _pages.length - 1);
    _vp = _fit != _Fit.free ? _laidOut(_fit, a) : _clamp(_vp!);
  }

  /// One page operation through the note's history and save queue (AD-16).
  /// Error code, or null when done.
  String? _pageOp(Map<String, dynamic> op, {bool record = true}) {
    if (_leaving || !mounted || _readOnly || _receiving || _pointer != null) {
      return 'busy';
    }
    _commitText();
    final touched = [
      op['pageId'],
      ...?(op['pageIds'] as List?),
      for (final it in (op['items'] as List? ?? const []))
        if (it is Map) it['pageId'],
    ];
    // A page waiting for a conflict answer stays as it is.
    if (op['op'] != 'movePages' &&
        op['op'] != 'addPage' &&
        touched.any((id) => _history.isLocked(id as String?))) {
      _blocked();
      return 'pageReadOnly';
    }
    final at = _activeIndex(), cur = _curId(at);
    final err = _history.doOp(op, _ctx(), record: record);
    if (err != null) {
      _snack(AppLocalizations.of(context).historyNotApplied);
      return err;
    }
    _clearSelection();
    _relayoutAt(_follow(cur, at));
    setState(() {});
    _tick.value++;
    _commit();
    return null;
  }

  /// Page id the overview calls current; it follows the view when it opens.
  String? _ovCur;
  bool _ovDirty = false;

  int get _ovIndex {
    final i = _pages.indexWhere((p) => p['id'] == _ovCur);
    return i < 0 ? _activeIndex() : i;
  }

  // The pull past the end that adds a page (Story 6.4): how far the fingers
  // went beyond the edge of the paging axis, negative past the end.
  static const _pullAt = 240.0; // 1.5 x 160 (Epic 9 device check)
  final _pull = ValueNotifier<double>(0);

  void _pulled(
    PageViewport cand,
    PageViewport c,
    Offset d, {
    bool abs = false,
  }) {
    if (_isCanvas) return; // one fixed page: nothing to pull in
    final v = _laidMode.isVertical;
    final lost = v
        ? cand.offset.dy - c.offset.dy
        : cand.offset.dx - c.offset.dx;
    final dd = v ? d.dy : d.dx;
    final p = _pull.value;
    _pull.value = abs
        ? lost
        : lost != 0
        ? p + lost
        : p < 0
        ? math.min(0.0, p + dd)
        : p > 0
        ? math.max(0.0, p + dd)
        : 0.0; // only a view that hit the edge starts a pull
  }

  /// The fingers are up: past the threshold, a page goes in at that end.
  void _endPull() {
    final p = _pull.value;
    _pull.value = 0;
    if (p.abs() < _pullAt || _leaving || _readOnly || _receiving) return;
    final index = p < 0 ? _pages.length : 0;
    if (_pageOp({'op': 'addPage', 'index': index}) != null) return;
    _goTo(_laidOut(_Fit.width, index), _Fit.width);
    _snack(AppLocalizations.of(context).pageAdded(index + 1));
  }

  /// How far the pages follow a pull of [p]: it gets harder the further you
  /// go, like a rubber band (Story 6.4). Negative past the end.
  static double _pullShift(double p) =>
      p.sign * 200 * (1 - math.exp(-p.abs() / 200));

  /// The pages move with the pull and leave a blank strip at that end.
  Widget _pullable(Widget child) => ValueListenableBuilder<double>(
    valueListenable: _pull,
    builder: (context, p, _) {
      if (p == 0) return child;
      final shift = _pullShift(p);
      return Transform.translate(
        offset: _laidMode.isVertical ? Offset(0, shift) : Offset(shift, 0),
        child: child,
      );
    },
  );

  /// The progress ring in the middle of the blank strip the pull opened.
  Widget _pullIndicator(AppLocalizations l) => Positioned.fill(
    child: IgnorePointer(
      child: ValueListenableBuilder<double>(
        valueListenable: _pull,
        builder: (context, p, _) {
          if (p == 0) return const SizedBox.shrink();
          final t = (p.abs() / _pullAt).clamp(0.0, 1.0);
          final vertical = _laidMode.isVertical;
          final end = p < 0;
          final shift = _pullShift(p).abs();
          final align = vertical
              ? (end ? Alignment.bottomCenter : Alignment.topCenter)
              : (end ? Alignment.centerRight : Alignment.centerLeft);
          return Align(
            alignment: align,
            child: SizedBox(
              width: vertical ? double.infinity : shift,
              height: vertical ? shift : double.infinity,
              child: ClipRect(
                child: Semantics(
                  liveRegion: true,
                  label: t >= 1 ? l.pagePullRelease : l.pagePullMore,
                  // A short pull opens a strip lower than the ring: clipped.
                  child: OverflowBox(
                    maxHeight: double.infinity,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: CircularProgressIndicator(
                            value: t,
                            strokeWidth: 6,
                            backgroundColor: Kk.componentsPageThumbnailBorder,
                          ),
                        ),
                        const SizedBox(height: KkjTokens.spacing2),
                        Text(
                          t >= 1 ? l.pagePullRelease : l.pagePullMore,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  /// The page the overview shows as current once [gone] are taken away: the
  /// next page, else the previous one (Story 6.4).
  void _ovAfterDelete(Set<String> gone) {
    if (!gone.contains(_ovCur)) return;
    final at = _ovIndex;
    String? pick;
    for (var i = at + 1; i < _pages.length && pick == null; i++) {
      if (!gone.contains(_pages[i]['id'])) pick = _pages[i]['id'] as String;
    }
    for (var i = at - 1; i >= 0 && pick == null; i--) {
      if (!gone.contains(_pages[i]['id'])) pick = _pages[i]['id'] as String;
    }
    _ovCur = pick;
  }

  bool get _pageLocked => _history.isLocked(_page?['id'] as String?);

  /// Resolves when no stroke is in progress; the value is the page id of the
  /// stroke that just ended, else null.
  Future<String?> _strokeEnd() => _pointer == null
      ? Future<String?>.value()
      : (_strokeDone ??= Completer<String?>()).future;

  void _strokeEnded(String? pageId) {
    final c = _strokeDone;
    _strokeDone = null;
    c?.complete(pageId);
  }

  /// Makes exactly the pages of [ids] that the note still has read-only (a
  /// resolved page is editable again); a stroke in progress is let to end
  /// first.
  void _lockWhenIdle(Set<String> ids) {
    if (_pointer != null) {
      unawaited(_strokeEnd().then((_) => _lockWhenIdle(ids)));
      return;
    }
    final here = {for (final p in _history.note.pages) p['id'] as String};
    final set = ids.where(here.contains).toSet();
    if (_history.sameLocks(set)) return;
    _history.setLocks(set);
    if (mounted) setState(() {});
  }

  /// A write on a locked page was refused: stress the banner once and say so.
  void _blocked() {
    if (!mounted) return;
    if (!_emphasis && !MediaQuery.disableAnimationsOf(context)) {
      setState(() => _emphasis = true);
      _emphasisTimer?.cancel();
      _emphasisTimer = Timer(const Duration(milliseconds: 800), () {
        _emphasisTimer = null;
        if (mounted) setState(() => _emphasis = false);
      });
    }
    final now = DateTime.now();
    final last = _announcedAt;
    if (last != null && now.difference(last) < const Duration(seconds: 1)) {
      return;
    }
    _announcedAt = now;
    _announce(AppLocalizations.of(context).conflictReadOnlyBlocked);
  }

  void _announce(String text, {bool polite = false}) {
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        text,
        Directionality.of(context),
        assertiveness: polite ? Assertiveness.polite : Assertiveness.assertive,
      ),
    );
  }

  /// A conflict that showed up while the editor is open.
  void _announceConflict(ConflictInfo c) {
    final l = AppLocalizations.of(context);
    _announce(
      c.kind == 'remoteDeleted'
          ? l.conflictFoundDeleted(c.index + 1)
          : l.conflictFound(c.index + 1),
    );
  }

  // Page rectangles in document coordinates come from [layoutPages].
  List<Map<String, dynamic>> get _pages => _history.note.pages;

  // The view mode the current layout was made for (see [_layout]).
  PageViewMode _laidMode = PageViewMode.vertical;

  ({List<Rect> rects, double w, double h}) _geometry() {
    final r = layoutPages([
      for (final p in _pages)
        Size((p['width'] as num).toDouble(), (p['height'] as num).toDouble()),
    ], _laidMode);
    return (rects: r.rects, w: r.w, h: r.h);
  }

  /// The page nearest the middle of what is on screen: the one that undo,
  /// the read-only mark and "fit page" talk about.
  int _activeIndex() {
    final n = _pages.length;
    final vp = _vp;
    if (n < 2 || vp == null) return 0;
    return activeIndexOf(_geometry().rects, vp.toPage(_viewMid));
  }

  /// The middle of the padded view.
  Offset get _viewMid => Offset(
    _size.width / 2,
    _padding.top + (_size.height - _padding.vertical) / 2,
  );

  /// Puts the stored place back at the middle of the view, at the width fit
  /// (spec/page-view.md "Last place"). False when there is none or its page is
  /// gone, or the view was moved since.
  bool _resume() {
    final at = _resumeAt;
    if (at == null || !identical(_vp, _resumed)) return false;
    final i = _pages.indexWhere((p) => p['id'] == at.pageId);
    if (i < 0) return false;
    final r = _geometry().rects[i];
    final s = _laidOut(_Fit.width, i).scale;
    var v = _clamp(
      PageViewport(s, _viewMid - (r.topLeft + Offset(at.x, at.y)) * s),
    );
    if (_isTurn) {
      // A turned view rests on a unit, whatever the size it was left in.
      final us = _turnUnits(s);
      final c = (_laidMode.isVertical ? r.center.dy : r.center.dx) * s;
      final u = us.indexWhere((u) => c >= u.start && c <= u.start + u.size);
      if (u >= 0) {
        final o = turnOffset(us, _turnLen, u, u, _turnOffsetOf(v));
        v = _clamp(
          PageViewport(
            s,
            _laidMode.isVertical
                ? Offset(v.offset.dx, _padding.top - o)
                : Offset(_padding.left - o, v.offset.dy),
          ),
        );
      }
    }
    _vp = _resumed = v;
    _fit = _Fit.free;
    return true;
  }

  /// Remembers the place on this device only; the note itself is not touched.
  void _saveView() {
    final vp = _anim.isAnimating ? _to : _vp;
    if (vp == null || _isCanvas || _pages.isEmpty) return;
    final mid = vp.toPage(_viewMid);
    final rects = _geometry().rects;
    final i = activeIndexOf(rects, mid);
    final p = mid - rects[i].topLeft;
    unawaited(
      _lastViews.write(widget.note.noteId, (
        pageId: _pages[i]['id'] as String,
        x: p.dx,
        y: p.dy,
      )),
    );
  }

  Map<String, dynamic>? get _page {
    final pages = _pages;
    return pages.isEmpty ? null : pages[_activeIndex()];
  }

  /// Screen place of a laser point; null when its page is gone.
  Offset? _laserToScreen(String? pageId, Offset local) {
    final vp = _vp;
    final i = pageId == null ? -1 : _pages.indexWhere((p) => p['id'] == pageId);
    if (vp == null || (pageId != null && i < 0)) return null;
    final origin = i < 0 ? Offset.zero : _geometry().rects[i].topLeft;
    return vp.offset + (origin + local) * vp.scale;
  }

  /// Index of the page under a document point; -1 between or outside pages.
  int _pageAt(Offset doc) {
    final rects = _geometry().rects;
    for (var i = 0; i < rects.length; i++) {
      if (_inRect(rects[i], doc)) return i;
    }
    return -1;
  }

  // The edges count as inside, as they always did.
  static bool _inRect(Rect r, Offset p) =>
      p.dx >= r.left && p.dy >= r.top && p.dx <= r.right && p.dy <= r.bottom;

  @override
  void initState() {
    super.initState();
    if (!_isCanvas) _resumeAt = _lastViews.read(widget.note.noteId);
    listenPenButton(_penButtonToggle);
    _tick.addListener(_forwardTick);
    _tick.addListener(_layerSettle);
    WidgetsBinding.instance.addObserver(this);
    // No upload of this note while it is open; a background upload asks the
    // queue to reach the disk first.
    _openNote.set(widget.note.noteId);
    _coordinator.flushOpen = _flush;
    // A sync result for this note is merged into this queue and history.
    _hosts.register(widget.note.noteId, _host);
    _images.addListener(_onAssets);
    _pdf.addListener(_onAssets);
    BrushAssets.instance.attach(_assetStore, _assetSync);
    _syncAssets();
    // A receive may have replaced the note before the mark was set.
    unawaited(_rereadDisk());
    // Not needed for the first frame: wait for the route transition to end so
    // disk and network work does not compete with it.
    _afterTransition(() {
      _loadLastSeen();
      // Asks Drive whether the note is current (not awaited: never blocks
      // opening).
      unawaited(ref.read(noteReceiverProvider).noteOpened(widget.note.noteId));
    });
    if (_receiving) _watchReceiving(true);
    if (widget.openResolveSheet) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openSheet());
    }
    final a = widget.arrival;
    if (a != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _arrive(a));
    }
  }

  void _afterTransition(void Function() run) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final a = ModalRoute.of(context)?.animation;
      if (a == null || a.isCompleted) return run();
      void l(AnimationStatus s) {
        if (s != AnimationStatus.completed && s != AnimationStatus.dismissed) {
          return;
        }
        a.removeStatusListener(l);
        if (mounted) run();
      }

      a.addStatusListener(l);
    });
  }

  /// Story 5.13: the chip, the way back and the announcement, once.
  void _arrive(NoteArrival a) {
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    final title = _history.note.title;
    setState(() => _chip = l.noteChip(title, a.n, a.total));
    _chipTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _chip = null);
    });
    // The small way back, bottom left, for the time a snackbar stayed.
    setState(() => _back = a);
    _backTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _back = null);
    });
    _announce(l.noteOpened(title), polite: true);
  }

  void _goBack(NoteArrival a) {
    _backTimer?.cancel();
    setState(() => _back = null);
    unawaited(_hopTo(a.backNoteId, dir: -a.dir));
  }

  /// Previous (-1) or next (+1) note in library order; at an end (or without
  /// a library) the content just bounces.
  Future<void> _hop(int dir) async {
    if (_leaving || _hopping) return;
    final ids = ref.read(openableNoteIdsProvider);
    final id = widget.note.noteId;
    final nb = neighbours(ids, id);
    if (widget.onHop == null || (dir < 0 ? nb.prev : nb.next) == null) {
      _bounce(-dir * 24.0);
      return;
    }
    final at = ids.indexOf(id);
    await _go(dir, ids.length, () async {
      // Skips what cannot be read right now.
      for (var j = at + dir; j >= 0 && j < ids.length; j += dir) {
        final n = (await _store.read(ids[j]))?.note;
        if (n != null) return (note: n, n: j + 1);
      }
      return null;
    });
  }

  /// The snackbar's way back: straight to [id], no chip or snackbar there.
  Future<void> _hopTo(String id, {required int dir}) => _go(dir, 0, () async {
    final n = (await _store.read(id))?.note;
    return n == null ? null : (note: n, n: 0);
  });

  Future<void> _go(
    int dir,
    int total,
    Future<({Note note, int n})?> Function() find,
  ) async {
    if (_leaving || _hopping || !mounted || widget.onHop == null) return;
    _hopping = true;
    try {
      // The target first: with none, nothing of the editing state is touched.
      final to = await find();
      if (!mounted || _leaving) return;
      if (to == null) {
        _bounce(-dir * 24.0);
        return;
      }
      if (_menu.isOpen) _menu.close();
      _discardStroke();
      _commitText();
      _clearSelection();
      final resolve = ref.read(noteSyncProvider(to.note.noteId)).hasConflict;
      final arrival = total > 0
          ? NoteArrival(
              backNoteId: widget.note.noteId,
              backTitle: _history.note.title,
              n: to.n,
              total: total,
              dir: dir,
            )
          : null;
      await _leave(
        then: () {
          // Another route (resolve sheet, history) opened meanwhile: it
          // would be replaced instead of this editor, so stay.
          if (ModalRoute.of(context)?.isCurrent != true) {
            _leaving = false;
            return;
          }
          widget.onHop!(to.note, resolve, dir, arrival);
        },
      );
    } finally {
      _hopping = false;
    }
  }

  void _bounce(double dx) {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    setState(() => _bx = dx);
  }

  /// The third finger of a swipe landed in time: nothing else may keep the
  /// touches (a pinch, a stroke, a long press, a tap).
  void _threeArmed() {
    _lpTimer?.cancel();
    _lpTimer = null;
    _tapPointer = -1;
    _textTap = null;
    if (_spA >= 0) {
      _spA = -1;
      _spB = -1;
      _pointer = null;
      _tick.value++;
    }
    _discardStroke();
    _mode = _Mode.ignored;
    _gA = _gB = -1;
  }

  /// Finger counts (3, 4) that have a gesture bound; empty arms nothing.
  Set<int> _threeCounts() {
    final b = ref.read(gestureBindingsProvider);
    return {
      if (b['threeHorizontal'] != 'none' || b['threeVertical'] != 'none') 3,
      if (b['fourHorizontal'] != 'none' || b['fourVertical'] != 'none') 4,
    };
  }

  // brushSize / opacity gesture (spec/gestures.md gestures.value): the value
  // is shown live and written when the touch ends.
  ({String kind, double start, double lo, double hi, double step, bool pct})?
  _gv;
  double _gvValue = 0;
  final _gvLabel = ValueNotifier<String?>(null);
  Timer? _gvTimer;
  String _gvAnnounce = '';

  /// The target of [action] on the current tool, or null (nothing happens).
  ({String kind, double start, double lo, double hi, double step, bool pct})?
  _gvTarget(String action) {
    final pen = _tool == _Tool.pen
        ? _pen
        : _tool == _Tool.shape
        ? ref.read(shapePenProvider)
        : null;
    if (action == 'opacity') {
      if (pen == null || pen.tool == 'highlighter' || pen.tool == 'tape') {
        return null;
      }
      return (
        kind: 'opacity',
        start: brushResolve(pen.tool, pen.brush).opacity,
        lo: 0.05,
        hi: 1.0,
        step: 0.01,
        pct: true,
      );
    }
    if (pen != null) {
      final (lo, hi) = penWidthRange(pen.tool);
      return (
        kind: 'pen',
        start: pen.width.clamp(lo, hi),
        lo: lo,
        hi: hi,
        step: 0.1,
        pct: false,
      );
    }
    return switch (_tool) {
      _Tool.eraser => (
        kind: 'eraser',
        start: ref.read(eraserWidthProvider),
        lo: 2.0,
        hi: 40.0,
        step: 0.1,
        pct: false,
      ),
      _Tool.text => (
        kind: 'text',
        start: ref.read(textSizeProvider),
        lo: sizeMin,
        hi: sizeMax,
        step: 1.0,
        pct: false,
      ),
      _ => null,
    };
  }

  String _gvText(double v) {
    final l10n = AppLocalizations.of(context);
    final g = _gv!;
    return g.pct
        ? l10n.gestureValuePercent('${(v * 100).round()}')
        : l10n.gestureValueSize(
            g.step >= 1 ? v.round().toString() : v.toStringAsFixed(1),
          );
  }

  /// One move of the armed three / four finger touch: lock the axis, then
  /// note move (horizontal) or value change (vertical).
  void _threeMove(Offset d) {
    final t = _three;
    if (t.axis == 'none') {
      t.axis = gestureAxis(d.dx, d.dy);
      if (t.axis == 'none') return;
      t.lockDy = d.dy;
      if (t.axis == 'vertical') {
        final b = ref.read(gestureBindingsProvider);
        final a = b[t.count == 3 ? 'threeVertical' : 'fourVertical'];
        final g = a == 'brushSize' || a == 'opacity' ? _gvTarget(a!) : null;
        if (g != null) {
          _gvTimer?.cancel();
          _gv = g;
          _gvValue = g.start;
          _gvLabel.value = _gvText(g.start);
        }
      }
    }
    if (t.axis == 'horizontal') {
      final b = ref.read(gestureBindingsProvider);
      final a = b[t.count == 3 ? 'threeHorizontal' : 'fourHorizontal'];
      if (a == 'noteMove' && !t.fired && d.dx.abs() >= 64) {
        t.fired = true;
        _swipe(d.dx < 0 ? 1 : -1);
      }
    } else if (_gv != null) {
      final g = _gv!;
      _gvValue = gestureValue(g.start, d.dy - t.lockDy, g.lo, g.hi, g.step);
      _gvLabel.value = _gvText(_gvValue);
    }
  }

  /// A finger of the touch lifted: write the value, let the text linger.
  void _gvEnd() {
    final g = _gv;
    if (g == null) return;
    _gv = null;
    _gvApply(g.kind, _gvValue);
    _gvAnnounce = _gvLabel.value ?? '';
    if (MediaQuery.disableAnimationsOf(context)) {
      _gvLabel.value = null;
    } else {
      _gvTimer = Timer(const Duration(milliseconds: 600), () {
        _gvLabel.value = null;
      });
    }
    setState(() {}); // the polite announcement
  }

  /// Writes a size / opacity [v] of [kind] (not an undo step).
  void _gvApply(String kind, double v) {
    final shape = _tool == _Tool.shape;
    final sel = _penIndex;
    if (_isSplit && !shape && (kind == 'pen' || kind == 'opacity')) {
      return _splitPens.apply({
        'type': kind == 'pen' ? 'editWidth' : 'setOpacity',
        'value': v,
      });
    }
    switch (kind) {
      case 'pen':
        shape
            ? ref.read(shapePenProvider.notifier).setWidth(v)
            : _slots.setWidth(sel, v);
      case 'opacity':
        shape
            ? ref.read(shapePenProvider.notifier).setBrush({
                ...?ref.read(shapePenProvider).brush,
                'opacity': v,
              })
            : _slots.setBrush(sel, {...?_pen.brush, 'opacity': v});
      case 'eraser':
        ref.read(eraserWidthProvider.notifier).set(v);
      case 'text':
        ref.read(textSizeProvider.notifier).set(v);
    }
  }

  void _threeRelease(int id) {
    _three.release(id);
    _gvEnd();
  }

  /// The touch was taken away (cancel, stylus, a 4th finger): drop the live
  /// value without writing it.
  void _gvCancel() {
    _gv = null;
    _gvTimer?.cancel();
    _gvLabel.value = null;
  }

  void _swipe(int dir) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    unawaited(_hop(dir));
  }

  /// The note on disk differs from the one this editor opened with (a
  /// receive landed first): start from the disk's. Not when this editor
  /// already has strokes of its own that are not saved.
  Future<void> _rereadDisk() async {
    try {
      final disk = (await _store.read(widget.note.noteId))?.note;
      if (disk == null || !mounted || _readOnly) return;
      if (_same(disk.copyJson(), _history.note.copyJson())) return;
      if (_pointer != null ||
          _running != null ||
          _latest != null ||
          _failed != null) {
        return;
      }
      _history.adopt(disk, {
        for (final p in _history.note.pages) p['id'] as String,
      });
      _syncAssets();
      _relayout();
      setState(() {});
      _tick.value++;
    } catch (_) {}
  }

  Timer? _latestTimer;
  bool _showLatest = false; // received for over 1,000 ms

  void _watchReceiving(bool on) {
    _latestTimer?.cancel();
    if (on) {
      _latestTimer = Timer(const Duration(milliseconds: 1000), () {
        if (mounted) setState(() => _showLatest = true);
      });
    } else if (_showLatest && mounted) {
      setState(() => _showLatest = false);
    }
  }

  bool get _receiving =>
      ref.read(receiveStateProvider).receiving.contains(widget.note.noteId);

  /// The note was made in a newer format: shown, never edited (Story 3.17).
  bool get _readOnly =>
      ref.read(noteSyncProvider(widget.note.noteId)).newVersion ||
      _modeReadOnly;

  // spec/canvas.md canvas.kind: a canvas has no page UI; an unknown kind or
  // invalid canvas is viewed only and never written back.
  CanvasMode get _cmode => canvasMode(_history.note);
  bool get _isCanvas => _cmode == CanvasMode.canvas;

  // The device setting for this kind: the puck replaces the toolbar.
  bool get _usePuck =>
      ref.read(_isCanvas ? canvasPuckProvider : notePuckProvider);

  // A canvas always shows a white ground (spec/canvas.md). Kept by identity so
  // an unchanged page does not repaint.
  Map<String, dynamic>? _groundSrc, _groundOut;
  Map<String, dynamic> _canvasShown(Map<String, dynamic> p) {
    if (!_isCanvas) return p;
    if (!identical(_groundSrc, p)) {
      _groundSrc = p;
      _groundOut = canvasGround(p);
    }
    return _groundOut!;
  }

  bool get _modeReadOnly => _cmode == CanvasMode.readOnly;

  Future<void> _exportPng() async {
    final l10n = AppLocalizations.of(context);
    final page = _history.note.pages.first;
    final w = page['width'] as num, h = page['height'] as num;
    final store = ref.read(assetStoreProvider);
    final dirOf = ref.read(exportDirProvider);
    final share = ref.read(pngSharerProvider);
    final save = ref.read(deviceSaverProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);
    var withBg = true; // default: background included
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(l10n.exportPngTitle),
          content: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.exportPngBackground),
            value: withBg,
            onChanged: (v) => set(() => withBg = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(l10n.exportPngMenu),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    const scale = 1;
    // Too large: say so before drawing anything.
    if (canvasExportSize(
          w,
          h,
          scale,
          withBg ? 'white' : 'transparent',
        )['error'] !=
        null) {
      if (mounted) _snack(l10n.exportPngTooLarge);
      return;
    }
    try {
      final file = await exportCanvasPng(
        _history.note.toJson(),
        scale: scale,
        background: withBg,
        dir: await dirOf(),
        readAsset: (hash) async {
          final b = await store.read(hash);
          return b == null ? null : Uint8List.fromList(b);
        },
      );
      await saveThenOfferShare(
        messenger: messenger,
        l10n: l10n,
        file: file,
        mime: 'image/png',
        save: save,
        share: share,
      );
    } on CanvasExportTooLarge {
      if (mounted) _snack(l10n.exportPngTooLarge);
    } catch (_) {
      if (mounted) _snack(l10n.exportPngFailed);
    }
  }

  /// `lastSeenRemoteSeq` is taken; the answer is the page ids with an
  /// unresolved conflict, or null when `sync.json` could not be read (the
  /// locks then stay as they are).
  Future<Set<String>?> _readSync() async {
    try {
      final s = await _store.readSync(widget.note.noteId);
      if (s.info.lastSeenRemoteSeq > _lastSeen) {
        _lastSeen = s.info.lastSeenRemoteSeq;
      }
      return {
        for (final c in s.info.unresolvedConflicts) c['pageId'] as String,
      };
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadLastSeen() async {
    final locked = await _readSync();
    if (mounted && locked != null) _lockWhenIdle(locked);
  }

  // ---- conflict resolve sheet (Story 3.21) ------------------------------

  /// When the other device's version was uploaded: the newest revision of
  /// the Drive file while online; null otherwise (the page's `editedAt`
  /// stands in).
  // shortcut: the head revision, not the one that holds the page; fix when
  // the revision id of "theirs" is recorded at merge.
  Future<DateTime?> _otherTime(String? fileId) async {
    if (fileId == null || !ref.read(uploadsAllowedProvider)) return null;
    try {
      final online = await ref
          .read(networkProbeProvider)()
          .timeout(const Duration(seconds: 3), onTimeout: () => false);
      if (!online) return null;
      final revs = await ref
          .read(driveClientProvider)
          .listRevisions(fileId)
          .timeout(const Duration(seconds: 3));
      DateTime? latest;
      for (final r in revs) {
        final t = DateTime.tryParse(r.modifiedTime);
        if (t != null && (latest == null || t.isAfter(latest))) latest = t;
      }
      return latest?.toLocal();
    } catch (_) {
      return null;
    }
  }

  Future<List<ConflictItem>> _conflictItems() async {
    final id = widget.note.noteId;
    final s = await _store.readSync(id);
    final time = s.info.unresolvedConflicts.isEmpty
        ? null
        : await _otherTime(s.info.fileId);
    final items = <ConflictItem>[];
    for (final c in s.info.unresolvedConflicts) {
      try {
        final sc = await _store.readSidecar(
          id,
          c['pageId'] as String,
          c['rev'] as String,
        );
        if (sc == null || sc['page'] is! Map) continue; // nothing to compare
        final current = _pages.where((p) => p['id'] == c['pageId']).firstOrNull;
        // The page must be there unless the other device deleted it.
        if (current == null && c['kind'] != 'remoteDeleted') continue;
        items.add(
          ConflictItem(
            entry: c,
            sidecar: sc,
            current: current,
            otherTime: time,
          ),
        );
      } catch (_) {
        // A damaged entry is skipped; the others can still be settled.
      }
    }
    return items;
  }

  /// [해결하기] and the library card: the sheet over the unresolved conflicts.
  Future<void> _openSheet() async {
    if (_sheetOpen || _leaving || !mounted) return;
    _sheetOpen = true;
    try {
      var items = <ConflictItem>[];
      try {
        items = await _conflictItems();
      } catch (_) {}
      if (!mounted) return;
      if (items.isEmpty) {
        _snack(AppLocalizations.of(context).conflictResolveFailed);
        return;
      }
      final done = await showConflictSheet(
        context,
        items: items,
        onResolve: _resolveChoices,
      );
      // The last conflict is settled: back to the page.
      if (done && mounted) _canvasFocus.requestFocus();
    } finally {
      _sheetOpen = false;
    }
  }

  /// Settles the chosen conflicts one after the other; answers the page ids
  /// that are settled. The first failure stops the rest.
  Future<Set<String>> _resolveChoices(
    List<(ConflictItem, String)> choices,
  ) async {
    final l = AppLocalizations.of(context);
    final done = <String>{};
    for (final (item, choice) in choices) {
      final used = await _resolveOne(item, choice);
      if (used == null) break;
      done.add(item.pageId);
      if (choices.length == 1 && mounted) {
        final n = item.pageNo;
        _announce(switch (used) {
          'mine' => l.conflictResolvedThis(n),
          'theirs' => l.conflictResolvedOther(n),
          'both' => l.conflictResolvedBoth(n),
          'remove' => l.conflictResolvedRemove(n),
          _ => l.conflictResolvedKeep(n),
        }, polite: true);
      }
    }
    if (done.isEmpty) return done;
    if (choices.length > 1 && mounted) {
      _announce(l.conflictResolvedAll(done.length), polite: true);
    }
    // The resolution goes up (the note stays open).
    _syncSoon();
    return done;
  }

  // Resolutions that are in the note but whose `sync.json` write failed, by
  // page id and rev: a retry only writes `sync.json` again, so the note is
  // never resolved twice (keep-both would add a page).
  final _unrecorded = <String, (Map<String, Object?>, String)>{};

  /// One `resolveConflict` through the merge host, then `sync.json`. Answers
  /// the choice that was applied, or null when nothing was settled.
  Future<String?> _resolveOne(ConflictItem item, String choice) async {
    final id = widget.note.noteId;
    final key = '${item.pageId}:${item.entry['rev']}';
    final saved = _unrecorded[key];
    if (saved != null) {
      if (!await _coordinator.conflictResolved(id, saved.$1, saved.$2))
        return null;
      _unrecorded.remove(key);
      _held = null;
      await _loadLastSeen();
      return saved.$2;
    }
    await _readSync(); // the freshest lastSeenRemoteSeq
    var used = choice;
    var out = <String, Object?>{};
    final ctx = {
      'now': canonicalNow(DateTime.now()),
      'orderRev': newId(),
      'rev': newId(),
      'editedBy': deviceEditedBy,
      'lastSeenRemoteSeq': _lastSeen,
    };
    Map<String, Object?> run(Note live) =>
        resolveConflict(live.copyJson(), item.entry, item.sidecar, used, ctx);
    final applied = await _applyMerge((live) {
      out = run(live);
      if (out['error'] == 'identicalVersions') {
        used = 'theirs'; // same version on both sides: keep one
        out = run(live);
      }
      if (out['result'] != 'resolved') return null;
      return (
        note: Note.trusted(out['note'] as Map<String, dynamic>),
        undoDrop: <String>{...(out['undoDrop'] as List).cast<String>()},
        lastSeen: 0,
      );
    }, () async {});
    if (!applied || out['result'] != 'resolved') return null;
    final conflict = out['conflict'] as Map<String, Object?>;
    var ok = await _coordinator.conflictResolved(id, conflict, used);
    if (!ok) ok = await _coordinator.conflictResolved(id, conflict, used);
    if (!ok) {
      _unrecorded[key] = (conflict, used);
      return null;
    }
    _held = null;
    await _loadLastSeen(); // the page is no longer locked
    return used;
  }

  // ---- version history (Story 3.24) -------------------------------------

  /// The upload of a change that just happened (the note stays open); the
  /// version history reloads when it is done.
  Future<void>? _lastSync;

  void _syncSoon() {
    final id = widget.note.noteId;
    late final Future<void> f;
    f = _coordinator.syncNow(id).catchError((Object _) {}).whenComplete(() {
      if (identical(_lastSync, f))
        _lastSync = null; // done: nothing to wait for
    });
    _lastSync = f;
  }

  /// Story 6.2: the page overview; a tap goes to that page.
  Future<void> _openPages() async {
    if (_leaving || !mounted || _pages.isEmpty) return;
    _ovCur = _page?['id'] as String?;
    _ovDirty = false;
    final host = _OverviewHost(this);
    final picked = await Navigator.of(context).push<PageOverviewResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PageOverview(host: host),
      ),
    );
    if (!mounted) return;
    // Closed after changes: back to the page the overview called current.
    final at = picked?.index ?? (_ovDirty ? _ovIndex : null);
    if (at == null || at >= _pages.length) return;
    _goTo(_laidOut(_Fit.width, at), _Fit.width);
    final ids = picked?.select ?? const <String>[];
    if (ids.isNotEmpty) {
      // The badge: the elements outside the page, ready to be dragged back.
      _setTool(_Tool.lasso);
      _select(_pages[at]['id'] as String, ids.toSet());
    }
    _canvasFocus.requestFocus();
  }

  /// Story 8.2: PDF export of the note as it is on this device; read only.
  Future<void> _openExport() async {
    if (_leaving || !mounted) return;
    await showExportScreen(
      context,
      note: _history.note,
      currentIndex: _pages.isEmpty ? 0 : _activeIndex(),
    );
    if (mounted) _canvasFocus.requestFocus();
  }

  Future<void> _openHistory() async {
    if (_leaving || !mounted) return;
    final restored = await showVersionHistory(
      context,
      noteId: widget.note.noteId,
      onRestore: _restoreVersion,
      sync: () => _lastSync,
    );
    if (!restored || !mounted) return;
    _canvasFocus.requestFocus();
    _announce(AppLocalizations.of(context).versionRestored, polite: true);
  }

  /// The restore procedure of spec `version-history`; the note is changed
  /// through [_applyMerge], the same queue as every edit and every sync.
  Future<RestoreFailure?> _restoreVersion(
    Map<String, Object?> entry,
    String fileId,
  ) async {
    if (_leaving || _readOnly || _receiving) return RestoreFailure.notApplied;
    final id = widget.note.noteId;
    final failure = await ref
        .read(versionRestorerProvider)
        .restore(
          noteId: id,
          fileId: fileId,
          entry: entry,
          live: () => _history.note,
          apply: _applyMerge,
        );
    if (failure == null) {
      if (!mounted) return null; // restored all the same
      _held = null;
      await _loadLastSeen(); // the locks follow the conflicts that are left
      // The restored note goes up like any edit.
      _syncSoon();
    }
    return failure;
  }

  /// Applies a merge to the live note as one item of the save queue (spec
  /// `merge.requeue`). The merge runs on the note as it is now; when an edit
  /// landed while [record] wrote the conflict files, it runs again on the
  /// new note, so nothing drawn meanwhile is lost. The adoption has no
  /// `await` between the check and the swap. Undo and redo records of the
  /// replaced pages are dropped (AD-16) and the buttons follow the rest.
  Future<bool> _applyMerge(
    LiveMerge merge,
    Future<void> Function() record,
  ) async {
    String? stroked; // the page of a stroke that ended while we waited
    for (var tries = 0; tries < 20; tries++) {
      // A stroke in progress ends first, so it is part of the version that
      // goes to the sidecar.
      stroked = await _strokeEnd() ?? stroked;
      final live = _history.note;
      final r = merge(live);
      await record();
      final conflicted = await _readSync();
      if (_pointer != null || !identical(_history.note, live)) continue;
      final here = {for (final p in (r?.note ?? live).pages) p['id'] as String};
      if (conflicted != null) {
        _history.setLocks(conflicted.where(here.contains).toSet());
      }
      if (r != null) {
        final held = stroked != null && (conflicted?.contains(stroked) ?? false)
            ? live.pages.where((p) => p['id'] == stroked).firstOrNull
            : null;
        _history.adopt(r.note, r.undoDrop);
        _relayout();
        _failed = null; // an older snapshot must never be written again
        if (held != null) _held = held;
        if (mounted) {
          setState(() {});
          _tick.value++;
        }
        _commit();
        if (!await _flush())
          return false; // not on disk: no upload, `_lastSeen` stays
        // Only once the merge is adopted and saved: a stroke that follows takes a seq above it.
        if (r.lastSeen > _lastSeen) _lastSeen = r.lastSeen;
      }
      if (mounted) setState(() {});
      await _loadLastSeen();
      return true;
    }
    return false;
  }

  /// The document changed (pages made or taken away): the view follows.
  void _relayout() {
    if (_vp == null || _pages.isEmpty) return;
    _stopAnim();
    if (_resume()) return;
    _vp = _fit != _Fit.free ? _laidOut(_fit, _keepPage) : _clamp(_vp!);
  }

  /// Waits until every queued save is on disk (one more try for a failed
  /// one). Never throws; false when a save is still not on disk.
  Future<bool> _flush() async {
    try {
      _saveNow();
      await _running;
      final f = _failed;
      if (f != null) {
        await _store.write(f);
        _failed = null;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Typed text must not wait for a process the OS may kill.
    if (state != AppLifecycleState.resumed) {
      _commitText();
      _saveNow();
      _saveView();
    }
  }

  @override
  void dispose() {
    listenPenButton(null);
    _saveView();
    for (final c in _caches.values) {
      c.dispose();
    }
    WidgetsBinding.instance.removeObserver(this);
    _latestTimer?.cancel();
    _saveNow(); // a stroke still waiting for its save goes to disk
    _lpTimer?.cancel();
    _laser.dispose();
    _gvTimer?.cancel();
    _gvLabel.dispose();
    _chipTimer?.cancel();
    _backTimer?.cancel();
    _exTimer?.cancel();
    unawaited(setGestureExclusion(const []));
    _emphasisTimer?.cancel();
    _zoomBadgeTimer?.cancel();
    _zoomBadge.dispose();
    _strokeEnded(null);
    if (_coordinator.flushOpen == _flush) _coordinator.flushOpen = null;
    _hosts.unregister(widget.note.noteId, _host);
    _images.removeListener(_onAssets);
    _images.dispose();
    _pdf.removeListener(_onAssets);
    _pdf.dispose();
    _openNote.clear(widget.note.noteId);
    _anim.dispose();
    _tick.dispose();
    _eraserAt.dispose();
    _baseTick.dispose();
    _layerTimer?.cancel();
    _layerTick.dispose();
    _slotFocus.dispose();
    _canvasFocus.dispose();
    final te = _te;
    if (te != null) {
      te.ctl.removeListener(_teChanged);
      te.ctl.dispose();
      te.focus.dispose();
    }
    super.dispose();
  }

  /// The shape the drag makes (`shape.fromDrag`); the ratio is locked by the
  /// toolbar toggle or a second finger down.
  Map<String, dynamic>? _dragShape() {
    if (!_shaping || _points.length < 2) return null;
    final lock = _mode == _Mode.pen ? _touches.isNotEmpty : _touches.length > 1;
    final s = shapeFromDrag(_shapeKind, _points.first, _points.last, lock);
    return isKnownShape(s) ? s : null; // a straight drag has no area
  }

  // [pen] is the pen of the stroke: the shape tool's own pen for a dragged
  // shape, else the current slot (a held, recognized shape keeps its pen).
  Map<String, dynamic> _stroke(List<List<num>> points, [Map? shape, Pen? pen]) {
    pen ??= _pen;
    return {
      // One id per stroke: the live frames and the saved stroke share the
      // pencil stamp seed, so nothing is redrawn differently at pen up.
      'id': _liveId ??= newId(),
      'type': 'stroke',
      'tool': pen.tool,
      'color': pen.color,
      'width': round2(pen.width),
      // A straightened line or a shape has the tool's width, no pressure.
      'usePressure': pen.usePressure && !_straight && !_line && shape == null,
      if (pen.brush != null) 'brush': copyJsonValue(pen.brush),
      if (shape != null) 'shape': shape,
      'points': shape == null ? points : shapeCorners(shape)!,
    };
  }

  // While erasing nothing is drawn live: the struck strokes show translucent
  // (see [_erasePreview]) and go away on up.
  Map<String, dynamic>? _live() => _pointer == null || _erasing || _sd != null
      ? null
      : _shaping
      ? _shapeLive()
      : _heldShape != null
      ? (_stroke(const [], _heldShape)
          ..['width'] = _flash ? _pen.width * 1.8 : _pen.width)
      : _stroke(_shownPoints());

  Map<String, dynamic>? _shapeLive() {
    final s = _dragShape();
    return s == null ? null : _stroke(const [], s, ref.read(shapePenProvider));
  }

  // Memo of the last preview, keyed on (point count, first point, page, mode):
  // a repaint without a new pointer point reuses it.
  Object? _epFirst, _epPage;
  int _epLen = -1;
  bool? _epPartial;
  ({List<Object?> elements, Set<String> fade, double alpha})? _epMemo;

  ({List<Object?> elements, Set<String> fade, double alpha})? _erasePreview(
    Map<String, dynamic> page,
  ) {
    if (_pointer == null || !_erasing || _points.isEmpty) return null;
    final partial = ref.read(eraserSettingsProvider).mode == EraserMode.partial;
    if (_epMemo != null &&
        _epLen == _points.length &&
        identical(_epFirst, _points.first) &&
        identical(_epPage, page) &&
        _epPartial == partial) {
      return _epMemo;
    }
    final els = page['elements'] as List;
    final path = [for (final p in _points) (p[0].toDouble(), p[1].toDouble())];
    final r = ref.read(eraserWidthProvider) / 2;
    final ({List<Object?> elements, Set<String> fade}) t;
    if (_inSticky != null) {
      final s = els
          .where((e) => (e as Map)['id'] == _inSticky && isValidSticky(e))
          .firstOrNull;
      if (s == null) return null;
      t = eraseTargets((s as Map)['elements'] as List, path, r, partial);
    } else {
      final runs = outsideRuns(path, _stickyRects(els));
      t = runs.isEmpty
          ? (elements: List<Object?>.of(els), fade: <String>{})
          : eraseTargets(
              els,
              runs.first,
              r,
              partial,
              skip: hiddenLayerIds(page),
              also: runs.sublist(1),
            );
    }
    _epLen = _points.length;
    _epFirst = _points.first;
    _epPage = page;
    _epPartial = partial;
    return _epMemo = (
      elements: t.elements,
      fade: t.fade,
      alpha: KkjLight.componentsEraserPreviewOpacity,
    );
  }

  double _pressure(PointerEvent e) {
    if (e.kind != PointerDeviceKind.stylus) return 0.5;
    final range = e.pressureMax - e.pressureMin;
    if (!(range > 0)) return 0.5;
    return ((e.pressure - e.pressureMin) / range).clamp(0.0, 1.0);
  }

  /// `[x, y, pressure, t]`, plus `tilt` and `azimuth` (spec/brush.md) when a
  /// stylus reports a lean. Android orientation is clockwise from "up"; the
  /// spec's azimuth is clockwise from +x, so it is shifted by 90 degrees.
  /// A stylus that reads tilt 0 for one event (always on release) keeps the
  /// last point's tilt: a 4-long point among 6-long ones would stop the
  /// smoothing there (`smoothPoints`) and the line end would change at pen up.
  List<num> _point(PointerEvent e, Offset page, [double? pressure]) {
    // A saved stroke is rounded to 0.01 (`roundStroke`): round at capture, so
    // the live line is built from the very points that are saved.
    final List<num> p = [
      for (final n in _pointRaw(e, page, pressure)) round2(n.toDouble()),
    ];
    final prev = _points.isEmpty ? null : _points.last;
    if (p.length == 4 && prev != null && prev.length == 6) {
      p.addAll(prev.sublist(4));
    }
    return p;
  }

  List<num> _pointRaw(PointerEvent e, Offset page, [double? pressure]) => [
    page.dx,
    page.dy,
    pressure ?? _pressure(e),
    (e.timeStamp - _t0).inMilliseconds,
    if (e.kind == PointerDeviceKind.stylus && e.tilt > 0) ...[
      (e.tilt * 180 / math.pi).clamp(0.0, 90.0),
      (e.orientation * 180 / math.pi - 90 + 360) % 360,
    ],
  ];

  double get _pageW => _geometry().w;
  double get _pageH => _geometry().h;
  // Room under the page for the toolbar: only when the bar can sit over the
  // bottom (docked top, in the flow, or low on the screen).
  double _extra = _toolbarHeight + KkjTokens.spacing3;
  double get _extraBottom => _extra;

  double _extraFor(ToolbarPos pos, Size win, EdgeInsets pad) {
    final low = switch (pos.dock) {
      ToolbarDock.top || ToolbarDock.bottom => true,
      ToolbarDock.left || ToolbarDock.right => false,
      ToolbarDock.float => _barRect(pos, win, pad).center.dy > win.height / 2,
    };
    return low ? _toolbarHeight + KkjTokens.spacing3 : KkjTokens.spacing3;
  }

  // A canvas never zooms out past its whole-canvas fit.
  double get _minZoom => _isCanvas
      ? PageViewport.fit(_size, _pageW, _pageH, _padding).scale
      : PageViewport.zoomMin;

  PageViewport _clamp(PageViewport v) {
    if (v.scale < _minZoom) v = PageViewport(_minZoom, v.offset);
    return v.clamped(
      _size,
      _pageW,
      _pageH,
      _padding,
      extraBottom: _extraBottom,
    );
  }

  // Outside vertical a fit keeps the page on screen (vertical goes to the top).
  int? get _keepPage => _laidMode.isVertical ? null : _activeIndex();

  /// The mode's default fit: page width for vertical, the whole document
  /// height otherwise.
  double get _fitScale =>
      _isCanvas ? _minZoom : _fitScaleFor(_group(_activeIndex()));

  /// Page [i] with its book partner in two-page mode (they sit 4 apart).
  Rect _group(int i) {
    final rects = _geometry().rects;
    if (rects.isEmpty) return Rect.zero;
    var g = rects[i];
    if (_laidMode.pages == 2) {
      for (final r in rects) {
        if (r != rects[i] &&
            (r.left - g.right).abs() <= spineGap + 0.01 &&
            (r.top < g.bottom && r.bottom > g.top)) {
          g = g.expandToInclude(r);
        } else if (r != rects[i] &&
            (g.left - r.right).abs() <= spineGap + 0.01 &&
            (r.top < g.bottom && r.bottom > g.top)) {
          g = g.expandToInclude(r);
        }
      }
    }
    return g;
  }

  // Document height fits the padded view; a lone group is capped to fit the
  // width too, so a landscape page is not cropped.
  double _fitScaleFor(Rect g) {
    if (_laidMode.isVertical) {
      return (_size.width - _padding.horizontal) / _pageW;
    }
    final byH = (_size.height - _padding.vertical) / _pageH;
    final byW = g.width <= 0
        ? byH
        : (_size.width - _padding.horizontal) / g.width;
    return (byH < byW ? byH : byW).clamp(
      PageViewport.zoomMin,
      PageViewport.zoomMax,
    );
  }

  /// [anchor] is the page to keep in view (default: the one on screen for a
  /// page fit, the first otherwise).
  PageViewport _laidOut(_Fit f, [int? anchor]) {
    if (_isCanvas) f = _Fit.page;
    final rects = _geometry().rects;
    if (rects.isEmpty) return _vp ?? PageViewport(1, _padding.topLeft);
    final i = (anchor ?? (f == _Fit.page ? _activeIndex() : 0)).clamp(
      0,
      rects.length - 1,
    );
    final r = rects[i];
    switch (f) {
      case _Fit.page:
        // The page on screen (the only one of a one-page note), whole.
        final v = PageViewport.fit(_size, r.width, r.height, _padding);
        final at = PageViewport(v.scale, v.offset - r.topLeft * v.scale);
        return _clamp(
          at.zoomAbout(
            at.offset + r.topLeft * at.scale,
            at.scale,
            min: _minZoom,
          ),
        );
      case _Fit.width:
      case _Fit.free:
        if (_laidMode.isVertical) {
          final v = PageViewport.fitWidth(_size, _pageW, _pageH, _padding);
          // The anchor page's top meets the top of the padded area.
          return _clamp(
            PageViewport(
              v.scale,
              Offset(v.offset.dx, _padding.top - r.top * v.scale),
            ),
          );
        }
        final g = _group(i);
        final s = _fitScaleFor(g);
        final mid = Offset(
          _size.width / 2,
          _padding.top + (_size.height - _padding.vertical) / 2,
        );
        return _clamp(PageViewport(s, mid - g.center * s));
    }
  }

  /// Width fit asked by the user: vertical keeps the document point at the
  /// vertical middle of the view; other layouts keep the page on screen.
  PageViewport _fitWidthHere() {
    final to = _laidOut(_Fit.width, _keepPage);
    final v = _vp;
    if (v == null || _isCanvas || !_laidMode.isVertical) return to;
    final mid = _size.height / 2;
    final y = (mid - v.offset.dy) / v.scale;
    return _clamp(
      PageViewport(to.scale, Offset(to.offset.dx, mid - y * to.scale)),
    );
  }

  void _flashZoom(double scale) {
    _zoomBadge.value = (scale * 100).round();
    _zoomBadgeTimer?.cancel();
    _zoomBadgeTimer = Timer(const Duration(milliseconds: 1200), () {
      _zoomBadge.value = null;
    });
  }

  void _setView(PageViewport v, _Fit fit) => setState(() {
    _vp = v;
    _fit = fit;
  });

  void _animate() {
    final from = _from, to = _to;
    if (from == null || to == null) return;
    final t = Curves.easeOut.transform(_anim.value);
    setState(() {
      _vp = PageViewport(
        lerpDouble(from.scale, to.scale, t)!,
        Offset.lerp(from.offset, to.offset, t)!,
      );
      final rf = _rotFrom;
      if (rf != null) _viewRot = rf * (1 - t);
      // A finished unrotate is over: a later stop must not zero a new twist.
      if (_anim.value >= 1) _rotFrom = null;
    });
  }

  /// Moves the view to [to]; at once when the system asks for no animation.
  void _goTo(PageViewport to, _Fit fit, {int ms = 180, bool unrotate = false}) {
    // Not under a stroke or a pinch.
    if (_pointer != null || _mode == _Mode.gesture) return;
    final from = _vp;
    if (from != null && from.scale != to.scale) _flashZoom(to.scale);
    _stopAnim();
    _rotFrom = null;
    if (from == null || MediaQuery.disableAnimationsOf(context)) {
      if (unrotate) _viewRot = 0;
      _setView(to, fit);
      return;
    }
    if (unrotate && _viewRot != 0) _rotFrom = _viewRot;
    _fit = fit;
    _from = from;
    _to = to;
    _anim.duration = Duration(milliseconds: ms);
    _anim.forward(from: 0);
  }

  bool get _isTurn => _laidMode.pagination == PageViewPagination.turn;

  /// Unit boxes along the direction axis, in the scrolled space at [scale]
  /// (the view's padded area starts at 0 when the offset is 0).
  List<({double start, double size})> _turnUnits(double scale) {
    final v = _laidMode.isVertical;
    return [
      for (final u in layoutPages([
        for (final p in _pages)
          Size((p['width'] as num).toDouble(), (p['height'] as num).toDouble()),
      ], _laidMode).units)
        (
          start: (v ? u.box.top : u.box.left) * scale,
          size: (v ? u.box.height : u.box.width) * scale,
        ),
    ];
  }

  double get _turnLen => _laidMode.isVertical
      ? _size.height - _padding.vertical
      : _size.width - _padding.horizontal;

  double _turnOffsetOf(PageViewport v) => _laidMode.isVertical
      ? _padding.top - v.offset.dy
      : _padding.left - v.offset.dx;

  void _turnGo(PageViewport v, double offset) {
    final o = _laidMode.isVertical
        ? Offset(v.offset.dx, _padding.top - offset)
        : Offset(_padding.left - offset, v.offset.dy);
    _goTo(_clamp(PageViewport(v.scale, o)), _Fit.free, ms: 250);
  }

  void _turnBegin() {
    if (_turned || !_isTurn || _vp == null) return;
    _turned = true;
    _turnVel = 0;
    _turnT = Duration.zero;
    final us = _turnUnits(_vp!.scale);
    _turnFrom = us.isEmpty ? 0 : nearestUnit(us, _turnLen, _turnOffsetOf(_vp!));
  }

  /// A finger let go of a moved view: settle on a unit.
  void _turnSettle() {
    if (!_turned) return;
    _turned = false;
    final vp = _vp;
    if (vp == null || !_isTurn) return;
    final us = _turnUnits(vp.scale);
    if (us.isEmpty) return;
    final fresh = _upT - _turnT < const Duration(milliseconds: 100);
    final r = pageSnap(
      us,
      _turnLen,
      _turnOffsetOf(vp),
      fresh ? _turnVel : 0,
      _turnFrom.clamp(0, us.length - 1),
    );
    _turnGo(vp, r.offset);
  }

  /// The edge buttons: one unit on; a press during a slide counts from the
  /// unit being slid to.
  void _turnBy(int d) {
    final vp = (_anim.isAnimating ? _to : null) ?? _vp;
    if (vp == null || _pointer != null) return;
    final us = _turnUnits(vp.scale);
    if (us.isEmpty) return;
    final cur = nearestUnit(us, _turnLen, _turnOffsetOf(vp));
    final t = (cur + d).clamp(0, us.length - 1);
    if (t == cur) return;
    _turnGo(vp, turnOffset(us, _turnLen, t, cur, _turnOffsetOf(vp)));
  }

  Widget _turnButton(AppLocalizations l10n, int d) {
    final v = _laidMode.isVertical;
    final next = d > 0;
    return Positioned(
      top: v ? (next ? null : _padding.top) : 0,
      bottom: v ? (next ? 0 : null) : 0,
      left: v ? 0 : (next ? null : 0),
      right: v ? 0 : (next ? 0 : null),
      child: v
          ? Align(
              alignment: Alignment.topCenter,
              heightFactor: 1,
              child: _turnIcon(l10n, d),
            )
          : Center(child: _turnIcon(l10n, d)),
    );
  }

  Widget _turnIcon(AppLocalizations l10n, int d) => IconButton(
    tooltip: d > 0 ? l10n.pageNext : l10n.pagePrev,
    constraints: const BoxConstraints(
      minWidth: KkjTokens.spacingHitMinAndroid,
      minHeight: KkjTokens.spacingHitMinAndroid,
    ),
    icon: Icon(
      _laidMode.isVertical
          ? (d > 0 ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up)
          : (d > 0 ? Icons.chevron_right : Icons.chevron_left),
    ),
    onPressed: () => _turnBy(d),
  );

  /// Ends a running zoom animation at its target.
  /// Stop a running view move; an unrotate that was cut short finishes at 0.
  void _stopAnim() {
    _anim.stop();
    if (_rotFrom != null) {
      _viewRot = 0;
      _rotFrom = null;
    }
  }

  void _snap() {
    if (!_anim.isAnimating) return;
    _anim.stop();
    setState(() {
      _vp = _to ?? _vp;
      if (_rotFrom != null) _viewRot = 0;
    });
  }

  void _zoomBy(double factor) {
    // Steps build on where a running animation is headed.
    final vp = _anim.isAnimating ? _to : _vp;
    if (vp == null || _page == null) return;
    final s = zoomSnap(vp.scale * factor, _fitScale);
    _goTo(
      _clamp(vp.zoomAbout(_size.center(Offset.zero), s, min: _minZoom)),
      _Fit.free,
    );
  }

  void _down(PointerDownEvent e) {
    if (_leaving || _vp == null || _page == null) return;
    _dragCancel();
    if (_pointer != null && e.pointer != _pointer) _holdCancel();
    if (e.kind == PointerDeviceKind.touch && _palmTouch(e)) return;
    if (kThreeFingerSwipe) {
      if (e.kind == PointerDeviceKind.touch) {
        if (_three.down(
          e.pointer,
          e.localPosition,
          e.timeStamp,
          _threeCounts(),
        )) {
          _threeArmed();
        }
        if (_three._dead) _gvCancel(); // a 4th finger ends the gesture
      } else {
        _gvCancel();
        _three.kill(); // a stylus or mouse is not a three-finger swipe
      }
    }
    _snap();
    if (_consumedByText(e)) return;
    // A press on a tape may become its toggle (not in select or eraser mode,
    // and not from the eraser end of a stylus or an ignored pointer kind).
    final tid =
        _tool == _Tool.lasso ||
            _tool == _Tool.eraser ||
            _tool == _Tool.laser ||
            _tool == _Tool.sticky ||
            !(e.kind == PointerDeviceKind.touch ||
                e.kind == PointerDeviceKind.stylus ||
                e.kind == PointerDeviceKind.mouse)
        ? null
        : _tapeUnder(e.localPosition);
    _tapeTap =
        tid == null ||
            (e.kind == PointerDeviceKind.touch && _touches.isNotEmpty)
        ? null
        : (pointer: e.pointer, id: tid, at: e.localPosition, t: e.timeStamp);
    // A finger or the left button on a link may follow it; the stylus draws.
    // A second finger drops it.
    final link =
        (e.kind == PointerDeviceKind.touch && _touches.isEmpty) ||
            (e.kind == PointerDeviceKind.mouse &&
                e.buttons == kPrimaryMouseButton)
        ? _linkUnder(e.localPosition)
        : null;
    _linkTap = link == null
        ? null
        : (pointer: e.pointer, link: link, at: e.localPosition, t: e.timeStamp);
    switch (e.kind) {
      case PointerDeviceKind.touch:
        _touchDown(e);
      case PointerDeviceKind.stylus || PointerDeviceKind.mouse:
        _penDown(e);
      case PointerDeviceKind.invertedStylus
          when _tool == _Tool.pen ||
              _tool == _Tool.eraser ||
              _tool == _Tool.fill:
        _penDown(e);
      default:
        break; // trackpad, unknown, eraser end with lasso or text: no input
    }
  }

  /// Text editing owns a press first: outside the box a press only confirms
  /// the box. Editing an existing box is a tap with the text tool.
  bool _consumedByText(PointerDownEvent e) {
    if (_te != null) {
      _commitText();
      if (_mode == _Mode.none) _mode = _Mode.ignored;
      return true;
    }
    _tapPointer = _touches.isEmpty && _pointer == null ? e.pointer : -1;
    if (_touches.isEmpty && _pointer == null) {
      _dtFingers = _dtFirst == null ? 0 : _dtFingers;
    }
    _tapAt = e.localPosition;
    _tapTime = e.timeStamp;
    return false;
  }

  void _touchDown(PointerDownEvent e) {
    _touches[e.pointer] = e.localPosition;
    _dtFingers = math.max(_dtFingers, _touches.length);
    switch (_mode) {
      case _Mode.none:
        // A new finger while others are still down is never input.
        if (_touches.length > 1) {
          _mode = _Mode.ignored;
          return;
        }
        _firstId = e.pointer;
        _firstDown = e.timeStamp;
        final p = _vp!.toPage(e.localPosition);
        final at = _pageAt(p);
        // A finger works a sticky's handles in pen only mode too.
        if (_beginSticky(e, p)) {
          _mode = _Mode.touchStroke;
          return;
        }
        if (_beginXform(e)) {
          _mode = _Mode.ignored;
          setState(() {});
          return;
        }
        // Pen only: a finger just pans, except for a text-tool tap.
        final penOnly = _penOnly;
        if ((!penOnly ||
                _tool == _Tool.text ||
                _tool == _Tool.fill ||
                _tool == _Tool.pick ||
                _tool == _Tool.laser ||
                _tool == _Tool.sticky) &&
            // The laser points outside the pages too.
            (at >= 0 || _tool == _Tool.laser)) {
          _mode = _Mode.touchStroke;
          _begin(e, p, at);
        } else {
          if (!penOnly && _tool == _Tool.lasso) _clearSelection();
          if (penOnly && _tool == _Tool.lasso && at >= 0) {
            _startLongPress(
              e.pointer,
              e.localPosition,
              _pages[at]['id'] as String,
              p,
            );
          }
          _mode = _Mode
              .touchIdle; // pen mode or off page: a finger only moves the view
        }
      case _Mode.touchIdle:
        // Nothing is being drawn, so a second finger starts the gesture
        // whenever it lands.
        if (_touches.length == 2) _startGesture(_firstId, e.pointer);
      case _Mode.touchStroke:
        // Pen only: the pointing finger is not ink, so a second finger pans
        // or pinches whenever it lands, as without the laser.
        if (_touches.length == 2 &&
            (e.timeStamp - _firstDown <= _secondFinger ||
                (_penOnly && _laser.pointer != null))) {
          _discardStroke();
          if (_pick != null) {
            _pick = null;
            _pickBack();
          }
          _startGesture(_firstId, e.pointer);
        } // later fingers are ignored; the stroke goes on
      case _Mode.ignored
          when _xf?.kind == _XKind.move &&
              _touches.length == 2 &&
              _tool == _Tool.lasso &&
              _canEditSel &&
              !_loneSticky():
        _startSelPinch(e.pointer);
      case _Mode.gesture || _Mode.ignored || _Mode.pen:
        break;
    }
  }

  void _hover(PointerHoverEvent e) {
    _noteStylus(e);
    _eraserAt.value = _tool == _Tool.eraser && _pointer == null
        ? (_isCanvas ? _mapEv(e) : e).localPosition
        : null;
  }

  // ---- pen only, palm, gesture exclusion (Story 5.8) ---------------------

  // The latest stylus event (hover, press, move, lift) and where it was.
  Duration? _penNow;
  Offset? _penPos;
  bool _penIsStylus = false;
  static const _penNear = Duration(milliseconds: 500);

  /// Pen only: on, or auto once a stylus was seen on this device.
  bool get _penOnly => switch (ref.read(penOnlyProvider)) {
    PenOnlyMode.on => true,
    PenOnlyMode.off => false,
    PenOnlyMode.auto => _stylusSeen || ref.read(stylusSeenProvider),
  };

  void _noteStylus(PointerEvent e) {
    if (e.kind != PointerDeviceKind.stylus &&
        e.kind != PointerDeviceKind.invertedStylus) {
      return;
    }
    _penNow = e.timeStamp;
    _stylusSeen = true;
    ref.read(stylusSeenProvider.notifier).mark(); // device fact, once
    _penPos = e.position;
    _updateExclusion();
  }

  /// A touch that is not input: the pen is down or was just near, the contact
  /// is wide, or the engine did not call it a finger.
  bool _palmTouch(PointerDownEvent e) {
    final pn = _penNow;
    return (_mode == _Mode.pen && _penIsStylus) ||
        (pn != null &&
            e.timeStamp >= pn && // an older stamp is a different clock
            e.timeStamp - pn <= _penNear) ||
        e.radiusMajor > 40; // shortcut: dp threshold, tune on a device
  }

  // Where the strip around the pen was centered (null: no strip).
  Offset? _exAt;
  Timer? _exTimer;
  final _toolbarKey = GlobalKey();

  void _updateExclusion() {
    final p = _penPos;
    if (p == null || !mounted) return;
    if (p.dx > 32) {
      if (_exAt != null) {
        _exAt = null;
        _pushExclusion();
      }
      return;
    }
    _exTimer?.cancel();
    _exTimer = Timer(_penNear, () {
      _exAt = null;
      _pushExclusion();
    });
    final at = _exAt;
    if (at != null && (p - at).distance < 24) return;
    _exAt = p;
    _pushExclusion();
  }

  /// The left-edge strip around the pen plus the toolbar when it sits there.
  List<Rect> _exclusionRects() {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final h = MediaQuery.sizeOf(context).height * dpr;
    final at = _exAt;
    final tb = _toolbarKey.currentContext?.findRenderObject();
    final bar = tb is RenderBox && tb.attached
        ? tb.localToGlobal(Offset.zero) & tb.size
        : null;
    return [
      if (at != null)
        Rect.fromLTRB(
          0,
          math.max(0, (at.dy - 100) * dpr),
          32 * dpr,
          math.min(h, (at.dy + 100) * dpr),
        ),
      // Android honors at most 200 dp of exclusion per edge: a tall bar is
      // clipped to 200 dp around its middle.
      if (bar != null && bar.left <= 32)
        Rect.fromLTRB(
          bar.left * dpr,
          math.max(bar.top, bar.center.dy - 100) * dpr,
          bar.right * dpr,
          math.min(bar.bottom, bar.center.dy + 100) * dpr,
        ),
    ];
  }

  void _pushExclusion() => unawaited(setGestureExclusion(_exclusionRects()));

  // ---- toolbar position (Story 5.9) --------------------------------------

  static const _rowH = _toolbarHeight;
  static const _slotCell = PenToolbar.slotAlong;
  final _handleKey = GlobalKey();
  EdgeInsets _safe = EdgeInsets.zero;
  Size? _lastWin;
  Rect? _exBar;
  bool _exShown = true;

  // While the handle is dragged: the bar center, the grab offset and the
  // outline it would dock at.
  Offset? _dragCenter;
  Offset _dragGrab = Offset.zero;
  ToolbarDock? _dragNear;

  bool _topFits(Size win, EdgeInsets pad) => topFits(
    win.width - pad.horizontal - 2 * KkjTokens.spacing3,
    PenToolbar.fixedWidth -
        _hiddenAlong +
        (_isSplit ? SplitControls.along(_splitColors) : 0) +
        _slotCell,
  );

  bool get _toolsPopup =>
      toolAreaOf(ref.read(toolbarOptionsProvider)) == 'popup';

  /// The length the tools that are off (or folded behind the one popup button)
  /// take away from the bar.
  double get _hiddenAlong {
    var gone = otherTools.where(_isOff).length;
    if (_toolsPopup && gone < otherTools.length) gone = otherTools.length - 1;
    return gone * PenToolbar.buttonAlong;
  }

  /// A vertical bar stays under the back button and the more menu.
  EdgeInsets _vIn(EdgeInsets pad) =>
      pad.copyWith(top: pad.top + _rowH + KkjTokens.spacing3);

  int get _splitColors {
    final state = ref.read(splitPensProvider);
    final family = paletteFamily(_pen.tool);
    return ((state['colors'] as Map)[family] as List).length;
  }

  /// Room along the bar for the pen list and, when split, its controls.
  double _barRoom(bool vertical, Size win, EdgeInsets pad, bool inRow) {
    const gap = KkjTokens.spacing3;
    return vertical
        ? win.height -
              _vIn(pad).vertical -
              2 * gap -
              PenToolbar.fixedHeight +
              _hiddenAlong
        : win.width -
              pad.horizontal -
              2 * gap -
              PenToolbar.fixedWidth +
              _hiddenAlong -
              (inRow ? 192 : 0);
  }

  /// Kept for the split pen list, so the scroll arrows never cover its only pen.
  double _splitPensMin(bool vertical) =>
      math.min(_toolSlots.visible.length, 3) *
      (vertical ? _toolbarHeight : _slotCell);

  /// The split controls' length: all of it, or what the pens leave (scrolls).
  double _splitExtent(bool vertical, Size win, EdgeInsets pad, bool inRow) {
    final room = _barRoom(vertical, win, pad, inRow) - _splitPensMin(vertical);
    return math.min(
      SplitControls.along(_splitColors),
      math.max(room, PenToolbar.buttonAlong),
    );
  }

  /// Most the slot list may take along the bar.
  double _maxSlots(bool vertical, Size win, EdgeInsets pad, bool inRow) {
    var room = _barRoom(vertical, win, pad, inRow);
    if (_isSplit) {
      room = math.max(
        room - _splitExtent(vertical, win, pad, inRow),
        _splitPensMin(vertical),
      );
    }
    // The "tools shown at once" setting; a smaller window wins.
    return math.min(
      room,
      ref.read(visibleToolsProvider) * (vertical ? _toolbarHeight : _slotCell),
    );
  }

  Size _barSize(bool vertical, Size win, EdgeInsets pad, {bool inRow = false}) {
    final n = _toolSlots.visible.length;
    final item = vertical ? _toolbarHeight : _slotCell;
    final len = math.min(
      n * item,
      math.max(_maxSlots(vertical, win, pad, inRow), item),
    );
    final more = _isSplit ? _splitExtent(vertical, win, pad, inRow) : 0.0;
    return vertical
        ? Size(
            PenToolbar.verticalWidth,
            PenToolbar.fixedHeight - _hiddenAlong + more + len,
          )
        : Size(
            PenToolbar.fixedWidth - _hiddenAlong + more + len,
            _toolbarHeight,
          );
  }

  /// Where the bar sits: docked at an edge, or floating (kept on screen).
  Rect _barRect(ToolbarPos pos, Size win, EdgeInsets pad) {
    const gap = KkjTokens.spacing3;
    final top = pos.dock == ToolbarDock.top;
    final inRow = top && _topFits(win, pad);
    final size = _barSize(pos.vertical, win, pad, inRow: inRow);
    if (!top) {
      return Rect.fromCenter(
        center: centerOf(pos, size, win, pos.vertical ? _vIn(pad) : pad),
        width: size.width,
        height: size.height,
      );
    }
    // Centered; in the top row between the back button and the menu.
    final minL = pad.left + gap + (inRow ? 48 : 0);
    final maxL = math.max(
      minL,
      win.width - pad.right - gap - (inRow ? 144 : 0) - size.width,
    );
    final left = ((pad.left + win.width - pad.right - size.width) / 2).clamp(
      minL,
      maxL,
    );
    return Rect.fromLTWH(
      left.toDouble(),
      pad.top + gap + (inRow ? 0 : _rowH),
      size.width,
      size.height,
    );
  }

  /// After a layout: a floating bar the screen change pushed back re-docks
  /// when it is near an outline; the back-gesture strip follows the bar.
  void _afterBarChange(
    ToolbarPos pos,
    Size win,
    EdgeInsets pad,
    Rect bar,
    bool visible,
  ) {
    // The toolbar subtree is gone (keyboard) or input started: no end event
    // will come, so the drag is dropped here.
    if (_dragCenter != null &&
        (!visible || _te != null || _pointer != null || _mode != _Mode.none)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _dragCancel();
      });
    }
    // Only a real turn (portrait <-> landscape) may re-dock and save; other
    // size changes (keyboard, split screen) just clamp for display.
    final last = _lastWin;
    final turned =
        last != null && (last.width > last.height) != (win.width > win.height);
    _lastWin = win;
    if (turned && pos.dock == ToolbarDock.float && _dragCenter == null) {
      final raw = Offset(pos.x * win.width, pos.y * win.height);
      if (bar.center != raw) {
        final near = _nearest(bar.center);
        if (near != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _dock(near);
          });
        }
      }
    }
    if (bar != _exBar || visible != _exShown) {
      _exBar = bar;
      _exShown = visible;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pushExclusion();
      });
    }
  }

  ToolbarDock? _nearest(Offset c) {
    final inRow = _topFits(_size, _safe);
    return dockAtPointer(
      c,
      _barSize(false, _size, _safe, inRow: inRow),
      _size,
      _safe,
      vertical: _barSize(true, _size, _safe),
      verticalInset: _vIn(_safe),
    );
  }

  void _dragStart(Offset g) {
    if (_leaving || _pointer != null || _mode != _Mode.none || _te != null) {
      return;
    }
    final r = _barRect(ref.read(toolbarPosProvider), _size, _safe);
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _dragCenter = r.center;
      _dragGrab = g - r.center;
      _dragNear = _nearest(g);
    });
  }

  void _dragMove(Offset g) {
    if (_dragCenter == null) return;
    final c = g - _dragGrab;
    setState(() {
      _dragCenter = c;
      _dragNear = _nearest(g);
    });
  }

  void _dragEnd(Offset g) {
    if (_dragCenter == null) return;
    final c = g - _dragGrab;
    final pos = ref.read(toolbarPosProvider);
    final near = _nearest(g);
    ToolbarPos next;
    if (near != null) {
      next = pos.applyDock(near);
    } else {
      final size = _barSize(pos.vertical, _size, _safe);
      final r = ratioOf(
        clampCenter(c, size, _size, pos.vertical ? _vIn(_safe) : _safe),
        _size,
      );
      next = ToolbarPos.floating(r.dx, r.dy, vertical: pos.vertical);
    }
    setState(() {
      _dragCenter = null;
      _dragNear = null;
    });
    ref.read(toolbarPosProvider.notifier).set(next);
  }

  /// Back to where it was; nothing is stored.
  void _dragCancel() {
    if (_dragCenter == null) return;
    setState(() {
      _dragCenter = null;
      _dragNear = null;
    });
  }

  String _dockName(AppLocalizations l, ToolbarDock d) => switch (d) {
    ToolbarDock.top || ToolbarDock.float => l.dockTop,
    ToolbarDock.left => l.dockLeft,
    ToolbarDock.right => l.dockRight,
    ToolbarDock.bottom => l.dockBottom,
  };

  void _dock(ToolbarDock d) {
    ref
        .read(toolbarPosProvider.notifier)
        .set(ref.read(toolbarPosProvider).applyDock(d));
  }

  /// The position bubble on the handle: top / right / bottom / left icons.
  Future<void> _positionMenu() async {
    if (_dragCenter != null) return;
    final l10n = AppLocalizations.of(context);
    final at = ref.read(toolbarPosProvider).dock;
    final dock = await showDialog<ToolbarDock>(
      context: context,
      useSafeArea: false, // the bubble is placed in window coordinates
      builder: (_) =>
          DockDialog(current: at, anchor: () => _toolAnchor(_handleKey)),
    );
    if (dock == null || !mounted || dock == at) return;
    _dock(dock);
    _announce(l10n.toolbarDocked(_dockName(l10n, dock)), polite: true);
  }

  // ---- keyboard (Story 5.8) ----------------------------------------------

  final _lastSlot = <String, int>{};

  void _pickSlot(int i) {
    _selectPen(i);
    _lastSlot[_pens[i].tool] = i;
  }

  // ---- tool visibility (spec/tool-visibility.md) --------------------------

  bool _isOff(String id) => isToolOff(ref.read(toolsOffProvider), id);

  /// The shown slots and the one to select, as indexes of the whole list.
  ({List<int> visible, int? selected, String? add}) get _toolSlots => toolSlots(
    [for (final p in _pens) p.tool],
    ref.read(toolsOffProvider),
    _penIndex,
  );

  // The off list the tool mode was last checked against. Only a change drops
  // the mode: a paste may select with the lasso while it is off.
  List<String>? _offSeen;

  /// After a frame: leave a mode that was turned off, and never keep a hidden
  /// slot selected.
  void _fitTools() {
    final off = ref.read(toolsOffProvider);
    final changed = !identical(off, _offSeen);
    _offSeen = off;
    final drop = changed && _tool != _Tool.pen && _isOff(_tool.name);
    if (!drop && _toolSlots.selected == _penIndex) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (drop) _setTool(_Tool.pen);
      final now = _toolSlots;
      if (now.add case final kind?) {
        if (!_isSplit) {
          _slots.addDefault(kind);
        } else {
          // A full list refuses addPen: the current pen changes kind instead.
          _splitPens.apply({
            'type': _pens.length < maxSplitPens ? 'addPen' : 'setKind',
            'tool': kind,
          });
        }
      } else {
        _selectPen(now.selected!);
      }
    });
  }

  int? _lastOf(String tool) {
    if (_isOff(tool)) return null;
    final slots = _pens;
    final l = _lastSlot[tool];
    if (l != null && l < slots.length && slots[l].tool == tool) return l;
    final first = slots.indexWhere((p) => p.tool == tool);
    return first < 0 ? null : first;
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    const ignored = KeyEventResult.ignored;
    if (_dragCenter != null && e.logicalKey == LogicalKeyboardKey.escape) {
      if (e is KeyDownEvent) _dragCancel();
      return KeyEventResult.handled;
    }
    if (e is KeyUpEvent || _te != null || _pointer != null || _leaving) {
      return ignored;
    }
    final kb = HardwareKeyboard.instance;
    if (kb.isAltPressed) return ignored;
    final k = e.logicalKey;
    final mod = kb.isControlPressed || kb.isMetaPressed;
    const step = 40.0; // web ARROW_STEP
    final arrow = {
      LogicalKeyboardKey.arrowLeft: const Offset(step, 0),
      LogicalKeyboardKey.arrowRight: const Offset(-step, 0),
      LogicalKeyboardKey.arrowUp: const Offset(0, step),
      LogicalKeyboardKey.arrowDown: const Offset(0, -step),
    }[k];
    if (arrow != null) {
      // Toolbar buttons keep the arrows for focus traversal.
      if (node != _canvasFocus) return ignored;
      if (mod || kb.isShiftPressed) return ignored;
      _snap();
      _panBy(arrow);
      return KeyEventResult.handled;
    }
    if (e is! KeyDownEvent) return ignored; // no auto-repeat
    if (mod) {
      if (k == LogicalKeyboardKey.keyZ) {
        kb.isShiftPressed ? _redo() : _undo();
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.keyY &&
          kb.isControlPressed &&
          !kb.isShiftPressed) {
        _redo();
        return KeyEventResult.handled;
      }
      return ignored;
    }
    if (kb.isShiftPressed) return ignored;
    // By physical key, so other layouts (Hangul) work like the web's e.code.
    final c =
        {
          PhysicalKeyboardKey.keyP: 'p',
          PhysicalKeyboardKey.keyH: 'h',
          PhysicalKeyboardKey.keyL: 'l',
          PhysicalKeyboardKey.keyE: 'e',
          PhysicalKeyboardKey.keyT: 't',
          PhysicalKeyboardKey.digit1: '1',
          PhysicalKeyboardKey.digit2: '2',
          PhysicalKeyboardKey.digit3: '3',
          PhysicalKeyboardKey.digit4: '4',
          PhysicalKeyboardKey.digit5: '5',
          PhysicalKeyboardKey.digit6: '6',
          PhysicalKeyboardKey.digit7: '7',
          PhysicalKeyboardKey.digit8: '8',
          PhysicalKeyboardKey.digit9: '9',
        }[e.physicalKey] ??
        '';
    int? slot;
    if (c.length == 1 && '123456789'.contains(c)) {
      // 1-9 count the shown slots.
      final visible = _toolSlots.visible, n = int.parse(c) - 1;
      if (n >= visible.length) return ignored;
      slot = visible[n];
    } else if (c == 'p' || c == 'h') {
      slot = _lastOf(c == 'p' ? 'pen' : 'highlighter');
      if (slot == null) return ignored;
    }
    if (slot != null) {
      if (_readOnly) return ignored;
      _pickSlot(slot);
      _setTool(_Tool.pen);
      return KeyEventResult.handled;
    }
    switch (c) {
      case 'l' when !_isOff('lasso'):
        _setTool(_Tool.lasso);
      case 'e' when !_readOnly && !_isOff('eraser'):
        _setTool(_Tool.eraser);
      case 't' when !_readOnly && !_isOff('text'):
        _setTool(_Tool.text);
      default:
        return ignored;
    }
    return KeyEventResult.handled;
  }

  void _penDown(PointerDownEvent e) {
    _noteStylus(e);
    _penIsStylus =
        e.kind == PointerDeviceKind.stylus ||
        e.kind == PointerDeviceKind.invertedStylus;
    if (_mode == _Mode.pen) return;
    // A stylus or mouse takes over: touch stroke and gesture are dropped.
    // Fingers still down stay in [_touches], so they never turn into ink.
    _lpTimer?.cancel();
    _lpTimer = null;
    _lpPointer = -1;
    if (_spA >= 0) {
      _spA = -1; // the two-finger selection change is dropped unapplied
      _spB = -1;
      _tick.value++;
    }
    _discardStroke();
    _mode = _Mode.none;
    final p = _vp!.toPage(e.localPosition);
    if (_beginSticky(e, p)) {
      _mode = _Mode.pen;
      return;
    }
    if (_beginXform(e)) {
      _mode = _Mode.pen;
      setState(() {});
      return;
    }
    final at = _pageAt(p);
    if (at < 0 && _tool != _Tool.laser) {
      if (_tool == _Tool.lasso) _clearSelection(); // a tap in the margin
      return;
    }
    _mode = _Mode.pen;
    _begin(e, p, at);
  }

  void _begin(PointerDownEvent e, Offset doc, int index) {
    // Before the read-only and locked checks: pointing changes nothing.
    if (_tool == _Tool.laser) {
      _laser.down(
        e.pointer,
        index < 0 ? null : _pages[index]['id'] as String?,
        index < 0 ? Offset.zero : _geometry().rects[index].topLeft,
        doc,
        ref.read(laserSettingsProvider).mode,
      );
      return;
    }
    // A page with an unresolved conflict is read-only (Story 3.19): no
    // stroke; a finger may still pinch.
    final target = _pages[index];
    // Selecting (to copy) works on read-only and locked pages too.
    final select = _tool == _Tool.lasso || _tool == _Tool.pick;
    if (!select && _history.isLocked(target['id'] as String?)) {
      if (_linkTap?.pointer != e.pointer) _blocked();
      _mode = _mode == _Mode.touchStroke ? _Mode.touchIdle : _Mode.ignored;
      return;
    }
    // The note is being received or is read-only: no stroke (Stories 3.13,
    // 3.17).
    if (!select && (_receiving || _readOnly)) {
      _mode = _Mode.ignored;
      return;
    }
    if (_tool == _Tool.pick) {
      _pickBegin(e, doc, target['id'] as String);
      return;
    }
    // The pen button (or the eraser end) erases with the bucket too (spec/fill.md).
    final stylusErase =
        e.kind == PointerDeviceKind.invertedStylus ||
        (e.kind == PointerDeviceKind.stylus &&
            e.buttons & (kPrimaryStylusButton | kSecondaryStylusButton) != 0);
    // A press on a sticky's body writes into it (the band was taken before).
    final on = _tool == _Tool.lasso
        ? null
        : stickyUnder(
            target['elements'] as List,
            doc - _geometry().rects[index].topLeft,
          );
    if (_tool == _Tool.text ||
        _tool == _Tool.sticky ||
        (_tool == _Tool.fill && !stylusErase)) {
      // A tap on a blank spot makes a box or a sticky (or fills) when the
      // press ends. On a sticky only the text tool acts.
      if (on == null || _tool == _Tool.text) {
        _textTapSticky = on?['id'] as String?;
        _textTap = (
          pointer: e.pointer,
          pageId: target['id'] as String,
          page: doc,
        );
      }
      if (_mode == _Mode.touchStroke) _mode = _Mode.touchIdle;
      return;
    }
    _pointer = e.pointer;
    _strokePageId = target['id'] as String;
    _inSticky = on?['id'] as String?;
    _origin =
        _geometry().rects[index].topLeft +
        (on == null ? Offset.zero : stickyRect(on).topLeft);
    // The way is fixed at the press: a later button change does not switch it.
    _erasing =
        _tool == _Tool.eraser ||
        ((_tool == _Tool.pen || _tool == _Tool.fill) && stylusErase);
    _eraserAt.value = _erasing ? e.localPosition : null;
    if (_tool == _Tool.lasso) {
      _lassoing = true;
      _lassoMoved = false;
      _lassoDown = e.localPosition;
      _lassoPts
        ..clear()
        ..add(doc);
      _startLongPress(e.pointer, e.localPosition, target['id'] as String, doc);
      _tick.value++;
      return;
    }
    _t0 = e.timeStamp;
    _liveId = null;
    _points
      ..clear()
      ..add(_point(e, doc - _origin));
    _holdReset();
    _shaping = _tool == _Tool.shape;
    _line = !_erasing && _tool == _Tool.pen && _pen.lineMode;
    _holdOn =
        !_erasing &&
        !_line &&
        _tool == _Tool.pen &&
        ref.read(straightenProvider);
    _holdPoint(_points.first);
    _tick.value++;
  }

  /// The points to show and store: the first and last raw point once
  /// straightened or in line drawing, the end snapped (`shape.lineSnap`).
  List<List<num>> _shownPoints({bool live = true}) {
    // The stabilizer smooths the path while drawing; the stored points are the
    // smoothed ones (spec brush.advanced.stabilize). Straightening works on them.
    final pts = _tool == _Tool.pen && !_erasing
        ? stabilizePoints(_pen.brush?['stabilizer'], _points, live: live)
        : _points;
    if (!(_straight || _line) || pts.length < 2) return List.of(pts);
    final a = pts.first, b = pts.last;
    final (x, y) = lineSnapEnd(a, b);
    return [
      a,
      [x, y, ...b.skip(2)],
    ];
  }

  void _holdReset() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _holdOn = _straight = _holdDead = _line = _shaping = _flash = false;
    _holdAnchor = null;
    _heldShape = _heldShape0 = null;
    _heldP0 = null;
  }

  /// Still detection: a point farther than [holdDistance] (dp) from the
  /// anchor becomes the anchor and restarts the timer.
  void _holdPoint(List<num> p) {
    // A shown shape is not recognized again: only the pen resizes it.
    if (!_holdOn || _holdDead || _straight || _heldShape0 != null) return;
    final a = _holdAnchor, k = _vp?.scale ?? 1;
    if (a != null &&
        math.sqrt(
              math.pow((p[0] - a[0]) * k, 2) + math.pow((p[1] - a[1]) * k, 2),
            ) <=
            holdDistance) {
      return;
    }
    _holdAnchor = p;
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: holdMs), _holdFire);
  }

  void _holdFire() {
    final a = _holdAnchor;
    if (!mounted || _pointer == null || a == null || !_holdOn) return;
    if (_holdDead || _straight) return;
    // Shape first (a straight stroke is open, so it never is one).
    final rec = recognizeTilted(_points);
    final shape = rec.shape;
    if (shape != null) {
      _heldShape = _heldShape0 = shape;
      _heldP0 = _points.last;
      _flash = true;
      HapticFeedback.selectionClick();
      Timer(const Duration(milliseconds: 180), () {
        if (mounted && _flash) {
          _flash = false;
          _tick.value++;
        }
      });
      _tick.value++;
      return;
    }
    // Only a straight stroke becomes a line; a scribble stays as drawn.
    if (!rec.line) return;
    final k = _vp?.scale ?? 1;
    final on = straightenActive(
      enabled: true,
      tool: _pen.tool,
      palm: false,
      secondPointer: false,
      at: a[3] + holdMs,
      samples: [
        for (final p in _points) [p[3], p[0] * k, p[1] * k],
      ],
    );
    if (!on) return;
    _straight = true;
    _tick.value++;
  }

  /// A second pointer or a palm: no straightening for the rest of the stroke,
  /// and the raw points show again.
  void _holdCancel() {
    if (!_holdOn || _holdDead) return;
    _holdTimer?.cancel();
    _holdDead = true;
    if (_straight || _heldShape != null) {
      _straight = false;
      _heldShape = _heldShape0 = null;
      _flash = false;
      _tick.value++;
    }
  }

  /// Drops the stroke in progress: no op, no save.
  void _discardStroke() {
    _laser.cancel();
    if (_pointer == null) return;
    _pointer = null;
    _points.clear();
    _holdReset();
    _erasing = false;
    _eraserAt.value = null;
    _lassoing = false;
    _lassoPts.clear();
    final dragged = _xf != null;
    _xf = null;
    _sd = null;
    if (dragged && mounted) setState(() {});
    _tick.value++;
    _strokeEnded(null);
  }

  // Two fingers on the selection scale and turn it: [_spA] is the first
  // finger (-1: not going on), [_spS] the factor and [_spTurn] the angle so
  // far, [_spO] the center of the plain bounds both are made about.
  int _spA = -1, _spB = -1;
  double _spD0 = 1, _spAng0 = 0, _spS = 1, _spTurn = 0;
  Offset _spO = Offset.zero;

  /// The second finger lands while the first drags the selection: the drag
  /// becomes a scale and turn by the two fingers.
  void _startSelPinch(int second) {
    final first = _pointer;
    final pa = first == null ? null : _touches[first];
    final pb = _touches[second];
    final box = _selectionBox();
    if (first == null || pa == null || pb == null || box == null) return;
    _discardStroke(); // the move preview goes, nothing was applied
    _mode = _Mode.gesture;
    _gA = first;
    _gB = second;
    _spA = first;
    _spB = second;
    _spD0 = math.max(1.0, (pa - pb).distance);
    _spAng0 = math.atan2(pb.dy - pa.dy, pb.dx - pa.dx);
    _spS = 1;
    _spTurn = 0;
    _spO = box.center;
    _strokePageId = _selPage;
    _origin = _pageOrigin(_selPage);
    _tick.value++;
  }

  void _selPinchMove() {
    final pa = _touches[_spA], pb = _touches[_spB];
    if (pa == null || pb == null) return;
    _spS = ((pa - pb).distance / _spD0).clamp(_minScale, 20.0);
    final t = math.atan2(pb.dy - pa.dy, pb.dx - pa.dx) - _spAng0;
    _spTurn = math.atan2(math.sin(t), math.cos(t));
    _tick.value++;
  }

  /// The box the fingers would leave, for the painter.
  (Rect, double)? _selPinchPreview() {
    if (_spA < 0) return null;
    final f = _selFrame();
    if (f == null) return null;
    final c = _spO + _rot((f.rect.center - _spO) * _spS, _spTurn);
    return (
      Rect.fromCenter(
        center: c,
        width: f.rect.width * _spS,
        height: f.rect.height * _spS,
      ),
      f.angle + _spTurn,
    );
  }

  /// The drag in progress as a canvas matrix for the selected elements (page
  /// coordinates); null when nothing moves or the drag is no move/scale/turn.
  ({Set<String> ids, Matrix4 m})? _selMatrix() {
    final ids = _selected;
    if (_spA >= 0) {
      final o = _spO - _origin;
      return (
        ids: ids,
        m: selectionMatrix(
          sx: _spS,
          sy: _spS,
          anchor: o,
          turn: _spTurn,
          pivot: o,
        ),
      );
    }
    final x = _xf;
    if (x == null || x.kind == _XKind.width || x.kind == _XKind.reshape) {
      return null;
    }
    final op = _xfResult(x, x.last)?.op;
    switch (op?['op']) {
      case 'move':
        return (
          ids: ids,
          m: selectionMatrix(
            d: Offset(op!['dx'] as double, op['dy'] as double),
          ),
        );
      case 'scale':
        final a = op!['anchor'] as List;
        return (
          ids: ids,
          m: selectionMatrix(
            sx: op['sx'] as double,
            sy: op['sy'] as double,
            anchor: Offset(a[0] as double, a[1] as double),
          ),
        );
      case 'rotate':
        final c = (_selectionBox()?.center ?? x.box.center) - _origin;
        return (
          ids: ids,
          m: selectionMatrix(
            turn: (op!['angle'] as double) * math.pi / 180,
            pivot: c,
          ),
        );
    }
    return null;
  }

  /// Both fingers up: one undo step for the scale and the turn together.
  void _commitSelPinch() {
    if (_spA < 0) return;
    final page = _selPage;
    final ids = _selected.toList();
    final s = _spS, turn = _spTurn;
    _spA = -1;
    _spB = -1;
    _pointer = null;
    final ops = <Map<String, dynamic>>[
      if ((s - 1).abs() > 0.005)
        {
          'op': 'scale',
          'sx': s,
          'sy': s,
          'anchor': [(_spO - _origin).dx, (_spO - _origin).dy],
          'ids': ids,
          'pageId': page,
        },
      if (turn.abs() > 0.002)
        {
          'op': 'rotate',
          'angle': turn * 180 / math.pi,
          'ids': ids,
          'pageId': page,
        },
    ];
    if (page != null && ops.isNotEmpty) {
      _selTurn += turn;
      _doSel(ops.length == 1 ? ops.first : {'op': 'group', 'ops': ops}, page);
    }
    setState(() {});
    _tick.value++;
    _strokeEnded(page);
  }

  void _startGesture(int a, int b) {
    _snap();
    _pull.value = 0;
    _two = _twoNext = 'undecided';
    _fit = _Fit.free;
    _mode = _Mode.gesture;
    _gA = a;
    _gB = b;
    final pa = _touches[a]!, pb = _touches[b]!;
    final ra = _raw[a], rb = _raw[b];
    _rotLock = false;
    _rotAcc = 0;
    _rot0 = _viewRot;
    _rotPrev = ra == null || rb == null ? 0 : (rb - ra).direction;
    _s0 = _vp!.scale;
    _a0 = pa;
    _b0 = pb;
    _d0 = math.max(1.0, (pa - pb).distance);
    _anchor(pa, pb);
  }

  /// The view moves from here on with the center of the fingers.
  void _anchor(Offset pa, Offset pb) {
    _f0 = (pa + pb) / 2;
    _p0 = _vp!.toPage(_f0);
  }

  void _pinch() {
    if (_spA >= 0) {
      _selPinchMove();
      return;
    }
    final pa = _touches[_gA], pb = _touches[_gB];
    if (pa == null || pb == null) return;
    // twoDrag / twoPinch set to none switch off the pan / zoom part.
    final b = ref.read(gestureBindingsProvider);
    final doPan = b['twoDrag'] == 'pan', doZoom = b['twoPinch'] == 'zoom';
    if (_two == 'undecided') {
      final turned = _rotAcc.abs() >= _rotDead;
      final next = gestureTwoFinger(
        mode: _two,
        pan: doPan,
        zoom: doZoom,
        turned: turned,
        a0: _a0,
        b0: _b0,
        a: pa,
        b: pb,
      );
      // The fingers report one after the other: a mode counts once two events
      // in a row give it, so one finger running ahead decides nothing.
      if (next == _twoNext || !doPan || !doZoom) _two = next;
      _twoNext = next;
      if (_two == 'undecided') {
        if (_rotLock) setState(() {}); // a canvas still turns
        return;
      }
      if (doPan && doZoom) {
        // What it took to decide is not part of the zoom or the scroll.
        _d0 = math.max(1.0, (pa - pb).distance);
        if (!turned) _anchor(pa, pb);
      }
    }
    final focal = doPan ? (pa + pb) / 2 : _f0;
    _turnBegin();
    _turnVel = 0; // a pinch release settles by position
    // The request counts from the unsnapped start scale, so a long pinch
    // leaves the snap (spec zoom.snap, "Releasing").
    final s = _two == 'zoom'
        ? zoomSnap(_s0 * (pa - pb).distance / _d0, _fitScale)
        : _s0;
    if (s != _vp?.scale) _flashZoom(s);
    final cand = PageViewport(s, focal - _p0 * s);
    final c = _clamp(cand);
    // A zoom never adds a page.
    if (_two == 'scroll') _pulled(cand, c, Offset.zero, abs: true);
    _setView(c, _Fit.free);
  }

  /// Moving back from a pull first gives the stretch back, one for one, so
  /// the ring empties as fast as it filled; only the rest scrolls the view.
  Offset _unpull(Offset d) {
    final p = _pull.value;
    final vertical = _laidMode.isVertical;
    final v = vertical ? d.dy : d.dx;
    if (p == 0 || v * p >= 0) return d;
    final take = v.abs() < p.abs() ? v : -p;
    _pull.value = p + take;
    final rest = v - take;
    return vertical ? Offset(d.dx, rest) : Offset(rest, d.dy);
  }

  void _panBy(Offset d, {bool pull = false}) {
    final vp = _vp;
    if (vp == null || _pointer != null) return;
    if (pull) {
      d = _unpull(d);
      if (d == Offset.zero) return;
    }
    final cand = PageViewport(vp.scale, vp.offset + d);
    final c = _clamp(cand);
    if (pull) _pulled(cand, c, d);
    _setView(c, _Fit.free);
  }

  void _signal(PointerSignalEvent e) {
    if (e is PointerScrollEvent && _pages.length > 1 && !_leaving) {
      _snap();
      _panBy(-e.scrollDelta);
    }
  }

  void _move(PointerMoveEvent e) {
    if (_leaving || _vp == null) return;
    _noteStylus(e);
    if (_erasing && e.pointer == _pointer) _eraserAt.value = e.localPosition;
    if (kThreeFingerSwipe && e.kind == PointerDeviceKind.touch) {
      final d = _three.move(e.pointer, e.localPosition, _threeCounts());
      if (d != null) _threeMove(d);
    }
    if (e.pointer == _lpPointer &&
        (e.localPosition - _lpScreen).distance > _tapSlop) {
      _lpTimer?.cancel();
      _lpTimer = null;
    }
    if (e.pointer == _tapeTap?.pointer &&
        (e.localPosition - _tapeTap!.at).distance >= tapeTapSlop) {
      _tapeTap = null;
    }
    if (e.pointer == _linkTap?.pointer &&
        (e.localPosition - _linkTap!.at).distance >= tapeTapSlop) {
      _linkTap = null;
    }
    if ((e.pointer == _tapPointer || _textTap?.pointer == e.pointer) &&
        (e.localPosition - _tapAt).distance > _tapSlop) {
      _tapPointer = -1;
      _textTap = null;
    }
    final pk = _pick;
    if (pk != null && pk.pointer == e.pointer) {
      pk.doc = _vp!.toPage(e.localPosition);
      pk.screen = _raw[e.pointer] ?? e.localPosition;
      _tick.value++;
    }
    final was = _touches[e.pointer];
    if (was != null) {
      _touches[e.pointer] = e.localPosition;
      if (_mode == _Mode.gesture && (e.pointer == _gA || e.pointer == _gB)) {
        _pinch();
        return;
      }
      // A finger that is not drawing moves the view. Where fingers write
      // (a press off the page) only a note of several pages scrolls.
      if (_mode == _Mode.touchIdle &&
          e.pointer == _firstId &&
          _touches.length == 1 &&
          (_penOnly ? ref.read(oneFingerScrollProvider) : _pages.length > 1)) {
        // Not e.delta: that one ignores the turn of a canvas.
        final d = e.localPosition - was;
        _turnBegin();
        if (_isTurn) {
          final dt = e.timeStamp - _turnT;
          if (_turnT > Duration.zero && dt > Duration.zero) {
            final a = _laidMode.isVertical ? d.dy : d.dx;
            _turnVel = _turnVel * 0.5 - 0.5 * a / (dt.inMicroseconds / 1e6);
          }
          _turnT = e.timeStamp;
        }
        _panBy(d, pull: true);
        return;
      }
    }
    if (e.pointer == _laser.pointer) {
      _laser.move(_vp!.toPage(e.localPosition));
      return;
    }
    if (e.pointer != _pointer) return;
    if (_sd != null) {
      _moveSticky(e.localPosition);
      return;
    }
    if (_xf != null) {
      _xf!.last = e.localPosition;
      _tick.value++;
      return;
    }
    if (_lassoing) {
      _lassoPts.add(_vp!.toPage(e.localPosition));
      if ((e.localPosition - _lassoDown).distance > 8) _lassoMoved = true;
      _tick.value++;
      return;
    }
    // Not clipped here: points outside the page are kept.
    _points.add(_point(e, _vp!.toPage(e.localPosition) - _origin));
    _holdPoint(_points.last);
    final s0 = _heldShape0, p0 = _heldP0;
    if (s0 != null && p0 != null && !_holdDead) {
      _heldShape = shapeHoldResize(s0, p0, _points.last) ?? s0;
    }
    _tick.value++;
  }

  void _up(PointerUpEvent e) {
    final vp = _vp;
    _eraserAt.value = null;
    _upT = e.timeStamp;
    _noteStylus(e);
    _threeRelease(e.pointer);
    if (e.pointer == _lpPointer) {
      _lpTimer?.cancel();
      _lpTimer = null;
    }
    final tp = _tapeTap;
    if (tp != null && tp.pointer == e.pointer) {
      _tapeTap = null;
      if (!_leaving &&
          _mode != _Mode.gesture &&
          isTapeTap(
            (e.timeStamp - tp.t).inMilliseconds,
            (e.localPosition - tp.at).distance,
          )) {
        // The tape consumes the tap: no stroke, no text box, no selection.
        _textTap = null;
        _tapPointer = -1;
        _discardStroke();
        _toggleTape(tp.id);
        _release(e.pointer);
        return;
      }
    }
    final lt = _linkTap;
    if (lt != null && lt.pointer == e.pointer) {
      _linkTap = null;
      if (!_leaving &&
          _mode != _Mode.gesture &&
          isTapeTap(
            (e.timeStamp - lt.t).inMilliseconds,
            (e.localPosition - lt.at).distance,
          )) {
        // The link consumes the tap: whatever the press started is dropped.
        _textTap = null;
        _tapPointer = -1;
        _dtFirst = null;
        _discardStroke();
        if (_pick != null) {
          _pick = null;
          _pickBack();
        }
        _release(e.pointer);
        _followLink(lt.link);
        return;
      }
    }
    final tapped =
        e.pointer == _tapPointer &&
        (e.localPosition - _tapAt).distance < _tapSlop &&
        e.timeStamp - _tapTime < const Duration(milliseconds: 400) &&
        _mode != _Mode.gesture;
    if (e.pointer == _tapPointer) {
      _tapPointer = -1;
    }
    if (tapped) {
      _doubleTap(e);
    } else {
      _dtFirst = null;
    }
    // With a stylus around a finger only moves the view, but a finger tap
    // still lets go of the selection and the paste menu.
    if (tapped &&
        _tool == _Tool.lasso &&
        e.kind == PointerDeviceKind.touch &&
        _penOnly &&
        _xf == null) {
      _fingerTapSelect(e.localPosition);
    }
    final pk = _pick;
    if (pk != null && pk.pointer == e.pointer) {
      pk.doc = _vp?.toPage(e.localPosition) ?? pk.doc;
      if (_leaving || _mode == _Mode.gesture) {
        _pick = null;
        _pickBack(); // the press is over: the earlier tool comes back
        _tick.value++;
      } else {
        unawaited(_pickEnd(pk));
      }
    }
    final tt = _textTap;
    if (tt != null && tt.pointer == e.pointer) {
      _textTap = null;
      if (tapped && !_leaving) {
        if (_tool == _Tool.sticky) {
          _createSticky(tt.pageId, tt.page);
        } else if (_tool == _Tool.fill) {
          unawaited(_fillTapped(tt));
        } else {
          _textTapped(tt);
        }
      }
    }
    if (e.pointer == _laser.pointer) {
      if (vp != null) _laser.move(vp.toPage(e.localPosition));
      _laser.up();
    }
    if (!_leaving && vp != null && e.pointer == _pointer) {
      if (_sd != null) {
        _finishSticky(e.localPosition);
        _release(e.pointer);
        return;
      }
      if (_xf != null) {
        _finishXform(e.localPosition);
        _release(e.pointer);
        return;
      }
      if (_lassoing) {
        _lassoPts.add(vp.toPage(e.localPosition));
        // A flick can move only between the last move and the up.
        if ((e.localPosition - _lassoDown).distance > 8) _lassoMoved = true;
        _finish();
        _release(e.pointer);
        return;
      }
      final p = vp.toPage(e.localPosition) - _origin;
      final last = _points.last;
      // A stylus reports pressure 0 on release: the last point's pressure stays.
      if (last[0] != p.dx || last[1] != p.dy) {
        _points.add(_point(e, p, last[2].toDouble()));
      }
      final back =
          _erasing &&
          _tool == _Tool.eraser &&
          (e.kind == PointerDeviceKind.stylus ||
              e.kind == PointerDeviceKind.invertedStylus) &&
          ref.read(eraserSettingsProvider).returnToPen;
      _erasedNote = false;
      _finish();
      // Only a gesture that really erased something returns to the pen.
      if (back && _erasedNote) _setTool(_Tool.pen);
    }
    _release(e.pointer);
  }

  /// One-finger double tap (spec gestures.doubleTap): fit width, canvas upright.
  /// Called on every tap's end; [e] ends the second tap when one is pending.
  void _doubleTap(PointerUpEvent e) {
    final first = _dtFirst;
    _dtFirst = null;
    if (e.kind != PointerDeviceKind.touch || _vp == null || _leaving) return;
    final up = e.timeStamp.inMilliseconds;
    if (first != null &&
        gestureDoubleTap(
          firstAt: first.at,
          firstUp: first.up,
          secondAt: _tapAt,
          secondDown: _tapTime.inMilliseconds,
          kind: 'touch',
          fingers: _dtFingers,
          fingerWrites: !_penOnly,
          tool: _tool.name,
          onTarget:
              _xf != null ||
              _sd != null ||
              _stickyCovered(_vp!.toPage(_tapAt)) ||
              _tapeUnder(_tapAt) != null ||
              _linkUnder(_tapAt) != null ||
              _textTap?.pointer == e.pointer ||
              _textAtDoc(_vp!.toPage(_tapAt)) != null,
        )) {
      final to = _fitWidthHere();
      final v = _vp!;
      if (v.scale != to.scale || v.offset != to.offset || _viewRot != 0) {
        _goTo(to, _Fit.width, unrotate: _isCanvas);
      }
      _dtFingers = 0;
      return;
    }
    _dtFirst = (at: e.localPosition, up: up);
    _dtFingers = 1;
  }

  /// A text-tool tap: edits the text box under it, else starts a new box there.
  void _textTapped(({int pointer, String pageId, Offset page}) tt) {
    if (!_pages.any((p) => p['id'] == tt.pageId)) return;
    final sid = _textTapSticky;
    if (sid != null) {
      final s = _storedSticky(tt.pageId, sid);
      if (s == null) return;
      final p = tt.page - _pageOrigin(tt.pageId) - stickyRect(s).topLeft;
      final texts = [
        for (final e in s['elements'] as List)
          if ((e as Map)['type'] == 'text' && e['text'] is String)
            e.cast<String, dynamic>(),
      ];
      final id = selectTap(texts, (p.dx, p.dy), 0);
      final el = texts.where((e) => e['id'] == id).firstOrNull;
      _beginText(tt.pageId, p, el, sid);
      return;
    }
    final hit = _textAtDoc(tt.page);
    if (hit != null && hit.$1 == tt.pageId) {
      _beginText(hit.$1, Offset.zero, hit.$2);
      return;
    }
    _beginText(tt.pageId, tt.page - _pageOrigin(tt.pageId));
  }

  void _cancel(PointerCancelEvent e) {
    _eraserAt.value = null;
    _gvCancel();
    _threeRelease(e.pointer); // a system gesture took the touches
    if (e.pointer == _lpPointer) {
      _lpTimer?.cancel();
      _lpTimer = null;
      _lpFired = false;
    }
    if (e.pointer == _tapPointer) _tapPointer = -1;
    if (e.pointer == _tapeTap?.pointer) _tapeTap = null;
    if (e.pointer == _linkTap?.pointer) _linkTap = null;
    if (_textTap?.pointer == e.pointer) _textTap = null;
    if (_pick?.pointer == e.pointer) {
      _pick = null;
      _pickBack();
      _tick.value++;
    }
    if (_spA >= 0 && (e.pointer == _spA || e.pointer == _spB)) {
      _spA = -1; // a cancelled gesture changes nothing
      _spB = -1;
      _pointer = null;
      _tick.value++;
    }
    if (e.pointer == _laser.pointer) _laser.cancel();
    if (e.pointer == _pointer) {
      e.kind == PointerDeviceKind.touch ||
              _lassoing ||
              _erasing ||
              _xf != null ||
              _sd != null
          ? _discardStroke() // a cancelled finger leaves no ink
          : _finish();
    }
    _pull.value = 0; // a cancel never adds a page
    _release(e.pointer);
  }

  void _release(int id) {
    final known = _touches.remove(id) != null;
    // One finger left after a gesture: nothing until all are up.
    if (known && _mode == _Mode.gesture && (id == _gA || id == _gB)) {
      _commitSelPinch();
      _mode = _Mode.ignored;
      _endPull();
    }
    // All contacts up and nothing drawing: clean slate.
    if (_touches.isEmpty && _pointer == null && _laser.pointer == null) {
      _mode = _Mode.none;
      _endPull();
      _turnSettle();
    }
  }

  /// Ends the stroke with the points so far (also for a cancel).
  void _finish() {
    if (_pointer == null) return;
    if (_xf != null || _sd != null) {
      _discardStroke(); // leaving mid-drag: no half-done change
      return;
    }
    final pageId = _strokePageId;
    if (pageId == null || !_pages.any((p) => p['id'] == pageId)) {
      // A merge took the page away while the stroke was being drawn.
      _discardStroke();
      return;
    }
    if (_lassoing) {
      _finishLasso(pageId);
      return;
    }
    final sid = _inSticky;
    if (sid != null && _storedSticky(pageId, sid) == null) {
      _discardStroke(); // the sticky went away: nothing goes on the page
      return;
    }
    if (_erasing) {
      _finishErase(pageId);
      return;
    }
    final shape = _dragShape() ?? _heldShape;
    if (_shaping && shape == null) {
      _discardStroke(); // a tiny drag is no shape
      return;
    }
    final stroke = _stroke(
      _shownPoints(live: false),
      shape,
      _shaping ? ref.read(shapePenProvider) : null,
    );
    _pointer = null;
    _points.clear();
    _holdReset();
    if (_mode == _Mode.pen || _mode == _Mode.touchStroke) _mode = _Mode.none;
    // The saved stroke keeps the shape it had live: no rebuild at pen up.
    _caches[pageId]?.adopt(stroke);
    final lid = sid == null ? _layerIdFor(pageId) : null;
    final err = _history.doOp(
      _onTarget(pageId, sid, {
        'op': 'addStroke',
        'pageId': pageId,
        'stroke': lid == null ? stroke : {...stroke, 'layerId': lid},
      }),
      _ctx(),
    );
    setState(() {});
    _tick.value++;
    _strokeEnded(pageId);
    if (err == null) {
      _commit();
    } else {
      _snack(AppLocalizations.of(context).strokeNotAdded);
    }
  }

  List<Rect> _stickyRects(List elements) => [
    for (final e in elements)
      if (isValidSticky(e)) stickyRect(e as Map),
  ];

  /// The eraser path ends: one op for the whole stroke, one undo step.
  void _finishErase(String pageId) {
    final path = [
      for (final p in _points) [p[0], p[1]],
    ];
    _pointer = null;
    _points.clear();
    _erasing = false;
    if (_mode == _Mode.pen || _mode == _Mode.touchStroke) _mode = _Mode.none;
    final partial = ref.read(eraserSettingsProvider).mode == EraserMode.partial;
    var ids = const <String>[];
    final sid = _inSticky;
    final page = _pages.firstWhere((p) => p['id'] == pageId);
    final els =
        (sid == null ? page : _storedSticky(pageId, sid)!)['elements'] as List;
    if (partial) {
      // Pieces have 2+ points, so a page of n points has at most n ~/ 2.
      var n = 0;
      for (final e in els) {
        if ((e as Map)['type'] == 'stroke') {
          n += (denseOf(e) as List?)?.length ?? 0;
        }
      }
      ids = [for (var i = 0; i < n ~/ 2 + 1; i++) newId()];
    }
    final before = _history.note;
    final width = ref.read(eraserWidthProvider);
    Map<String, dynamic>? op = {
      'op': partial ? 'erasePartial' : 'eraseStrokes',
      'pageId': pageId,
      'path': path,
      'width': width,
    };
    if (sid == null) {
      final pts = [for (final p in path) (p[0].toDouble(), p[1].toDouble())];
      final runs = outsideRuns(pts, _stickyRects(els));
      // The path crossed a sticky: what it covers there stays.
      if (runs.length != 1 || !identical(runs.first, pts)) {
        op = eraseRunsOp(
          pageId,
          els,
          runs,
          width / 2,
          partial,
          newId,
          skip: hiddenLayerIds(page),
        );
      }
    }
    final err = op == null
        ? null
        : _history.doOp(_onTarget(pageId, sid, op), _ctx(ids: ids));
    setState(() {});
    _tick.value++;
    _strokeEnded(pageId);
    if (err != null) {
      _snack(AppLocalizations.of(context).eraseNotApplied);
    } else if (!identical(_history.note, before)) {
      _erasedNote = true;
      _commit();
    }
  }

  /// A finger tap with the lasso (a stylus was seen, so a finger only pans):
  /// picks the element under it, else lets go of the selection.
  void _fingerTapSelect(Offset local) {
    final vp = _vp;
    final doc = vp?.toPage(local);
    final i = doc == null ? -1 : _pageAt(doc);
    if (doc == null || i < 0) {
      _clearSelection();
      return;
    }
    final o = doc - _geometry().rects[i].topLeft;
    final hid = hiddenLayerIds(_pages[i]);
    final els = [
      for (final e in _pages[i]['elements'] as List)
        if (!hid.contains((e as Map)['id'])) e.cast<String, dynamic>(),
    ];
    // A fingertip is wider than a pen tip.
    final hit = selectTap(els, (o.dx, o.dy), 12);
    if (hit == null) {
      _clearSelection();
    } else {
      _select(_pages[i]['id'] as String, {hit});
    }
  }

  // A long press with the lasso on a blank spot opens the paste / select-all
  // menu; a plain tap only lets go of the selection.
  Timer? _lpTimer;
  int _lpPointer = -1;
  Offset _lpScreen = Offset.zero;
  bool _lpFired = false;
  static const _longPress = Duration(milliseconds: 500);

  void _startLongPress(int pointer, Offset screen, String pageId, Offset doc) {
    _lpTimer?.cancel();
    _lpPointer = pointer;
    _lpScreen = screen;
    _lpFired = false;
    _lpTimer = Timer(_longPress, () {
      _lpTimer = null;
      if (!mounted ||
          _tool != _Tool.lasso ||
          _lpPointer != pointer ||
          _xf != null ||
          (_lassoing && _lassoMoved)) {
        return;
      }
      _lpFired = true;
      _select(null, {});
      setState(() => _blank = (pageId, doc));
    });
  }

  void _finishLasso(String pageId) {
    final pg = _pages.firstWhere((p) => p['id'] == pageId);
    final hid = hiddenLayerIds(pg);
    final els = [
      for (final e in pg['elements'] as List)
        if (!hid.contains((e as Map)['id'])) e.cast<String, dynamic>(),
    ];
    final List<String> ids;
    if (_lassoMoved) {
      ids = selectLasso(els, [
        for (final p in _lassoPts) (p.dx - _origin.dx, p.dy - _origin.dy),
      ]);
    } else {
      final p = _lassoPts.first - _origin;
      final hit = selectTap(els, (p.dx, p.dy), 6);
      ids = hit == null ? [] : [hit];
    }
    _pointer = null;
    _lassoing = false;
    _lassoPts.clear();
    if (_mode == _Mode.pen || _mode == _Mode.touchStroke) _mode = _Mode.none;
    if (_lpFired && !_lassoMoved) {
      _lpFired = false; // the long press already opened the menu
      setState(() {});
    } else {
      _select(pageId, ids.toSet());
    }
    _tick.value++;
    // Only releases a merge waiting for the pointer; nothing is saved here.
    _strokeEnded(pageId);
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(appSnackBar(content: Text(text)));
  }

  Future<void> _drain() async {
    while (_latest != null) {
      final n = _latest!;
      _latest = null;
      try {
        await _store.write(n);
        _failed = null;
      } catch (_) {
        // The stroke stays; the next stroke saves the whole note again.
        _failed = n;
        if (mounted) _snack(AppLocalizations.of(context).noteSaveFailed);
      }
    }
  }

  Future<void> _leave({VoidCallback? then}) async {
    if (_leaving) return;
    _commitText();
    _leaving = true;
    _finish();
    // Every queued save is on disk before the route is gone, so the upload
    // the library starts after the pop reads the last stroke.
    await _flush();
    if (!mounted) return;
    // A snackbar of this editor must not call it once it is gone.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (then != null) {
      then();
    } else {
      Navigator.of(context).pop();
    }
  }

  /// Places the view for this size (also on the first build); a free view
  /// is only brought back into range.
  void _layout(
    Size size,
    EdgeInsets pad,
    PageViewMode mode, {
    bool wrapped = false,
  }) {
    const gap = KkjTokens.spacing3;
    // No side margin: a width fit is the whole view width.
    final padding = EdgeInsets.fromLTRB(
      pad.left,
      // A toolbar wrapped below the corners adds its own row.
      pad.top + gap + (wrapped ? _rowH : 0) + _toolbarHeight + gap,
      pad.right,
      gap + pad.bottom,
    );
    final extra = _extraFor(ref.read(toolbarPosProvider), size, pad);
    if (_vp != null &&
        size == _size &&
        padding == _padding &&
        mode == _laidMode &&
        extra == _extra) {
      return;
    }
    final first = _vp == null;
    // The page being looked at, found with the layout it was seen in.
    final modeChanged = !first && mode != _laidMode;
    final flipped =
        !first && (size.width > size.height) != (_size.width > _size.height);
    final anchor = modeChanged || flipped ? _activeIndex() : null;
    _laidMode = mode;
    _size = size;
    _padding = padding;
    _extra = extra;
    _stopAnim();
    if (_resume()) return;
    if (modeChanged) _fit = _Fit.width;
    if (anchor != null && _fit == _Fit.free) {
      final r = _geometry().rects[anchor];
      _vp = _clamp(
        PageViewport(_vp!.scale, _padding.topLeft - r.topLeft * _vp!.scale),
      );
    } else {
      _vp = first || _fit != _Fit.free ? _laidOut(_fit, anchor) : _clamp(_vp!);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      receiveStateProvider.select(
        (r) => r.receiving.contains(widget.note.noteId),
      ),
      (_, on) => _watchReceiving(on),
    );

    // A conflict that appears while the editor is open locks its page and is
    // announced; the first read of an already conflicted note is not.
    ref.listen(noteSyncProvider(widget.note.noteId), (prev, next) {
      if (!next.loaded) return;
      _lockWhenIdle(next.conflictPages);
      if (prev == null || !prev.loaded) return;
      final fresh = next.conflicts.where(
        (c) => !prev.conflictPages.contains(c.pageId),
      );
      if (fresh.isNotEmpty) _announceConflict(fresh.first);
    });

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: widget.note.title,
      explicitChildNodes: true,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          // Back closes the puck menu (an edited value goes back) and stays.
          if (_puckKey.currentState?.back() ?? false) return;
          // Back confirms a text box being edited and stays.
          if (_te != null) {
            _commitText();
          } else {
            _leave();
          }
        },
        child: Scaffold(
          // The keyboard is handled here: the page scrolls to the caret.
          resizeToAvoidBottomInset: false,
          backgroundColor: Kk.colorSurfaceSunken,
          body: Builder(builder: _body),
        ),
      ),
    );
  }

  /// Every page, one under the other: each is named "N페이지 / M" and draws
  /// itself at its place in the document.
  List<Widget> _pageViews(AppLocalizations l10n) {
    final pages = _pages;
    if (_openTapes.isNotEmpty) {
      // A tape that is gone (deleted, undone away) forgets that it was open.
      final live = {
        for (final p in pages)
          for (final e in p['elements'] as List)
            if (e is Map && e['tool'] == 'tape') e['id'] as String,
      };
      if (!live.containsAll(_openTapes)) {
        _openTapes = _openTapes.intersection(live);
      }
    }
    final rects = _geometry().rects;
    final vp = _vp!;
    final split = _splitLive;
    return [
      for (var i = 0; i < pages.length; i++)
        ...() {
          final p = pages[i];
          final id = p['id'] as String;
          final held = _held;
          final shown = _canvasShown(
            held != null && held['id'] == id ? held : p,
          );
          final landscape = (p['width'] as num) > (p['height'] as num);
          return [
            Semantics(
              label: [
                l10n.pageSemantics(
                  i + 1,
                  pages.length,
                  landscape
                      ? l10n.orientationLandscape
                      : l10n.orientationPortrait,
                ),
                if (isPdfBackground(p['background'])) l10n.pdfPageSemantics,
              ].join(', '),
              value: _history.isLocked(id)
                  ? '${l10n.handwriting}, ${l10n.conflictPageSemantics}'
                  : l10n.handwriting,
              child: split
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        RepaintBoundary(
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: PagePainter(
                              page: shown,
                              cache: _caches.putIfAbsent(
                                id,
                                StrokePathCache.new,
                              ),
                              viewport: PageViewport(
                                vp.scale,
                                vp.offset + rects[i].topLeft * vp.scale,
                              ),
                              // Read at paint time: the first stroke of a session starts after this
                              // build, when `_strokePageId` was still null.
                              live: () => id == _strokePageId ? _live() : null,
                              erasePreview: () => id == _strokePageId
                                  ? _erasePreview(shown)
                                  : null,
                              selPreview: () =>
                                  id == _selPage ? _selMatrix() : null,
                              hidden: () => _te?.element?['id'] as String?,
                              draft: () {
                                final te = _te;
                                return te != null && te.pageId == id
                                    ? _teElement(te)
                                    : null;
                              },
                              images: _images,
                              pdf: _pdf,
                              openTapes: _openTapes,
                              tapeLabels: (
                                closed: l10n.tapeClosedSemantics,
                                open: l10n.tapeOpenSemantics,
                              ),
                              onTapeTap: _toggleTape,
                              strokeSticky: () =>
                                  id == _strokePageId ? _inSticky : null,
                              draftSticky: () => _te?.stickyId,
                              stickyDraft: () =>
                                  _sd?.pageId == id ? _sd!.shown : null,
                              stickyMenuLabel: l10n.stickyOptions,
                              onStickyMenu: _canEditPage(id)
                                  ? (sid) => _stickyMenu(id, sid)
                                  : null,
                              part: PaintPart.base,
                              repaint: _baseTick,
                            ),
                          ),
                        ),
                        RepaintBoundary(
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: LiveLayerPainter(
                              PagePainter(
                                page: shown,
                                cache: _caches.putIfAbsent(
                                  id,
                                  StrokePathCache.new,
                                ),
                                viewport: PageViewport(
                                  vp.scale,
                                  vp.offset + rects[i].topLeft * vp.scale,
                                ),
                                // Read at paint time: the first stroke of a session starts after this
                                // build, when `_strokePageId` was still null.
                                live: () =>
                                    id == _strokePageId ? _live() : null,
                                erasePreview: () => id == _strokePageId
                                    ? _erasePreview(shown)
                                    : null,
                                selPreview: () =>
                                    id == _selPage ? _selMatrix() : null,
                                hidden: () => _te?.element?['id'] as String?,
                                draft: () {
                                  final te = _te;
                                  return te != null && te.pageId == id
                                      ? _teElement(te)
                                      : null;
                                },
                                images: _images,
                                pdf: _pdf,
                                openTapes: _openTapes,
                                tapeLabels: (
                                  closed: l10n.tapeClosedSemantics,
                                  open: l10n.tapeOpenSemantics,
                                ),
                                onTapeTap: _toggleTape,
                                strokeSticky: () =>
                                    id == _strokePageId ? _inSticky : null,
                                draftSticky: () => _te?.stickyId,
                                stickyDraft: () =>
                                    _sd?.pageId == id ? _sd!.shown : null,
                                stickyMenuLabel: l10n.stickyOptions,
                                onStickyMenu: _canEditPage(id)
                                    ? (sid) => _stickyMenu(id, sid)
                                    : null,
                                part: PaintPart.live,
                              ),
                              _tick,
                            ),
                          ),
                        ),
                      ],
                    )
                  : RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: PagePainter(
                          page: shown,
                          cache: _caches.putIfAbsent(id, StrokePathCache.new),
                          viewport: PageViewport(
                            vp.scale,
                            vp.offset + rects[i].topLeft * vp.scale,
                          ),
                          // Read at paint time: the first stroke of a session starts after this
                          // build, when `_strokePageId` was still null.
                          live: () => id == _strokePageId ? _live() : null,
                          erasePreview: () =>
                              id == _strokePageId ? _erasePreview(shown) : null,
                          selPreview: () =>
                              id == _selPage ? _selMatrix() : null,
                          hidden: () => _te?.element?['id'] as String?,
                          draft: () {
                            final te = _te;
                            return te != null && te.pageId == id
                                ? _teElement(te)
                                : null;
                          },
                          images: _images,
                          pdf: _pdf,
                          openTapes: _openTapes,
                          tapeLabels: (
                            closed: l10n.tapeClosedSemantics,
                            open: l10n.tapeOpenSemantics,
                          ),
                          onTapeTap: _toggleTape,
                          strokeSticky: () =>
                              id == _strokePageId ? _inSticky : null,
                          draftSticky: () => _te?.stickyId,
                          stickyDraft: () =>
                              _sd?.pageId == id ? _sd!.shown : null,
                          stickyMenuLabel: l10n.stickyOptions,
                          onStickyMenu: _canEditPage(id)
                              ? (sid) => _stickyMenu(id, sid)
                              : null,
                          repaint: _tick,
                        ),
                      ),
                    ),
            ),
          ];
        }(),
    ];
  }

  Widget _body(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    _images
      ..downloadingLabel = l10n.imageDownloading
      ..failedLabel = l10n.imageDownloadFailed
      ..imageLabel = l10n.imageSemantics
      ..pendingLabel = l10n.imagePendingSemantics;
    _pdf
      ..downloadingLabel = l10n.pdfDownloading
      ..failedLabel = l10n.pdfDownloadFailed
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final pad = MediaQuery.paddingOf(context);
    const gap = KkjTokens.spacing3;
    final page = _page;
    final locked = _pageLocked;
    final readOnly =
        ref.watch(
          noteSyncProvider(widget.note.noteId).select((v) => v.newVersion),
        ) ||
        _modeReadOnly;
    final isCanvas = _isCanvas;
    final receiving = ref.watch(
      receiveStateProvider.select(
        (r) => r.receiving.contains(widget.note.noteId),
      ),
    );
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final tbPos = ref.watch(toolbarPosProvider);
    ref.watch(visibleToolsProvider); // _maxSlots reads it
    ref.watch(toolsOffProvider);
    ref.watch(toolbarOptionsProvider); // _toolsPopup reads it
    ref.watch(penSlotsProvider);
    ref.watch(selectedPenSlotProvider);
    ref.watch(splitPensProvider);
    _fitTools();
    final shownSlots = _toolSlots.visible;

    final stored = ref.watch(pageViewModeProvider);
    final phone = isPhone(MediaQuery.sizeOf(context));
    final viewMode = stored.effective(phone: phone);
    if (_te != null && keyboard > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealCaret(keyboard);
      });
    }
    return LayoutBuilder(
      builder: (context, c) {
        final win = c.biggest;
        _safe = pad;
        final wrapped = tbPos.dock == ToolbarDock.top && !_topFits(win, pad);
        if (page != null) _layout(win, pad, viewMode, wrapped: wrapped);
        final minTop = page != null
            ? _padding.top
            : pad.top + gap + _toolbarHeight + gap;
        final bar = _barRect(tbPos, win, pad);
        _afterBarChange(tbPos, win, pad, bar, keyboard <= 0);
        final dragging = _dragCenter != null;
        final shown = dragging
            ? Rect.fromCenter(
                center: _dragCenter!,
                width: bar.width,
                height: bar.height,
              )
            : bar;
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(end: _bx),
          duration: Duration(milliseconds: _bx == 0 ? 180 : 60),
          curve: _bx == 0 ? Curves.easeOutBack : Curves.easeOut,
          onEnd: () {
            if (_bx != 0 && mounted) setState(() => _bx = 0);
          },
          builder: (context, v, child) =>
              Transform.translate(offset: Offset(v, 0), child: child),
          child: Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _onDown,
                  onPointerHover: _hover,
                  onPointerMove: _onMove,
                  onPointerUp: _onUp,
                  onPointerCancel: _onCancel,
                  onPointerSignal: _signal,
                  child: page == null
                      ? const SizedBox.expand()
                      : Focus(
                          focusNode: _canvasFocus,
                          autofocus: true,
                          onKeyEvent: _key,
                          child: Transform.rotate(
                            angle: _isCanvas ? _viewRot : 0,
                            child: _pullable(
                              Stack(
                                fit: StackFit.expand,
                                children: [
                                  ..._pageViews(l10n),
                                  CustomPaint(
                                    size: Size.infinite,
                                    painter: SelectionPainter(
                                      viewport: _vp!,
                                      box: _selFrame()?.rect,
                                      angle: () => _selFrame()?.angle ?? 0,
                                      lasso: () =>
                                          _lassoing ? _lassoPts : const [],
                                      preview: () {
                                        final sp = _selPinchPreview();
                                        if (sp != null) return sp;
                                        final x = _xf;
                                        if (x == null) return null;
                                        final r = _xfResult(x, x.last);
                                        return r == null
                                            ? null
                                            : (r.box, r.angle);
                                      },
                                      boxless: () {
                                        final rs = _reshapeEl();
                                        return rs != null && _isVertexShape(rs);
                                      },
                                      widthHandles: () {
                                        final rs = _reshapeEl();
                                        if (rs != null && _isVertexShape(rs)) {
                                          final x = _xf;
                                          return _vertexDoc(
                                            rs,
                                            x == null
                                                ? null
                                                : x.kind == _XKind.reshape
                                                ? _xfResult(x, x.last)?.op
                                                : null,
                                          );
                                        }
                                        final t = _textSel();
                                        return t == null
                                            ? const []
                                            : [t.l, t.r];
                                      },
                                      fixed: _loneSticky,
                                      repaint: _tick,
                                    ),
                                  ),
                                  IgnorePointer(
                                    child: CustomPaint(
                                      size: Size.infinite,
                                      painter: LaserPainter(
                                        _laser,
                                        () => ref
                                            .read(laserSettingsProvider)
                                            .color
                                            .value,
                                        _laserToScreen,
                                      ),
                                    ),
                                  ),
                                  IgnorePointer(
                                    child: CustomPaint(
                                      size: Size.infinite,
                                      painter: _EraserCursorPainter(
                                        _eraserAt,
                                        () =>
                                            ref.read(eraserWidthProvider) *
                                            (_vp?.scale ?? 1) /
                                            2,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              // Positioned: an unpositioned child makes this Stack as small as
              // that child, and the whole editor goes blank.
              if (page != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ValueListenableBuilder<int>(
                      valueListenable: _tick,
                      builder: (_, _, _) => _pick == null
                          ? const SizedBox.shrink()
                          : _PickLoupe(_pick!),
                    ),
                  ),
                ),
              if (page != null) ..._retryButtons(l10n),
              if (page != null) _pullIndicator(l10n),
              if (_showLatest)
                Positioned(
                  bottom: pad.bottom + gap,
                  left: pad.left + gap,
                  right: pad.right + gap,
                  child: Semantics(
                    liveRegion: true,
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Kk.componentsBadgeNeutralBackground,
                          borderRadius: BorderRadius.circular(
                            KkjLight.componentsBadgeRounded,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: KkjTokens.spacing3,
                            vertical: KkjTokens.spacing1,
                          ),
                          child: Text(
                            l10n.receivingLatest,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: minTop,
                right: pad.right + gap,
                child: IgnorePointer(
                  child: ValueListenableBuilder<int?>(
                    valueListenable: _zoomBadge,
                    builder: (context, p, _) => p == null
                        ? const SizedBox.shrink()
                        : Semantics(
                            liveRegion: true,
                            container: true,
                            label: '$p%',
                            excludeSemantics: true,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Kk.componentsBadgeNeutralBackground,
                                borderRadius: BorderRadius.circular(
                                  KkjLight.componentsBadgeRounded,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: KkjTokens.spacing3,
                                  vertical: KkjTokens.spacing1,
                                ),
                                child: Text(
                                  '$p%',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
              if (_isTurn && _pages.length > 1) ...[
                _turnButton(l10n, -1),
                _turnButton(l10n, 1),
              ],
              if (_chip != null)
                Positioned(
                  top: minTop,
                  left: pad.left + gap,
                  right: pad.right + gap,
                  child: IgnorePointer(
                    child: Center(
                      child: Semantics(
                        liveRegion: true,
                        container: true,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Kk.componentsBadgeNeutralBackground,
                            borderRadius: BorderRadius.circular(
                              KkjLight.componentsBadgeRounded,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: KkjTokens.spacing3,
                              vertical: KkjTokens.spacing1,
                            ),
                            child: Text(
                              _chip!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (_back != null)
                Positioned(
                  // Lifted above a bottom / floating bar that would cover it.
                  // shortcut: button rect is a rough 120x48 guess.
                  bottom: () {
                    final b = pad.bottom + gap;
                    final l =
                        pad.left +
                        gap +
                        (tbPos.dock == ToolbarDock.left ? bar.width + gap : 0);
                    final rough = Rect.fromLTWH(
                      l,
                      win.height - b - 48,
                      120,
                      48,
                    );
                    return rough.overlaps(bar) ? win.height - bar.top + gap : b;
                  }(),
                  // A left-docked vertical toolbar is not covered.
                  left:
                      pad.left +
                      gap +
                      (tbPos.dock == ToolbarDock.left ? bar.width + gap : 0),
                  child: Semantics(
                    container: true,
                    label: l10n.noteBackTo(_back!.backTitle),
                    excludeSemantics: true,
                    button: true,
                    onTap: () => _goBack(_back!),
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        backgroundColor: Kk.colorSurfaceSunken,
                        foregroundColor: Kk.colorInkPrimary,
                        minimumSize: const Size(
                          KkjTokens.spacingHitMinAndroid,
                          KkjTokens.spacingHitMinAndroid,
                        ),
                      ),
                      onPressed: () => _goBack(_back!),
                      child: Text(l10n.noteBackUndo),
                    ),
                  ),
                ),
              // Over the page, under the toolbar: it stays put while the page
              // scrolls and never pushes the toolbar or the menu down.
              Positioned(
                top: minTop,
                left: 0,
                right: 0,
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: SyncBanner(
                    noteId: widget.note.noteId,
                    onCloseNote: () => Navigator.of(context).maybePop(),
                    onResolve: _openSheet,
                    emphasis: _emphasis,
                  ),
                ),
              ),
              if (page != null &&
                  _xf == null &&
                  _spA < 0 &&
                  !_lassoing &&
                  (_selected.isNotEmpty || _blank != null))
                Builder(
                  builder: (context) {
                    final box = _selectionBox();
                    final blank = _liveBlank();
                    final vp = _vp;
                    if (box == null) {
                      if (blank == null || vp == null || _tool != _Tool.lasso) {
                        return const Positioned(child: SizedBox.shrink());
                      }
                      final p = vp.offset + (blank.$2 * vp.scale);
                      return Positioned(
                        left: (p.dx - 100).clamp(
                          pad.left,
                          math.max(pad.left, _size.width - pad.right - 200),
                        ),
                        top: (p.dy + 8).clamp(
                          minTop,
                          math.max(minTop, _size.height - pad.bottom - 64),
                        ),
                        child: BlankTapMenu(
                          canPaste: _canPasteBlank,
                          onPaste: _pasteBlank,
                          onSelectAll: _selectAllBlank,
                        ),
                      );
                    }
                    final edit = _canEditSel;
                    final strokes = _selEls().any((e) => e['type'] == 'stroke');
                    final resizable = !_loneSticky();
                    // A sticky is on no layer.
                    final layered = _selEls().any((e) => e['type'] != 'sticky');
                    final full = selectionMenuSize(
                      edit: edit,
                      strokes: strokes,
                      resizable: resizable,
                    );
                    // A narrow screen: the menu is as wide as the room and scrolls.
                    final room = _size.width - pad.left - pad.right;
                    final size = Size(math.min(full.width, room), full.height);
                    final at = _menuAt(box, pad, size);
                    return Positioned(
                      left: at.dx,
                      top: at.dy,
                      width: size.width,
                      child: SelectionMenu(
                        edit: edit,
                        strokes: strokes,
                        ratioLock: _ratioLock,
                        onRatioLock: () =>
                            setState(() => _ratioLock = !_ratioLock),
                        onScaleUp: () => _step(_XKind.scale, 1.25),
                        onScaleDown: () => _step(_XKind.scale, 0.8),
                        onRotate90: () => _step(_XKind.rotate),
                        onCopy: _copy,
                        onColor: _pickColor,
                        onWidth: _pickWidth,
                        onCut: _cut,
                        onDelete: _delete,
                        onLink: _editLink,
                        linked: _selLink() != null,
                        resizable: resizable,
                        onMoveLayer: _isCanvas && layered
                            ? _moveSelToLayer
                            : null,
                      ),
                    );
                  },
                ),
              if (_te != null && page != null && _vp != null)
                ..._editOverlay(pad, keyboard),
              Positioned(
                top: pad.top + gap,
                left: pad.left + gap,
                right: pad.right + gap,
                child: Builder(
                  builder: (context) {
                    final left = _Corner(
                      tooltip: l10n.backToLibrary,
                      // Always through PopScope, so the queue drains.
                      onBack: () => Navigator.of(context).maybePop(),
                      resetTooltip: l10n.canvasRotateReset,
                      onReset: isCanvas && _viewRot != 0
                          ? () => setState(() => _viewRot = 0)
                          : null,
                      canUndo: !readOnly && !locked && _history.undoDepth > 0,
                      canRedo: !readOnly && !locked && _history.redoDepth > 0,
                      onUndo: _undo,
                      onRedo: _redo,
                    );
                    final right = _MoreMenu(
                      noteId: widget.note.noteId,
                      percent: ((_vp?.scale ?? 1) * 100).round(),
                      canZoomOut: (_vp?.scale ?? 1) > _minZoom + 1e-9,
                      canZoomIn: (_vp?.scale ?? 1) < PageViewport.zoomMax,
                      onZoomOut: () => _zoomBy(1 / _zoomStep),
                      onZoomIn: () => _zoomBy(_zoomStep),
                      onFitWidth: () => _goTo(_fitWidthHere(), _Fit.width),
                      onFitPage: () => _goTo(_laidOut(_Fit.page), _Fit.page),
                      viewMode: viewMode,
                      phone: phone,
                      onViewMode: (f) => ref
                          .read(pageViewModeProvider.notifier)
                          .set(f(ref.read(pageViewModeProvider))),
                      menu: _menu,
                      onPages: _openPages,
                      onVersionHistory: readOnly || receiving
                          ? null
                          : _openHistory,
                      onExport: _openExport,
                      onLayers: readOnly || receiving || !isCanvas
                          ? null
                          : _openLayers,
                      canvas: isCanvas,
                      onExportPng: _exportPng,
                      onToolVisibility: () => showToolVisibilityPanel(
                        context,
                        left: ref.read(leftHandedProvider),
                      ),
                    );
                    // Left-handed: the corner bundles swap sides.
                    final lefty = ref.watch(leftHandedProvider);
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: lefty
                          ? [right, const Spacer(), left]
                          : [left, const Spacer(), right],
                    );
                  },
                ),
              ),
              if (_layersOpen && isCanvas) _layerPanelOverlay(shown, win, pad),
              if (keyboard <= 0 &&
                  !dragging &&
                  ref.watch(hintsProvider).contains(Hint.penEdit))
                _penHint(shown, win, pad),
              Positioned(
                left: 0,
                right: 0,
                top:
                    (ref.read(toolbarPosProvider).dock == ToolbarDock.top
                        ? shown.bottom
                        : pad.top) +
                    KkjTokens.spacing2,
                child: IgnorePointer(
                  child: ValueListenableBuilder<String?>(
                    valueListenable: _gvLabel,
                    builder: (context, v, _) => v == null
                        ? const SizedBox.shrink()
                        : Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: KkjTokens.spacing3,
                                vertical: KkjTokens.spacing2,
                              ),
                              decoration: BoxDecoration(
                                color: Kk.colorSurfaceSunken,
                                borderRadius: BorderRadius.circular(
                                  KkjLight.componentsBadgeRounded,
                                ),
                              ),
                              child: Semantics(
                                // Announced politely once, when the touch ends.
                                liveRegion: true,
                                label: _gvAnnounce,
                                excludeSemantics: true,
                                child: Text(
                                  v,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(color: Kk.colorInkPrimary),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
              if (dragging)
                for (final d in snapOrder)
                  Positioned.fromRect(
                    rect: dockRect(
                      d,
                      d == ToolbarDock.left || d == ToolbarDock.right
                          ? _barSize(true, win, pad)
                          : _barSize(
                              false,
                              win,
                              pad,
                              inRow: _topFits(win, pad),
                            ),
                      win,
                      d == ToolbarDock.left || d == ToolbarDock.right
                          ? _vIn(pad)
                          : pad,
                    ),
                    child: SnapOutline(
                      key: ValueKey(d),
                      highlighted: _dragNear == d,
                    ),
                  ),
              // Hidden while the keyboard is open.
              if (keyboard <= 0 &&
                  ref.watch(isCanvas ? canvasPuckProvider : notePuckProvider))
                _puck(win, canEdit: !readOnly && !locked)
              else if (keyboard <= 0)
                AnimatedPositioned(
                  duration: dragging || MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : KkjLight.componentsPenSlotSelectedDuration,
                  curve: Curves.easeOut,
                  left: shown.left,
                  top: shown.top,
                  onEnd: _pushExclusion,
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onKeyEvent: _key,
                    child: PenToolbar(
                      key: _toolbarKey,
                      // Only the shown slots; the callbacks map back to the
                      // indexes of the whole list.
                      slots: [for (final i in shownSlots) _pens[i]],
                      selectedSlot: math.max(0, shownSlots.indexOf(_penIndex)),
                      splitExtent: _isSplit
                          ? _splitExtent(
                              tbPos.vertical,
                              win,
                              pad,
                              tbPos.dock == ToolbarDock.top && !wrapped,
                            )
                          : null,
                      hidden: {
                        for (final id in otherTools)
                          if (_isOff(id)) id,
                      },
                      vertical: tbPos.vertical,
                      fromRight:
                          tbPos.dock == ToolbarDock.right ||
                          (tbPos.dock == ToolbarDock.float && tbPos.x > 0.5),
                      // Room left by the corner (48), the menu (96) and the
                      // controls that never shrink.
                      maxSlotsWidth: tbPos.vertical
                          ? double.infinity
                          : _maxSlots(
                              false,
                              win,
                              pad,
                              tbPos.dock == ToolbarDock.top && !wrapped,
                            ),
                      maxSlotsExtent: tbPos.vertical
                          ? _maxSlots(true, win, pad, false)
                          : null,
                      handleKey: _handleKey,
                      onHandleTap: _positionMenu,
                      onHandleLongPressStart: _dragStart,
                      onHandleLongPressMoveUpdate: _dragMove,
                      onHandleLongPressEnd: _dragEnd,
                      onHandleLongPressCancel: _dragCancel,
                      onSlotTap: (i) => _slotTap(shownSlots[i]),
                      addKey: _addBtn,
                      onAdd: _isSplit && _pens.length >= maxSplitPens
                          ? null
                          : _addSlot,
                      // Null in split: the list's own semantic move actions
                      // would reorder the legacy slots.
                      onMove: _isSplit
                          ? null
                          : (from, to) =>
                                _slots.move(shownSlots[from], shownSlots[to]),
                      eraserSelected: _tool == _Tool.eraser,
                      eraserMode: ref.watch(eraserSettingsProvider).mode,
                      eraserKey: _eraserBtn,
                      onEraser: _eraserTap,
                      lassoSelected: _tool == _Tool.lasso,
                      onLasso: () => _setTool(_Tool.lasso),
                      textSelected: _tool == _Tool.text,
                      onText: () => _setTool(_Tool.text),
                      shapeSelected: _tool == _Tool.shape,
                      shapeKey: _shapeBtn,
                      onShape: readOnly || receiving || locked
                          ? null
                          : _shapeTap,
                      fillSelected: _tool == _Tool.fill,
                      fillKey: _fillBtn,
                      onFill: readOnly || receiving || locked
                          ? null
                          : _fillBtnTap,
                      eyedropperSelected: _tool == _Tool.pick,
                      eyedropperKey: _pickBtn,
                      onEyedropper: _pickBtnTap,
                      onImage: readOnly || receiving || locked
                          ? null
                          : _chooseImage,
                      laserSelected: _tool == _Tool.laser,
                      laserKey: _laserBtn,
                      onLaser: _laserTap,
                      stickySelected: _tool == _Tool.sticky,
                      onSticky: readOnly || receiving || locked
                          ? null
                          : () => _setTool(_Tool.sticky),
                      slotFocus: _slotFocus,
                      toolsPopup: _toolsPopup,
                      toolsKey: _toolsBtn,
                      leftHanded: ref.watch(leftHandedProvider),
                      canUndo: !readOnly && !locked && _history.undoDepth > 0,
                      canRedo: !readOnly && !locked && _history.redoDepth > 0,
                      onUndo: _undo,
                      onRedo: _redo,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// `editor-corner`: the back arrow alone.
class _Corner extends StatelessWidget {
  const _Corner({
    required this.tooltip,
    required this.onBack,
    this.resetTooltip,
    this.onReset,
    this.canUndo = false,
    this.canRedo = false,
    this.onUndo,
    this.onRedo,
  });

  final String tooltip;
  final VoidCallback onBack;
  final bool canUndo, canRedo;
  final VoidCallback? onUndo, onRedo;

  /// Canvas only, while the view is turned: puts it upright again.
  final String? resetTooltip;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget history(IconData icon, String tip, VoidCallback? fn) => IconButton(
      tooltip: tip,
      constraints: const BoxConstraints(
        minWidth: _toolbarHeight,
        minHeight: _toolbarHeight,
      ),
      style: cornerButtonStyle,
      padding: EdgeInsets.zero,
      iconSize: 18,
      disabledColor: Kk.colorInkDisabled,
      icon: Icon(icon),
      onPressed: fn,
    );
    return DecoratedBox(
      decoration: _cornerDecoration,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: tooltip,
            constraints: const BoxConstraints(
              minWidth: _toolbarHeight,
              minHeight: _toolbarHeight,
            ),
            style: cornerButtonStyle,
            padding: EdgeInsets.zero,
            iconSize: 18,
            icon: const Icon(Icons.arrow_back),
            onPressed: onBack,
          ),
          history(Icons.undo, l10n.undo, canUndo ? onUndo : null),
          history(Icons.redo, l10n.redo, canRedo ? onRedo : null),
          if (onReset != null)
            IconButton(
              tooltip: resetTooltip,
              constraints: const BoxConstraints(
                minWidth: _toolbarHeight,
                minHeight: _toolbarHeight,
              ),
              style: cornerButtonStyle,
              padding: EdgeInsets.zero,
              iconSize: 18,
              icon: const Icon(Icons.screen_rotation_alt),
              onPressed: onReset,
            ),
        ],
      ),
    );
  }
}

ShapeDecoration get _cornerDecoration => ShapeDecoration(
  color: Kk.componentsEditorCornerBackground,
  shape: StadiumBorder(
    side: BorderSide(color: Kk.componentsEditorCornerBorder),
  ),
);

/// Top-right `editor-corner`: the overflow button and its zoom menu
/// ([-] [N%] [+] stays open; the fit items close it).
class _MoreMenu extends StatelessWidget {
  const _MoreMenu({
    required this.noteId,
    required this.percent,
    required this.canZoomOut,
    required this.canZoomIn,
    required this.onZoomOut,
    required this.onZoomIn,
    required this.onFitWidth,
    required this.onFitPage,
    required this.viewMode,
    required this.phone,
    required this.onViewMode,
    required this.menu,
    required this.onVersionHistory,
    required this.onExport,
    required this.onPages,
    required this.onLayers,
    required this.onToolVisibility,
    this.canvas = false,
    this.onExportPng,
  });

  final VoidCallback onToolVisibility;

  final bool canvas; // no page items, PNG export (Story 33.4)
  final VoidCallback? onExportPng;

  final VoidCallback onPages;
  final VoidCallback? onLayers;
  final MenuController menu;

  final PageViewMode viewMode;
  final bool phone;
  final ValueChanged<PageViewMode Function(PageViewMode)> onViewMode;

  final String noteId;
  final int percent;
  final bool canZoomOut, canZoomIn;
  final VoidCallback onZoomOut, onZoomIn, onFitWidth, onFitPage;
  final VoidCallback? onVersionHistory;
  final VoidCallback onExport;

  static const _hit = BoxConstraints(
    minWidth: KkjTokens.spacingHitMinAndroid,
    minHeight: KkjTokens.spacingHitMinAndroid,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const item = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(
        Size(KkjTokens.spacingHitMinAndroid, KkjTokens.spacingHitMinAndroid),
      ),
    );
    return DecoratedBox(
      decoration: _cornerDecoration,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SyncIndicator(noteId: noteId),
          if (!canvas)
            ViewOptionsButton(
              mode: viewMode,
              phone: phone,
              onChanged: onViewMode,
            ),
          if (!canvas)
            IconButton(
              tooltip: l10n.pageOverviewOpen,
              constraints: const BoxConstraints(
                minWidth: _toolbarHeight,
                minHeight: _toolbarHeight,
              ),
              style: cornerButtonStyle,
              padding: EdgeInsets.zero,
              iconSize: 18,
              icon: const Icon(Icons.grid_view),
              onPressed: onPages,
            ),
          if (onLayers != null)
            IconButton(
              tooltip: l10n.layers,
              constraints: const BoxConstraints(
                minWidth: _toolbarHeight,
                minHeight: _toolbarHeight,
              ),
              style: cornerButtonStyle,
              padding: EdgeInsets.zero,
              iconSize: 18,
              icon: const Icon(Icons.layers_outlined),
              onPressed: onLayers,
            ),
          MenuAnchor(
            controller: menu,
            style: MenuStyle(
              backgroundColor: WidgetStatePropertyAll(
                Kk.componentsPopoverBackground,
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    KkjLight.componentsPopoverRounded,
                  ),
                ),
              ),
            ),
            menuChildren: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.zoomOut,
                    constraints: _hit,
                    icon: const Icon(Icons.remove),
                    disabledColor: Kk.colorInkDisabled,
                    onPressed: canZoomOut ? onZoomOut : null,
                  ),
                  Semantics(
                    container: true,
                    label: l10n.zoomLevel(percent),
                    excludeSemantics: true,
                    child: SizedBox(
                      width: 56,
                      height: KkjTokens.spacingHitMinAndroid,
                      child: Center(child: Text('$percent%')),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.zoomIn,
                    constraints: _hit,
                    icon: const Icon(Icons.add),
                    disabledColor: Kk.colorInkDisabled,
                    onPressed: canZoomIn ? onZoomIn : null,
                  ),
                ],
              ),
              MenuItemButton(
                style: item,
                onPressed: onFitWidth,
                child: Text(l10n.fitWidth),
              ),
              MenuItemButton(
                style: item,
                onPressed: onFitPage,
                child: Text(l10n.fitPage),
              ),
              MenuItemButton(
                style: item,
                onPressed: onToolVisibility,
                child: Text(l10n.toolVisibilityTitle),
              ),
              const Divider(height: 1),
              MenuItemButton(
                style: item,
                onPressed: onVersionHistory,
                child: Text(l10n.versionHistory),
              ),
              MenuItemButton(
                style: item,
                onPressed: canvas ? onExportPng : onExport,
                child: Text(canvas ? l10n.exportPngMenu : l10n.exportMenu),
              ),
            ],
            builder: (context, controller, _) => IconButton(
              tooltip: l10n.moreMenu,
              constraints: const BoxConstraints(
                minWidth: _toolbarHeight,
                minHeight: _toolbarHeight,
              ),
              style: cornerButtonStyle,
              padding: EdgeInsets.zero,
              iconSize: 18,
              icon: const Icon(Icons.more_horiz),
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
            ),
          ),
        ],
      ),
    );
  }
}

/// The overview's view of this editor (Story 6.2, 6.4): every change goes
/// through the editor's history and save queue.
class _OverviewHost implements PageOverviewHost {
  _OverviewHost(this.s);
  final _NoteEditorState s;

  @override
  List<Map<String, dynamic>> get pages => s._pages;
  @override
  int get current => s._ovIndex;
  @override
  Set<String> get conflicted => {
    for (final p in s._pages)
      if (s._history.isLocked(p['id'] as String?)) p['id'] as String,
  };
  @override
  Listenable get changes => s._tick;
  @override
  PdfPages? get pdf => s._pdf;
  @override
  int get undoDepth => s._history.undoDepth;
  @override
  void undo() {
    s._ovDirty = true;
    s._replay(true);
  }

  String? _do(Map<String, dynamic> op) {
    final err = s._pageOp(op);
    if (err == null) s._ovDirty = true;
    return err;
  }

  @override
  String? addPage(int index) => _do({'op': 'addPage', 'index': index});

  /// What brings deleted pages back, newest last. Not the note's history and
  /// not saved: it ends with the overview (Story 6.4).
  final _deleted = <Map<String, dynamic>>[];

  @override
  int get deletedDepth => _deleted.length;

  @override
  String? deletePages(List<String> ids) {
    final cur = s._ovCur;
    s._ovAfterDelete(ids.toSet());
    final err = s._pageOp({'op': 'deletePage', 'pageIds': ids}, record: false);
    if (err != null) {
      s._ovCur = cur;
      return err;
    }
    s._ovDirty = true;
    _deleted.add(s._history.lastInverse!);
    // The pen and tool undo must not reach into pages that are gone.
    s._history.adopt(s._history.note, ids.toSet());
    s._tick.value++;
    return null;
  }

  @override
  String? undeletePages() {
    if (_deleted.isEmpty) return null;
    final err = s._pageOp(_deleted.last, record: false);
    if (err == null) {
      _deleted.removeLast();
      s._ovDirty = true;
    }
    return err;
  }

  @override
  String? addCustomPage(int index, String asset) {
    final pages = s._pages;
    final ref = pages[index > 0 ? index - 1 : 0];
    return _do({
      'op': 'insertPages',
      'items': [
        {
          'index': index,
          'page': {
            'id': newId(),
            'width': ref['width'],
            'height': ref['height'],
            'background': {'type': 'custom', 'asset': asset},
            'rev': '',
            'seq': 0,
            'editedAt': '',
            'editedBy': '',
            'elements': <Object?>[],
          },
        },
      ],
    });
  }

  @override
  String? addDiaryPage(int index, String asset, Map<String, Object?> paper) =>
      _do({
        'op': 'insertPages',
        'items': [
          {
            'index': index,
            'page': {
              'id': newId(),
              'width': paper['width'],
              'height': paper['height'],
              'background': {
                'type': 'pdf',
                'asset': asset,
                for (final k in const ['page', 'box', 'rotate', 'userUnit'])
                  k: paper[k],
              },
              'rev': '',
              'seq': 0,
              'editedAt': '',
              'editedBy': '',
              'elements': <Object?>[],
            },
          },
        ],
      });

  @override
  String? duplicatePages(List<String> ids) =>
      _do({'op': 'duplicatePage', 'pageIds': ids});

  @override
  String? movePages(List<String> ids, int index) =>
      _do({'op': 'movePages', 'pageIds': ids, 'index': index});

  @override
  String? setBackground(List<String> ids, String background) => _do({
    'op': 'setPageBackground',
    'items': [
      for (final id in ids) {'pageId': id, 'background': background},
    ],
  });

  @override
  String? setPaper(List<String> ids, String paper) => _do({
    'op': 'setPaper',
    'items': [
      for (final id in ids) {'pageId': id, 'paper': paper},
    ],
  });

  @override
  String? setOrientation(String id, String orientation) => _do({
    'op': 'setPageOrientation',
    'pageId': id,
    'orientation': orientation,
  });
}

/// Story 5.13: three fingers that land within [_secondFinger] of the first
/// and then travel mostly sideways. Touch only; a stylus, a fourth finger or
/// a late third finger turns it off until every finger is up.
class _ThreeTouch {
  final _start = <int, Offset>{};
  final _now = <int, Offset>{};
  Duration _first = Duration.zero;
  bool _armed = false, _dead = false;
  bool fired = false; // noteMove fires once per touch
  String axis = 'none'; // gestures.axis, locked once per touch
  double lockDy = 0; // mean dy when the axis locked

  int get count => _start.length;

  /// True when this finger arms the touch. [counts] are the finger counts
  /// (3, 4) that have a gesture bound; none bound arms nothing.
  bool down(int id, Offset p, Duration t, Set<int> counts) {
    if (_start.isEmpty) {
      _first = t;
      _armed = _dead = fired = false;
      axis = 'none';
    }
    _start[id] = _now[id] = p;
    if (counts.isEmpty || _start.length > counts.reduce(math.max)) {
      _dead = true;
      _armed = false;
    } else if (_start.length >= 3 && !_dead && counts.contains(_start.length)) {
      if (t - _first <= _secondFinger) return _armed = true;
      _dead = true;
    }
    return false;
  }

  void kill() {
    _dead = true;
    _armed = false;
  }

  /// Mean displacement since landing while armed with a bound finger count.
  Offset? move(int id, Offset p, Set<int> counts) {
    if (!_start.containsKey(id)) return null;
    _now[id] = p;
    if (!_armed || !counts.contains(_start.length)) return null;
    var d = Offset.zero;
    for (final k in _start.keys) {
      d += _now[k]! - _start[k]!;
    }
    return d / _start.length.toDouble();
  }

  void release(int id) {
    if (_start.remove(id) == null) return;
    _now.remove(id);
    _armed = false;
    if (_start.isEmpty) _dead = fired = false;
  }
}

/// Isolate entry of the paint bucket (spec/fill.md `fill.region`).
FillOutline _runFill((Uint8List, int, int, int, int, String, int, int) a) =>
    fillRegion(
      rgba: a.$1,
      width: a.$2,
      height: a.$3,
      start: (a.$4, a.$5),
      color: a.$6,
      tolerance: a.$7,
      gap: a.$8,
    );

/// One eyedropper press: the page raster (null until drawn) and the finger.
class _Pick {
  _Pick(this.pointer, this.origin, this.scale, this.w, this.h);
  final int pointer;
  final Offset origin;
  final double scale;
  final int w, h;
  Uint8List? px;
  Future<void>? loaded;
  Offset doc = Offset.zero, screen = Offset.zero;

  /// Pixel under the finger, or null off the page.
  (int, int)? get xy {
    final at = doc - origin;
    final x = (at.dx * scale).floor(), y = (at.dy * scale).floor();
    return x < 0 || y < 0 || x >= w || y >= h ? null : (x, y);
  }

  /// Byte offset of that pixel, or null.
  int? pixel() {
    final p = xy;
    return p == null || px == null ? null : (p.$2 * w + p.$1) * 4;
  }
}

/// The loupe: the pixels around the finger magnified in a circle, and a chip
/// with the colour a release would pick.
class _PickLoupe extends StatelessWidget {
  const _PickLoupe(this.pk);
  final _Pick pk;

  static const _r = 44.0, _cells = 9;

  @override
  Widget build(BuildContext context) {
    final px = pk.px, o = pk.pixel();
    final hex = px == null || o == null
        ? null
        : fillPick(px[o], px[o + 1], px[o + 2], px[o + 3]);
    final up = pk.screen.dy > 2 * _r + 90; // above the finger, else below
    final c = Offset(pk.screen.dx, pk.screen.dy + (up ? -_r - 56 : _r + 56));
    return Stack(
      children: [
        Positioned(
          left: c.dx - _r,
          top: c.dy - _r,
          width: 2 * _r,
          height: 2 * _r,
          child: CustomPaint(painter: _LoupePainter(pk)),
        ),
        Positioned(
          left: c.dx - 40,
          top: c.dy + (up ? _r + 4 : -_r - 28),
          width: 80,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.black26),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: hex == null
                          ? Colors.transparent
                          : Color(
                              int.parse('ff${hex.substring(1)}', radix: 16),
                            ),
                      border: Border.all(color: Colors.black38),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  hex ?? '--',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black87,
                    decoration: TextDecoration.none,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Ring showing the area the eraser covers (page width * zoom) at [at].
class _EraserCursorPainter extends CustomPainter {
  _EraserCursorPainter(this.at, this.radius) : super(repaint: at);
  final ValueNotifier<Offset?> at;
  final double Function() radius;

  @override
  void paint(Canvas canvas, Size size) {
    final c = at.value;
    if (c == null) return;
    final r = radius();
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.black87,
    );
  }

  @override
  bool shouldRepaint(_EraserCursorPainter old) => true;
}

class _LoupePainter extends CustomPainter {
  _LoupePainter(this.pk);
  final _Pick pk;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final px = pk.px, p = pk.xy;
    if (px != null && p != null) {
      const n = _PickLoupe._cells;
      final cell = size.width / n;
      for (var j = 0; j < n; j++) {
        for (var i = 0; i < n; i++) {
          final x = p.$1 + i - n ~/ 2, y = p.$2 + j - n ~/ 2;
          if (x < 0 || y < 0 || x >= pk.w || y >= pk.h) continue;
          final o = (y * pk.w + x) * 4;
          canvas.drawRect(
            Rect.fromLTWH(i * cell, j * cell, cell, cell),
            Paint()
              ..color = Color.fromARGB(px[o + 3], px[o], px[o + 1], px[o + 2]),
          );
        }
      }
      canvas.drawRect(
        Rect.fromCenter(center: c, width: cell, height: cell),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.black,
      );
    }
    canvas.restore();
    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.black54,
    );
  }

  @override
  bool shouldRepaint(_LoupePainter old) => true;
}
