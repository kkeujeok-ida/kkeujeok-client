// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get productName => 'Kkeujeok';

  @override
  String get library => 'Notes';

  @override
  String get viewLabel => 'View';

  @override
  String get viewList => 'list';

  @override
  String get viewGrid => 'grid';

  @override
  String get viewSmall => 'Small';

  @override
  String get viewStandard => 'Standard';

  @override
  String get viewLarge => 'Large';

  @override
  String get sortNameAsc => 'Name (A-Z)';

  @override
  String get sortNameDesc => 'Name (Z-A)';

  @override
  String get sortCreatedDesc => 'Created (newest first)';

  @override
  String get sortCreatedAsc => 'Created (oldest first)';

  @override
  String get sortEditedDesc => 'Edited (newest first)';

  @override
  String get sortEditedAsc => 'Edited (oldest first)';

  @override
  String get settings => 'Settings';

  @override
  String get openSidebar => 'Open menu';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'Follow system settings';

  @override
  String get languageKo => '한국어';

  @override
  String get languageEn => 'English';

  @override
  String get theme => 'Theme';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeAllDark => 'All Dark';

  @override
  String get leftHanded => 'Left-handed';

  @override
  String get straighten => 'Straighten lines';

  @override
  String get straightenHint =>
      'Hold the pen still to turn the stroke into a straight line';

  @override
  String get smooth => 'Smooth strokes';

  @override
  String get smoothOff => 'Off';

  @override
  String get pressureCurve => 'Pressure curve';

  @override
  String get pressureCurveSoft => 'Soft';

  @override
  String get pressureCurveNormal => 'Normal';

  @override
  String get pressureCurveFirm => 'Firm';

  @override
  String get pressureCurveGraph =>
      'Pressure curve graph. Tap an empty spot to add a point, drag a point to move it, drag it out of the graph to delete it';

  @override
  String get pressureCurveIn => 'Selected point horizontal (pressure in)';

  @override
  String get pressureCurveOut => 'Selected point vertical (pressure out)';

  @override
  String get pressureCurveAdd => 'Add point';

  @override
  String get pressureCurveRemove => 'Delete point';

  @override
  String get pressureCurveReset => 'Reset';

  @override
  String get pressureCurvePad =>
      'Test stroke area. Draw with a pen to try the pressure curve';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get privacyUnavailable => 'The privacy policy address is not set.';

  @override
  String get privacyOpenFailed =>
      'Couldn\'t open the privacy policy. Please try again.';

  @override
  String get signInWithGoogle => 'Sign in with Google';

  @override
  String get signingIn => 'Signing in';

  @override
  String get driveNotice =>
      'Your notes are saved in the Kkeujeok folder of your Google Drive';

  @override
  String get driveDeniedTitle => 'Google Drive access was denied.';

  @override
  String get driveDeniedBody =>
      'To save notes in the Kkeujeok folder of your Google Drive, you need to allow access. Kkeujeok can only see files it created.';

  @override
  String get requestAgain => 'Request again';

  @override
  String get networkError => 'Check your connection and try again';

  @override
  String get retry => 'Try again';

  @override
  String get logOut => 'Log out';

  @override
  String get logOutConfirmTitle => 'Log out?';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get cancel => 'Cancel';

  @override
  String get disconnectTitle => 'Disconnect?';

  @override
  String get disconnectBody =>
      'The note copies and sign-in info on this device will be erased. The note files in your Drive stay as they are.';

  @override
  String get disconnecting => 'Disconnecting';

  @override
  String get disconnectDeleteFailed =>
      'Couldn\'t erase the note copies on this device. Please try again.';

  @override
  String get newNote => 'New note';

  @override
  String get create => 'Create';

  @override
  String get newCanvas => 'New canvas';

  @override
  String get canvasBadge => 'Canvas';

  @override
  String get canvasSize => 'Size';

  @override
  String get canvasWidth => 'Width';

  @override
  String get canvasHeight => 'Height';

  @override
  String get canvasRotateReset => 'Reset rotation';

  @override
  String get canvasAddSize => 'Add current size to my sizes';

  @override
  String get canvasRecentSizes => 'Recent';

  @override
  String get canvasCustomSizes => 'My sizes';

  @override
  String get canvasSwap => 'Swap width and height';

  @override
  String get canvasSizeInvalid => 'Enter a whole number.';

  @override
  String canvasSizeTooSmall(int n) {
    return 'At least $n.';
  }

  @override
  String canvasSizeTooLarge(int n) {
    return 'At most $n.';
  }

  @override
  String get noteTitle => 'Title';

  @override
  String get pageBackground => 'Page background';

  @override
  String get backgroundPlain => 'Plain';

  @override
  String get backgroundLined => 'Lined';

  @override
  String get backgroundGrid => 'Grid';

  @override
  String get backgroundDot => 'Dot';

  @override
  String get pageOrientation => 'Page orientation';

  @override
  String get orientationPortrait => 'Portrait';

  @override
  String get orientationLandscape => 'Landscape';

  @override
  String get noteSaveFailed => 'Couldn\'t save to this device.';

  @override
  String get cannotOpen => 'Can\'t open';

  @override
  String get addNote => 'Create new';

  @override
  String get closeMenu => 'Close menu';

  @override
  String get loadFailed => 'Couldn\'t load your notes';

  @override
  String get backToLibrary => 'Back to library';

  @override
  String penSlotLabel(String color, String width) {
    return 'Pen, $color, width $width';
  }

  @override
  String get colorBlack => 'Black';

  @override
  String get colorBlue => 'Blue';

  @override
  String get colorYellow => 'Yellow';

  @override
  String get colorCustom => 'Custom';

  @override
  String highlighterSlotLabel(String color, String width) {
    return 'Highlighter, $color, width $width';
  }

  @override
  String get addPenSlot => 'Add pen slot';

  @override
  String get deletePenSlot => 'Delete tool';

  @override
  String get penSlotDeleted => 'Tool deleted';

  @override
  String get moveSlotEarlier => 'Move earlier';

  @override
  String get moveSlotLater => 'Move later';

  @override
  String get scrollSlotsBack => 'Show earlier slots';

  @override
  String get scrollSlotsForward => 'Show later slots';

  @override
  String pageSemantics(int n, int total, String orientation) {
    return 'Page $n of $total, $orientation';
  }

  @override
  String get handwriting => 'Handwriting';

  @override
  String get strokeNotAdded => 'Couldn\'t add the stroke.';

  @override
  String get undo => 'Undo';

  @override
  String get redo => 'Redo';

  @override
  String get historyNotApplied => 'Couldn\'t apply that change.';

  @override
  String get moreMenu => 'More';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String zoomLevel(int percent) {
    return 'Zoom $percent%';
  }

  @override
  String get fitWidth => 'Fit width';

  @override
  String get fitPage => 'Fit page';

  @override
  String get penEditTitle => 'Pen';

  @override
  String get usePressure => 'Use pressure';

  @override
  String get lineDrawOn => 'Straight lines on';

  @override
  String get lineDraw => 'Draw straight lines';

  @override
  String get syncLogExport => 'Export sync log';

  @override
  String get syncLogExportFailed => 'Couldn\'t export the log';

  @override
  String get penDiagTitle => 'Pen input diagnostic';

  @override
  String get penDiagHint =>
      'Touch, press the pen button, or use the eraser end inside the box below.';

  @override
  String get penDiagEmpty => 'No events yet';

  @override
  String get penDiagCopy => 'Copy events';

  @override
  String get penDiagCopied => 'Copied';

  @override
  String get drivePreparing => 'Preparing Drive';

  @override
  String get rootMissingTitle => 'Can\'t find the Kkeujeok folder in Drive';

  @override
  String get rootMissingBody =>
      'The folder was deleted or is in the trash. If you create a new one, the notes on this device are uploaded again. You can keep writing in the meantime.';

  @override
  String get rootMissingCreate => 'Create new';

  @override
  String get rootMissingLater => 'Later';

  @override
  String get rootMissingSignOut => 'Log out';

  @override
  String get driveReauth => 'Please sign in again';

  @override
  String get driveReauthAction => 'Sign in again';

  @override
  String get drivePrepareFailed => 'Couldn\'t prepare Drive';

  @override
  String get receiving => 'Receiving';

  @override
  String get receivingLatest => 'Receiving the latest version';

  @override
  String get scanningNotes => 'Checking your notes';

  @override
  String get accountMismatchTitle => 'Signed in with a different account';

  @override
  String accountMismatchBody(String email, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '1 change',
    );
    return 'Account $email has $_temp0 that weren\'t sent.';
  }

  @override
  String accountMismatchBodyUnknown(String email) {
    return 'Couldn\'t check whether account $email has changes that weren\'t sent. Discarding may lose them.';
  }

  @override
  String get accountMismatchBack => 'Go back to the previous account';

  @override
  String get accountMismatchDownload => 'Save as files';

  @override
  String accountMismatchDiscard(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '1 change',
    );
    return 'Discard $_temp0 from the previous account';
  }

  @override
  String get accountMismatchDiscardUnknown =>
      'Discard changes from the previous account';

  @override
  String get discardAgain => 'Press again to discard';

  @override
  String get accountMismatchDownloadFailed =>
      'Couldn\'t save the files. Please try again.';

  @override
  String get accountMismatchDownloadNone => 'There are no notes to save.';

  @override
  String accountMismatchDownloadSkipped(int skipped, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total notes',
      one: '1 note',
    );
    return 'Couldn\'t save $skipped of $_temp0.';
  }

  @override
  String get accountClearFailed =>
      'Couldn\'t erase the previous account\'s note copies. Please try again.';

  @override
  String get unsentLogoutTitle => 'Changes weren\'t sent';

  @override
  String unsentLogoutBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes weren\'t',
      one: '1 change wasn\'t',
    );
    return '$_temp0 sent. If you log out, they will be lost.';
  }

  @override
  String get unsentLogoutBodyUnknown =>
      'Couldn\'t check for changes that weren\'t sent. If you log out, they may be lost.';

  @override
  String get unsentLogoutConfirm => 'Discard and log out';

  @override
  String unsentDisconnectLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes weren\'t',
      one: '1 change wasn\'t',
    );
    return '$_temp0 sent.';
  }

  @override
  String get unsentDisconnectLineUnknown =>
      'Couldn\'t check for changes that weren\'t sent.';

  @override
  String get unsentDisconnectConfirm => 'Discard and disconnect';

  @override
  String get syncStateSaved => 'Saved';

  @override
  String get syncStatePending => 'Waiting to save';

  @override
  String get syncStateOffline => 'Offline · Kept on this device';

  @override
  String get syncBadgeOffline => 'Offline';

  @override
  String get syncStateSaving => 'Saving';

  @override
  String get syncStateReceiving => 'Getting the latest';

  @override
  String get syncStateTwoVersions => 'Two versions';

  @override
  String get syncStateNotSaved => 'Not saved';

  @override
  String syncIndicatorLabel(String state) {
    return 'Sync status: $state. More details';
  }

  @override
  String get syncDescSaved => 'All changes are saved to Drive.';

  @override
  String get syncDescPending => 'Saving to Drive soon.';

  @override
  String get syncDescOffline =>
      'You\'re offline. Changes are kept on this device and saved when you\'re connected.';

  @override
  String get syncDescSaving => 'Saving to Drive.';

  @override
  String get syncDescReceiving =>
      'Getting the latest version from another device.';

  @override
  String get syncDescTwoVersions => 'A page was changed on two devices.';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncErrorBody =>
      'Changes are kept on this device. Try again or export the sync log.';

  @override
  String get syncQuotaBody =>
      'Drive is out of space. Changes are kept on this device.';

  @override
  String get syncManageDrive => 'Manage Drive storage';

  @override
  String get syncOpenFailed => 'Couldn\'t open the page.';

  @override
  String get syncReauthBanner =>
      'Your sign-in expired. Changes are kept on this device.';

  @override
  String get close => 'Close';

  @override
  String get deletedBanner => 'This note was deleted on another device.';

  @override
  String get deletedRevive => 'Bring it back';

  @override
  String get revivedSnack =>
      'This note was deleted on another device but had changes not sent yet, so it was brought back.';

  @override
  String get newVersionBanner =>
      'This note was made in a newer version. Update the app to edit it.';

  @override
  String get cannotOpenBody =>
      'This note file cannot be read. The file was left as it is.';

  @override
  String get cannotOpenViewInDrive => 'View in Drive';

  @override
  String get cannotOpenDownload => 'Download as file';

  @override
  String get conflictBanner =>
      'You edited this page on another device too. It is read-only until you choose.';

  @override
  String get conflictBannerDeleted =>
      'A page was deleted on another device. This device\'s version is kept until you choose.';

  @override
  String get conflictResolveAction => 'Resolve';

  @override
  String get conflictReadOnlyBlocked => 'This page is read-only.';

  @override
  String conflictFound(int n) {
    return 'Page $n was edited on both devices. It is read-only until you choose.';
  }

  @override
  String conflictFoundDeleted(int n) {
    return 'Page $n was deleted on another device. This device\'s version is kept until you choose.';
  }

  @override
  String get conflictPageSemantics => 'Read-only, page edited on both devices';

  @override
  String get conflictNotificationTitle => 'A page was edited on both devices';

  @override
  String get conflictNotificationChannel => 'Conflicts';

  @override
  String get syncNotificationTitle => 'Syncing';

  @override
  String get syncNotificationChannel => 'Sync';

  @override
  String get conflictSheetTitle => 'Pages edited on both devices';

  @override
  String conflictSheetProgress(int page, int i, int total) {
    return 'Page $page · $i/$total';
  }

  @override
  String get conflictPrev => 'Previous page';

  @override
  String get conflictNext => 'Next page';

  @override
  String get conflictQuestion => 'Which one do you want to keep?';

  @override
  String get conflictTagThis => 'This device';

  @override
  String get conflictTagOther => 'Other device';

  @override
  String get conflictMoreRecent => 'Newer';

  @override
  String conflictEditedAt(String device, String time) {
    return '$device · $time';
  }

  @override
  String get conflictKeepThis => 'This device version';

  @override
  String get conflictKeepOther => 'Other device version';

  @override
  String get conflictKeepBoth => 'Keep both';

  @override
  String get conflictRecoverNote =>
      'The version you do not keep can be restored from version history for 30 days.';

  @override
  String get conflictLater => 'Decide later';

  @override
  String get conflictDeletedHere => 'Page deleted on this device';

  @override
  String get conflictDeletedOther => 'Page deleted on another device';

  @override
  String get conflictRemovePage => 'Delete page';

  @override
  String get conflictKeepVersion => 'Keep this version';

  @override
  String get conflictRestAllThis => 'Rest: all this device version';

  @override
  String get conflictRestAllOther => 'Rest: all other device version';

  @override
  String conflictRestAllConfirm(int n) {
    return 'Tap again to apply to $n pages';
  }

  @override
  String conflictPreviewSemantics(String tag, int n) {
    return '$tag version of page $n';
  }

  @override
  String conflictResolvedBoth(int n) {
    return 'Page $n: kept both';
  }

  @override
  String conflictResolvedThis(int n) {
    return 'Page $n: kept this device version';
  }

  @override
  String conflictResolvedOther(int n) {
    return 'Page $n: kept the other device version';
  }

  @override
  String conflictResolvedRemove(int n) {
    return 'Page $n: deleted';
  }

  @override
  String conflictResolvedKeep(int n) {
    return 'Page $n: kept';
  }

  @override
  String conflictResolvedAll(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n pages resolved',
      one: '1 page resolved',
    );
    return '$_temp0';
  }

  @override
  String get conflictResolveFailed => 'Could not resolve. Try again.';

  @override
  String get viewOptions => 'View options';

  @override
  String get pagePrev => 'Previous page';

  @override
  String get pageNext => 'Next page';

  @override
  String get viewScroll => 'Scroll';

  @override
  String get viewTurn => 'Page turn';

  @override
  String get viewVertical => 'Vertical';

  @override
  String get viewHorizontal => 'Horizontal';

  @override
  String get viewPages1 => '1 page';

  @override
  String get viewPages2 => '2 pages';

  @override
  String get versionHistory => 'Version history';

  @override
  String get versionHistoryEmpty =>
      'No earlier versions yet. Refresh to check again.';

  @override
  String get versionHistoryRefresh => 'Refresh';

  @override
  String get versionRestoreChanged =>
      'The note changed in the meantime, so nothing was restored. Press again.';

  @override
  String get versionHistoryOffline =>
      'Version history is available once you are connected.';

  @override
  String get versionHistoryFailed => 'Could not load the version history.';

  @override
  String get versionHistoryLoading => 'Loading version history';

  @override
  String get versionTagConflict => 'Version kept from a conflict';

  @override
  String get versionTagBeforeRestore => 'Before restore';

  @override
  String get versionPreviewUnavailable => 'Preview unavailable';

  @override
  String get versionPreviewSemantics => 'Version preview';

  @override
  String get versionRestore => 'Restore this version';

  @override
  String get versionRestoreConfirm => 'Tap again to switch to this version';

  @override
  String get versionRestoring => 'Restoring';

  @override
  String get versionRestored => 'Restored this version';

  @override
  String get versionRestoreFailed =>
      'Could not restore. Try again in a moment.';

  @override
  String get versionRestoreOffline => 'You can restore once you are connected.';

  @override
  String get versionRestoreNotSaved =>
      'Could not save the current state to Drive, so nothing was restored.';

  @override
  String get versionRestorePinFailed =>
      'Could not mark the version before restore, so nothing was restored.';

  @override
  String get versionRestoreUnreadable => 'This version cannot be read.';

  @override
  String get noteDelete => 'Delete';

  @override
  String get noteDeleteBody =>
      'Delete this note? It moves to the trash, where you can restore it.';

  @override
  String get noteDeleteConfirm => 'Delete';

  @override
  String get ratioLock => 'Lock aspect ratio';

  @override
  String get scaleUp => 'Scale up';

  @override
  String get scaleDown => 'Scale down';

  @override
  String get rotate90 => 'Rotate 90°';

  @override
  String get strokeColor => 'Color';

  @override
  String get strokeWidth => 'Thickness';

  @override
  String get copy => 'Copy';

  @override
  String get cut => 'Cut';

  @override
  String get delete => 'Delete';

  @override
  String get paste => 'Paste';

  @override
  String get selectAll => 'Select all';

  @override
  String get lassoTool => 'Lasso';

  @override
  String get shapeTool => 'Shapes';

  @override
  String get shapeTriangle => 'Triangle';

  @override
  String get shapeRect => 'Rectangle';

  @override
  String get shapeCircle => 'Circle';

  @override
  String get shapeLockRatio => 'Lock ratio';

  @override
  String get textTool => 'Text';

  @override
  String get eraserTool => 'Eraser';

  @override
  String get fillTool => 'Paint bucket';

  @override
  String get eyedropperTool => 'Eyedropper';

  @override
  String get stickyTool => 'Sticky note';

  @override
  String get stickyOptions => 'Sticky note options';

  @override
  String get stickyDelete => 'Delete sticky note';

  @override
  String get colorWhite => 'White';

  @override
  String get laserTool => 'Laser pointer';

  @override
  String get laserOptionsTitle => 'Laser pointer settings';

  @override
  String get laserModeTracker => 'Trail';

  @override
  String get laserModePointer => 'Pointer';

  @override
  String get eyedropperTransparent =>
      'That spot is transparent, so the color was not changed.';

  @override
  String get fillColor => 'Color';

  @override
  String get fillOptionsTitle => 'Paint bucket options';

  @override
  String get fillTolerance => 'Tolerance';

  @override
  String get fillGap => 'Close gaps';

  @override
  String get fillSimplified =>
      'The area was too detailed, so its outline was simplified.';

  @override
  String get fillFailed => 'Couldn\'t fill that area.';

  @override
  String get eraserOptionsTitle => 'Eraser options';

  @override
  String get eraserSize => 'Size';

  @override
  String get eraserSizeDecrease => 'Decrease size';

  @override
  String get eraserSizeIncrease => 'Increase size';

  @override
  String get eraserModeStroke => 'Stroke';

  @override
  String get eraserModePartial => 'Partial';

  @override
  String get eraserReturnToPen => 'Return to pen when done erasing';

  @override
  String get eraserAnnounceStroke => 'Erase whole strokes';

  @override
  String get eraserAnnouncePartial => 'Partial erase';

  @override
  String get eraseNotApplied => 'Couldn\'t erase.';

  @override
  String get imageTool => 'Image';

  @override
  String get imageFromGallery => 'Gallery';

  @override
  String get imageFromCamera => 'Camera';

  @override
  String get imageTooLarge => 'Images larger than 10 MB cannot be added.';

  @override
  String get imageUnsupported =>
      'This image format cannot be added. Only JPEG, PNG and WebP work.';

  @override
  String get imageConvertFailed =>
      'The image could not be converted, so it was not added.';

  @override
  String get imageConverted => 'Converted to JPEG and added.';

  @override
  String get imageStoreFailed => 'Could not save the image.';

  @override
  String get imagePermissionTitle => 'Permission needed';

  @override
  String get imagePermissionReason =>
      'Adding a photo needs camera or photo access. Allow it in Settings.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get imageSemantics => 'Image';

  @override
  String get imagePendingSemantics => 'waiting to be saved';

  @override
  String get imageDownloading => 'Downloading image';

  @override
  String get imageDownloadFailed => 'Download failed';

  @override
  String get imageRetry => 'Try again';

  @override
  String get fontSize => 'Font size';

  @override
  String fontSizeValue(String size) {
    return 'Font size $size';
  }

  @override
  String get textColor => 'Text color';

  @override
  String get bold => 'Bold';

  @override
  String get italic => 'Italic';

  @override
  String get on => 'on';

  @override
  String get off => 'off';

  @override
  String get lineSelected =>
      'Line selected. Drag an end handle to change its length and angle.';

  @override
  String get shapeSelected =>
      'Shape selected. Drag a corner handle to resize, the top handle to rotate.';

  @override
  String selectedCount(int n) {
    return '$n selected';
  }

  @override
  String get colorDarkGray => 'Dark gray';

  @override
  String get colorRed => 'Red';

  @override
  String get colorOrange => 'Orange';

  @override
  String get colorGreen => 'Green';

  @override
  String get colorTeal => 'Teal';

  @override
  String get colorIndigo => 'Indigo';

  @override
  String get colorPurple => 'Purple';

  @override
  String get colorPink => 'Pink';

  @override
  String get colorBrown => 'Brown';

  @override
  String get colorSky => 'Sky';

  @override
  String get colorLavender => 'Lavender';

  @override
  String get toolPen => 'Pen';

  @override
  String get toolHighlighter => 'Highlighter';

  @override
  String get toolFountain => 'Fountain pen';

  @override
  String get toolPencil => 'Pencil';

  @override
  String get toolTape => 'Answer tape';

  @override
  String get toolAirbrush => 'Airbrush';

  @override
  String get toolMarker => 'Marker';

  @override
  String get toolPaintbrush => 'Paintbrush';

  @override
  String get toolWatercolor => 'Watercolor';

  @override
  String get toolCrayon => 'Crayon';

  @override
  String get toolCharcoal => 'Charcoal';

  @override
  String get toolSpray => 'Spray';

  @override
  String get tapeClosedSemantics => 'Hidden answer, press to show';

  @override
  String get tapeOpenSemantics => 'Answer shown, press to hide';

  @override
  String kindSlotLabel(String kind, String color, String width) {
    return '$kind, $color, width $width';
  }

  @override
  String get recentColors => 'Recent';

  @override
  String get widthDecrease => 'Decrease thickness';

  @override
  String get widthIncrease => 'Increase thickness';

  @override
  String get colorPickerApply => 'Apply';

  @override
  String get colorPickerCancel => 'Cancel';

  @override
  String get colorHue => 'Hue';

  @override
  String get colorSaturation => 'Saturation';

  @override
  String get colorBrightness => 'Brightness';

  @override
  String customColorSlotLabel(String hex) {
    return 'Custom color $hex';
  }

  @override
  String get toolsButton => 'Tools';

  @override
  String get toolbarStyle => 'Toolbar style';

  @override
  String get toolbarStyleSlots => 'Pen slots';

  @override
  String get toolbarStyleSplit => 'Pens and colors';

  @override
  String get addPen => 'Add pen';

  @override
  String get addPenConfirm => 'Add';

  @override
  String get deletePen => 'Delete pen';

  @override
  String get splitAddColor => 'Add color';

  @override
  String splitColorLabel(String name) {
    return 'Color: $name';
  }

  @override
  String splitWidthLabel(String width) {
    return 'Width $width pt';
  }

  @override
  String splitOpacityLabel(String percent) {
    return 'Opacity $percent';
  }

  @override
  String get toolArea => 'Tool area';

  @override
  String get toolAreaInline => 'Show on toolbar';

  @override
  String get toolAreaPopup => 'Open on tap';

  @override
  String get visibleToolsTitle => 'Tools shown at once';

  @override
  String get visibleToolsLess => 'Show fewer tools';

  @override
  String get visibleToolsMore => 'Show more tools';

  @override
  String get palettePenTitle => 'Pen and highlighter palette';

  @override
  String get paletteAdd => 'Add color';

  @override
  String get paletteReset => 'Reset to default';

  @override
  String get paletteFull => 'A palette holds at most 18 colors.';

  @override
  String paletteEarlier(String color) {
    return 'Move $color earlier';
  }

  @override
  String paletteLater(String color) {
    return 'Move $color later';
  }

  @override
  String paletteRemove(String color) {
    return 'Remove $color';
  }

  @override
  String get penOnlyTitle => 'Write with pen only';

  @override
  String get penOnlyAuto => 'Auto';

  @override
  String get penOnlyOn => 'On';

  @override
  String get penOnlyOff => 'Off';

  @override
  String get toolbarMove => 'Move toolbar';

  @override
  String get dockTop => 'Top';

  @override
  String get dockLeft => 'Left';

  @override
  String get dockRight => 'Right';

  @override
  String get dockBottom => 'Bottom';

  @override
  String toolbarDocked(String place) {
    return 'Toolbar docked: $place';
  }

  @override
  String noteChip(String title, int n, int total) {
    return '$title · $n/$total';
  }

  @override
  String noteBackTo(String title) {
    return 'Back to ‘$title’';
  }

  @override
  String noteOpened(String title) {
    return '‘$title’ opened';
  }

  @override
  String get noteBackUndo => 'Back';

  @override
  String get pageOverviewOpen => 'Pages';

  @override
  String get pageOverviewTitle => 'Pages';

  @override
  String get pageAdd => 'Add page';

  @override
  String get pageSelect => 'Select';

  @override
  String get pageMenu => 'Page menu';

  @override
  String get pageCurrent => 'Current';

  @override
  String get pageConflictBadge => 'Conflict';

  @override
  String pageOutOfBoundsBadge(int n) {
    return '$n elements outside the page';
  }

  @override
  String get pageLandscape => 'landscape';

  @override
  String get pagePortrait => 'portrait';

  @override
  String pageAdded(int n) {
    return 'Page $n added';
  }

  @override
  String pageDeleted(int n) {
    return 'Page $n deleted';
  }

  @override
  String pageDuplicated(int n) {
    return 'Page $n duplicated';
  }

  @override
  String get pageUndo => 'Undo';

  @override
  String get pageDeleteContentConfirm =>
      'Some of these pages have content. Delete them anyway?';

  @override
  String get pageDuplicate => 'Duplicate';

  @override
  String get pageDelete => 'Delete';

  @override
  String get pagePullMore => 'Keep pulling to add a page';

  @override
  String get pagePullRelease => 'Release to add a page';

  @override
  String pageSelected(int count) {
    return '$count selected';
  }

  @override
  String get pageSelectDone => 'Done';

  @override
  String get pageMoveEarlier => 'Move earlier';

  @override
  String get pageMoveLater => 'Move later';

  @override
  String get pageMoveFirst => 'Move to start';

  @override
  String get pageMoveLast => 'Move to end';

  @override
  String pageMoved(int n, int pos) {
    return 'Page $n moved to position $pos';
  }

  @override
  String pagesMoved(int count) {
    return '$count pages moved';
  }

  @override
  String pagesDeleted(int count) {
    return '$count pages deleted';
  }

  @override
  String pagesDuplicated(int count) {
    return '$count pages duplicated';
  }

  @override
  String get pageBackgroundShort => 'Background';

  @override
  String get pageChangeBackground => 'Change background';

  @override
  String get pageToLandscape => 'Make landscape';

  @override
  String get pageToPortrait => 'Make portrait';

  @override
  String pageBackgroundChanged(int n) {
    return 'Page $n background changed';
  }

  @override
  String pagesBackgroundChanged(int count) {
    return 'Background of $count pages changed';
  }

  @override
  String pageTurnedLandscape(int n) {
    return 'Page $n is now landscape';
  }

  @override
  String pageTurnedPortrait(int n) {
    return 'Page $n is now portrait';
  }

  @override
  String get allNotes => 'All notes';

  @override
  String get folderAdd => 'New folder';

  @override
  String folderMenu(String name) {
    return '$name menu';
  }

  @override
  String get folderNewSub => 'New subfolder';

  @override
  String get folderRename => 'Rename';

  @override
  String get folderMove => 'Move';

  @override
  String get folderDelete => 'Delete';

  @override
  String get folderNameLabel => 'Folder name';

  @override
  String get folderNameTooLong =>
      'A folder name can have up to 100 characters.';

  @override
  String get folderSave => 'Save';

  @override
  String get searchHint => 'Search titles';

  @override
  String get searchClear => 'Clear search';

  @override
  String searchNoResults(String q) {
    return 'No notes match ‘$q’';
  }

  @override
  String searchResultCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String get folderEmpty => 'No notes in this folder';

  @override
  String folderDeleteBody(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'This folder and its $n notes go to the app trash.',
      one: 'This folder and its note go to the app trash.',
      zero: 'This folder goes to the app trash.',
    );
    return '$_temp0';
  }

  @override
  String get folderDeleteConfirm => 'Delete';

  @override
  String get folderTopLevel => 'Home';

  @override
  String get folderColor => 'Color';

  @override
  String get folderColorDefault => 'Default';

  @override
  String folderColorOption(int n) {
    return 'Color $n';
  }

  @override
  String folderMoveTitle(String name) {
    return 'Move \"$name\" to';
  }

  @override
  String folderMoved(String name) {
    return 'Moved \"$name\"';
  }

  @override
  String get folderFailed => 'The folder could not be changed.';

  @override
  String get noteRename => 'Rename';

  @override
  String get noteMove => 'Move';

  @override
  String noteMoveTitle(String name) {
    return 'Move \"$name\" to';
  }

  @override
  String noteMoved(String name) {
    return 'Moved to \"$name\"';
  }

  @override
  String get noteTitleTooLong => 'A note title is 100 characters at most.';

  @override
  String get noteActionFailed => 'Could not change the note.';

  @override
  String get noteCover => 'Cover';

  @override
  String get noteChangeCover => 'Change cover';

  @override
  String get coverNone => 'No cover';

  @override
  String coverOptionSelected(String name) {
    return 'Cover, $name, selected';
  }

  @override
  String coverOptionUnselected(String name) {
    return 'Cover, $name';
  }

  @override
  String get exportMenu => 'Export';

  @override
  String get exportPngMenu => 'Export PNG';

  @override
  String get exportPngTitle => 'PNG size';

  @override
  String get exportPngTooLarge =>
      'Too large to export. Make the canvas smaller.';

  @override
  String exportSaved(String name) {
    return 'Saved: $name';
  }

  @override
  String get exportShare => 'Share';

  @override
  String get exportSaveFailed => 'Could not save.';

  @override
  String get exportPngFailed => 'PNG export failed.';

  @override
  String get exportPngBackground => 'Include background';

  @override
  String get exportTitle => 'Export as PDF';

  @override
  String get exportRangeAll => 'All pages';

  @override
  String get exportRangeCurrent => 'Current page';

  @override
  String get exportRangeCustom => 'Page range';

  @override
  String get exportRangeLabel => 'Pages, for example 3-7';

  @override
  String get exportErrEmpty => 'Enter the pages to export.';

  @override
  String get exportErrFormat => 'Use a page number or a range like 3-7.';

  @override
  String get exportErrReversed =>
      'The first page must not come after the last.';

  @override
  String exportErrOutOfRange(int count) {
    return 'Pages must be between 1 and $count.';
  }

  @override
  String get exportStickies => 'Include sticky notes';

  @override
  String get exportStart => 'Export';

  @override
  String exportProgress(int done, int total) {
    return 'Making PDF · $done/$total pages';
  }

  @override
  String get exportFailed => 'Could not make the PDF.';

  @override
  String get exportPdfMissing =>
      'The original PDF has not been downloaded yet, so it cannot be exported.';

  @override
  String get exportAssetMissing =>
      'Some images are not on this device yet. Connect to the internet to download them, then try again.';

  @override
  String get folderParentCard => 'Up one folder';

  @override
  String get folderOpenHint => 'Opens the folder';

  @override
  String get folderDropHint =>
      'Press and hold, then drag onto a folder to move';

  @override
  String get selectCancel => 'Cancel selection';

  @override
  String get selectMove => 'Move selected notes';

  @override
  String get selectDelete => 'Delete selected notes';

  @override
  String notesDeleteBody(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          'Delete these $n notes? They move to the trash, where you can restore them.',
      one: 'Delete this note? It moves to the trash, where you can restore it.',
    );
    return '$_temp0';
  }

  @override
  String notesMoveTitle(int n) {
    return 'Move $n notes to';
  }

  @override
  String notesMoved(int n, String name) {
    return 'Moved $n notes to \"$name\"';
  }

  @override
  String get searchOpen => 'Search';

  @override
  String get pdfImport => 'Import PDF';

  @override
  String pdfImportProgress(int done, int total) {
    return 'Importing PDF · $done/$total pages';
  }

  @override
  String get pdfErrTooLarge => 'PDFs larger than 100 MB cannot be imported.';

  @override
  String get pdfErrTooManyPages =>
      'PDFs longer than 500 pages cannot be imported.';

  @override
  String get pdfErrEncrypted => 'Password-protected PDFs cannot be imported.';

  @override
  String get pdfErrUnreadable => 'This file cannot be read.';

  @override
  String get pdfImportSaveFailed => 'Could not save the PDF as a note.';

  @override
  String get linkEdit => 'Link';

  @override
  String get linkAddress => 'Address';

  @override
  String get linkAddressInvalid =>
      'Enter an address that starts with http:// or https://';

  @override
  String get linkSetAddress => 'Link to address';

  @override
  String get linkToPage => 'Link to page';

  @override
  String linkPage(int n) {
    return 'Page $n';
  }

  @override
  String get linkRemove => 'Remove link';

  @override
  String get linkMoved => 'Went to the linked page';

  @override
  String get linkBack => 'Back';

  @override
  String get linkNotInNote => 'The linked page is not in this note';

  @override
  String get linkConfirm => 'Open this address?';

  @override
  String get linkOpen => 'Open';

  @override
  String get linkOpenFailed => 'Could not open the address';

  @override
  String get pdfDownloading => 'Downloading PDF';

  @override
  String get pdfDownloadFailed => 'Couldn\'t download the PDF';

  @override
  String get pdfPageSemantics => 'PDF page';

  @override
  String get helpTitle => 'Help and gestures';

  @override
  String get helpGesturesHeader => 'Gestures';

  @override
  String get helpOneFinger => 'One finger';

  @override
  String get helpOneFingerBody =>
      'Writes, unless writing with pen only applies. Then it only moves the view, which One-finger scroll in Settings can turn off.';

  @override
  String get helpTwoFingers => 'Two fingers';

  @override
  String get helpTwoFingersBody =>
      'Pinch to zoom and drag to move the view. Once a drag starts, the zoom stays put until you lift your fingers.';

  @override
  String get helpThreeFingers => 'Three fingers';

  @override
  String get helpThreeFingersBody =>
      'Swipe sideways to go to the previous or next note.';

  @override
  String get helpPenButton => 'Pen button or pen end';

  @override
  String get helpPenButtonBody =>
      'Hold the button while writing, or turn the pen around, to erase.';

  @override
  String get helpPenOnlyHeader => 'Write with pen only';

  @override
  String get helpPenOnlyBody =>
      'Auto: once the pen has been seen on this device, fingers no longer write. On: fingers never write. Off: fingers always write. Two fingers still zoom and move the view. Change it in Settings.';

  @override
  String get helpKeysHeader => 'External keyboard';

  @override
  String get helpKeyTools =>
      'P, H, L, E, T: pen, highlighter, lasso, eraser, text. 1 to 9: pick that pen.';

  @override
  String get helpKeyUndo => 'Ctrl+Z: undo. Ctrl+Shift+Z or Ctrl+Y: redo.';

  @override
  String get helpKeyArrows => 'Arrow keys: move the view.';

  @override
  String get tutorialNewNote => 'Create a new note here';

  @override
  String get tutorialFolders => 'Organize notes into folders';

  @override
  String get tutorialSearch => 'Find notes by title';

  @override
  String get tutorialMarket => 'Get papers, covers and brushes here';

  @override
  String get tutorialTools => 'Pick a pen or tool. Tap it again for settings';

  @override
  String get tutorialUndo => 'Undo your last action';

  @override
  String get tutorialPages => 'See and reorder pages';

  @override
  String get tutorialMore => 'View, export and more are here';

  @override
  String get tutorialProducts => 'Browse and tap what you like';

  @override
  String get tutorialProductCard => 'Open an item to get it';

  @override
  String get tutorialUpload => 'Share your own creations';

  @override
  String get tutorialLabel => 'Tutorial';

  @override
  String get tutorialSkip => 'Skip';

  @override
  String get tutorialNext => 'Next';

  @override
  String get tutorialDone => 'Done';

  @override
  String get tutorialReplay => 'Show tutorials again';

  @override
  String gestureValueSize(String v) {
    return '$v pt';
  }

  @override
  String gestureValuePercent(String v) {
    return '$v%';
  }

  @override
  String get trash => 'Trash';

  @override
  String get trashEmpty => 'The trash is empty.';

  @override
  String get trashNoteBanner =>
      'This note is in the trash. Restore it to write in it again.';

  @override
  String get trashRestore => 'Restore';

  @override
  String get trashPurge => 'Delete forever';

  @override
  String get trashPurgeConfirm => 'Tap again to delete forever';

  @override
  String get trashEmptyAction => 'Empty trash';

  @override
  String get trashEmptyConfirm => 'Tap again to delete everything forever';

  @override
  String get trashRestored => 'Restored';

  @override
  String get trashRestoredRoot =>
      'The original folder is gone, so it was restored to the top level';

  @override
  String get trashGone => 'This item is already gone.';

  @override
  String get trashFailed => 'Could not finish. Please try again.';

  @override
  String trashNotes(int n) {
    return '$n notes';
  }

  @override
  String get trashKindNote => 'Note';

  @override
  String get trashKindFolder => 'Folder';

  @override
  String trashItemSemantics(String name, String kind, String date) {
    return '$name, $kind, deleted $date';
  }

  @override
  String trashItemMenu(String name) {
    return '$name menu';
  }

  @override
  String get trashCannotOpen => 'Cannot open';

  @override
  String noteDeleted(String title) {
    return 'Moved \"$title\" to the trash.';
  }

  @override
  String notesDeleted(int n) {
    return 'Moved $n notes to the trash.';
  }

  @override
  String folderDeleted(String name) {
    return 'Moved folder \"$name\" to the trash.';
  }

  @override
  String itemsDeleteBody(int n) {
    return 'Delete $n items? Folders go to the trash with their notes. You can restore them from the trash.';
  }

  @override
  String itemsMoveTitle(int n) {
    return 'Move $n items to';
  }

  @override
  String itemsMoved(int n, String name) {
    return 'Moved $n items to \"$name\"';
  }

  @override
  String itemsDeleted(int n) {
    return 'Moved $n items to the trash.';
  }

  @override
  String get brushCurvePressure => 'Width pressure curve';

  @override
  String get brushCurveSizeTilt => 'Width tilt curve';

  @override
  String get brushCurveOpacityPressure => 'Opacity pressure curve';

  @override
  String get brushCurveOpacityTilt => 'Opacity tilt curve';

  @override
  String get brushCurveDensityPressure => 'Density pressure curve';

  @override
  String get brushWidth => 'Width';

  @override
  String get brushLibrary => 'Brush library';

  @override
  String get brushAdvanced => 'Advanced brush settings';

  @override
  String get brushOpacity => 'Opacity';

  @override
  String get brushTexture => 'Texture';

  @override
  String get brushTexturePlain => 'Plain';

  @override
  String get brushTexturePencil => 'Pencil grain';

  @override
  String get brushTextureNone => 'None';

  @override
  String get brushTextureStamp => 'Pencil stamp';

  @override
  String get brushDensity => 'Density';

  @override
  String get brushTipImage => 'Tip image';

  @override
  String get brushTextureImage => 'Texture image';

  @override
  String get brushImportImage => 'Import image';

  @override
  String get brushImageRemove => 'Remove image';

  @override
  String get brushImageNone => 'None';

  @override
  String get brushImageSet => 'Set';

  @override
  String get brushSpacing => 'Spacing';

  @override
  String get brushScatter => 'Scatter';

  @override
  String get brushRotation => 'Rotation';

  @override
  String get brushSizeJitter => 'Size jitter';

  @override
  String get brushOpacityJitter => 'Opacity jitter';

  @override
  String get brushAngleJitter => 'Angle jitter';

  @override
  String get brushTipScale => 'Tip scale';

  @override
  String get brushTipRotation => 'Tip rotation';

  @override
  String get brushTipFlip => 'Flip';

  @override
  String get brushFlipNone => 'None';

  @override
  String get brushFlipH => 'Left-right';

  @override
  String get brushFlipV => 'Up-down';

  @override
  String get brushFlipHV => 'Both';

  @override
  String get brushTextureScale => 'Texture size';

  @override
  String get brushTextureStrength => 'Texture strength';

  @override
  String get brushStabilizer => 'Stabilizer';

  @override
  String get brushValueDefault => 'Default';

  @override
  String get brushResetDefault => 'Reset to default';

  @override
  String get brushImageUnsupported =>
      'Only PNG and WebP images can be imported.';

  @override
  String get brushImageTooLarge =>
      'Images larger than 2 MB cannot be imported.';

  @override
  String get brushImageTooManyPixels =>
      'Images wider or taller than 1024 px cannot be imported.';

  @override
  String get brushImageUnreadable => 'This image could not be read.';

  @override
  String get brushImageBlank => 'This image has nothing to draw with.';

  @override
  String get brushImageStoreFailed => 'The image could not be saved.';

  @override
  String get tiltCurveGraph =>
      'Tilt curve graph. Tap an empty spot to add a point, move a point with the arrow keys or drag it, drag it out of the graph to delete it';

  @override
  String get tiltCurveIn => 'Tilt';

  @override
  String get tiltCurveOut => 'Effect';

  @override
  String get opacityCurveGraph =>
      'Opacity curve graph. Tap an empty spot to add a point, move a point with the arrow keys or drag it, drag it out of the graph to delete it; drag an end point up or down to flip the curve';

  @override
  String get opacityCurveIn => 'Pressure';

  @override
  String get opacityCurveOut => 'Opacity';

  @override
  String get brushPresets => 'Brush presets';

  @override
  String get brushPresetUse => 'Use';

  @override
  String get brushPresetDelete => 'Delete preset';

  @override
  String get brushPresetName => 'Preset name';

  @override
  String get brushPresetRename => 'Rename preset';

  @override
  String get brushPresetSave => 'Save preset';

  @override
  String get settingsCategoryGeneral => 'General';

  @override
  String get settingsCategoryInput => 'Input and writing';

  @override
  String get settingsCategoryTools => 'Tools';

  @override
  String get settingsCategorySupport => 'Help and diagnostics';

  @override
  String get settingsCategoryDevInfo => 'Developer info';

  @override
  String get devInfoText =>
      'Everything in this app except the server is open source, so you can help improve it by contributing or opening an issue. We would be grateful for feedback by any route: the GitHub link below, email, a Play Store review and so on.';

  @override
  String get devInfoEmail => 'Email';

  @override
  String get devInfoOpenFailed => 'Could not open the link.';

  @override
  String get settingsCategoryAccount => 'Account';

  @override
  String get settingsCategoryGestures => 'Gesture settings';

  @override
  String get oneFingerScroll => 'One-finger scroll';

  @override
  String get oneFingerScrollHint =>
      'Move the view with one finger while writing with pen only';

  @override
  String get gestureTwoPinch => 'Two fingers: pinch';

  @override
  String get gestureTwoDrag => 'Two fingers: drag';

  @override
  String get gestureThreeHorizontal => 'Three fingers: sideways';

  @override
  String get gestureThreeVertical => 'Three fingers: up or down';

  @override
  String get gestureFourHorizontal => 'Four fingers: sideways';

  @override
  String get gestureFourVertical => 'Four fingers: up or down';

  @override
  String get gestureActionZoom => 'Zoom';

  @override
  String get gestureActionPan => 'Move view';

  @override
  String get gestureActionNoteMove => 'Previous / next note';

  @override
  String get gestureActionBrushSize => 'Brush size';

  @override
  String get gestureActionOpacity => 'Opacity';

  @override
  String get gestureActionNone => 'None';

  @override
  String gestureMovedNotice(String action, String from) {
    return '$action moved from \"$from\"';
  }

  @override
  String get gesturesReset => 'Reset gestures to default';

  @override
  String get settingsCategoriesLabel => 'Settings categories';

  @override
  String get settingsSearchLabel => 'Search settings';

  @override
  String get settingsSearchClear => 'Clear search';

  @override
  String get settingsSearchNone => 'No results';

  @override
  String settingsSearchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String get backgroundGridSmall => 'Small grid';

  @override
  String get backgroundDotSmall => 'Small dot';

  @override
  String get backgroundCornell => 'Cornell';

  @override
  String get backgroundCornellLined => 'Lined Cornell';

  @override
  String get backgroundLinedWide => 'Wide lined';

  @override
  String get pagePaper => 'Paper color';

  @override
  String get paperWhite => 'White';

  @override
  String get paperCream => 'Cream';

  @override
  String get paperBlack => 'Black';

  @override
  String get paperBlackHint =>
      'On black paper, light pen colors such as white show best.';

  @override
  String get customAddCover => 'Add cover';

  @override
  String get customAddPaper => 'Add paper';

  @override
  String get customMine => 'My images';

  @override
  String get customDelete => 'Delete';

  @override
  String get customRename => 'Rename';

  @override
  String get customMore => 'More';

  @override
  String get customNameLabel => 'Name';

  @override
  String get customSave => 'Save';

  @override
  String get customDeleteTitle => 'Remove this image from the list?';

  @override
  String get customDeleteBody => 'Notes that already use it keep showing it.';

  @override
  String get customUnsupported => 'Only PNG or JPEG images can be added.';

  @override
  String get customTooLarge => 'Images larger than 2 MB cannot be added.';

  @override
  String get customTooSmall =>
      'The image is too small. Both sides must be at least 64 pixels.';

  @override
  String get customTooManyPixels =>
      'The image is too large. Both sides must be at most 4096 pixels.';

  @override
  String get customLimitReached =>
      'You can add up to 20. Delete one and try again.';

  @override
  String customPaperPage(String name) {
    return 'Added a page with $name';
  }

  @override
  String get customPaperNew => 'Add a page with this paper';

  @override
  String customImageName(int n) {
    return 'My image $n';
  }

  @override
  String pagePaperChanged(int n) {
    return 'Changed paper color of page $n';
  }

  @override
  String pagesPaperChanged(int count) {
    return 'Changed paper color of $count pages';
  }

  @override
  String get brushBlend => 'Blend mode';

  @override
  String get brushBlendNormal => 'Normal';

  @override
  String get brushBlendMultiply => 'Multiply';

  @override
  String get brushBlendScreen => 'Screen';

  @override
  String get brushBlendOverlay => 'Overlay';

  @override
  String get brushBlendDarken => 'Darken';

  @override
  String get brushBlendLighten => 'Lighten';

  @override
  String get brushFileExport => 'Export';

  @override
  String get brushFileImport => 'Import';

  @override
  String get brushFileExportFailed => 'The brush file could not be saved.';

  @override
  String get brushFileImported => 'Brush imported as a preset.';

  @override
  String get brushFileTooLarge => 'The brush file is larger than 8 MB.';

  @override
  String get brushFileInvalid => 'This is not a valid brush file.';

  @override
  String get brushFileNewer =>
      'This brush file was made by a newer version of the app.';

  @override
  String get brushFileAssetBad =>
      'The images in this brush file are missing or damaged.';

  @override
  String get brushFileFull => 'The preset list is full. Delete one first.';

  @override
  String get layers => 'Layers';

  @override
  String layerName(int n) {
    return 'Layer $n';
  }

  @override
  String get layerAdd => 'Add layer';

  @override
  String get layerDuplicate => 'Duplicate layer';

  @override
  String get layerMergeDown => 'Merge down';

  @override
  String get layerRename => 'Rename layer';

  @override
  String get layerDelete => 'Delete layer';

  @override
  String get layerShow => 'Show layer';

  @override
  String get layerHide => 'Hide layer';

  @override
  String layerOpacity(int p) {
    return 'Opacity $p%';
  }

  @override
  String get layerMoveUp => 'Move layer up';

  @override
  String get layerMoveDown => 'Move layer down';

  @override
  String get layerActive => 'Active layer';

  @override
  String get layerSelect => 'Draw on this layer';

  @override
  String get layerLimit => 'A page has at most 32 layers.';

  @override
  String get layerLast => 'The last layer cannot be deleted.';

  @override
  String get layerMergeWarnTitle => 'Merge changes the picture';

  @override
  String get layerMergeWarnBody =>
      'The two layers differ in visibility, opacity or blend. Merging keeps the settings of the lower layer. Merge anyway?';

  @override
  String get layerMergeConfirm => 'Merge';

  @override
  String get layerMoveTo => 'Move to layer';

  @override
  String get layerMoveToTitle => 'Move to which layer?';

  @override
  String get fillSource => 'Fill region from';

  @override
  String get fillSourceLayer => 'Active layer';

  @override
  String get fillSourceAll => 'All visible';

  @override
  String get puckReset => 'Reset puck position';

  @override
  String puckLabel(String tool, String size, int opacity) {
    return 'Drawing puck. $tool, size $size, opacity $opacity percent. Double tap to open the menu';
  }

  @override
  String puckLabelBare(String tool) {
    return 'Drawing puck. $tool. Double tap to open the menu';
  }

  @override
  String get puckMoveUp => 'Move puck up';

  @override
  String get puckMoveDown => 'Move puck down';

  @override
  String get puckMoveLeft => 'Move puck left';

  @override
  String get puckMoveRight => 'Move puck right';

  @override
  String get favorites => 'Favorites';

  @override
  String get favoriteAdd => 'Add to favorites';

  @override
  String get favoriteRemove => 'Remove from favorites';

  @override
  String get favoritesEmpty =>
      'No favorites yet. Tap the star on a note or folder.';

  @override
  String get noteDock => 'Note tool UI';

  @override
  String get canvasDock => 'Canvas tool UI';

  @override
  String get dockToolbar => 'Toolbar';

  @override
  String get dockPuck => 'Puck';

  @override
  String get puckDwell => 'Puck dwell time';

  @override
  String get puckItemBrush => 'Brush';

  @override
  String get puckItemColor => 'Color';

  @override
  String get puckItemSize => 'Size';

  @override
  String get puckItemOpacity => 'Opacity';

  @override
  String get puckMenu => 'Tool menu';

  @override
  String get puckDone => 'Done';

  @override
  String get puckMenuOpened => 'Menu opened';

  @override
  String get puckMenuClosed => 'Menu closed';

  @override
  String puckEditing(String name, String value) {
    return 'Editing $name, $value';
  }

  @override
  String puckItemSelected(String name) {
    return '$name, selected';
  }

  @override
  String puckItemValue(String name, String value) {
    return '$name, $value. Double tap to adjust';
  }

  @override
  String puckItemUnavailable(String name) {
    return '$name, unavailable';
  }

  @override
  String get toolVisibilityTitle => 'Show or hide tools';

  @override
  String get toolVisibilityLastPen => 'At least one pen kind stays on';

  @override
  String get paperVisibilityTitle => 'Show or hide page backgrounds';

  @override
  String get coverVisibilityTitle => 'Show or hide covers';

  @override
  String get market => 'Market';

  @override
  String get marketWaking => 'Waking the server. This takes about a minute.';

  @override
  String get marketOffline => 'The market opens when you are online.';

  @override
  String get marketError => 'Could not open the market. Try again in a moment.';

  @override
  String get marketLoginExpired =>
      'Your sign-in expired. Sign in again with the account that holds your notes.';

  @override
  String get marketTermsTitle => 'Market terms';

  @override
  String get marketTermsLicense =>
      'You may use received files personally, and what you make with them is free to use. Do not redistribute the files.';

  @override
  String get marketTermsUpload =>
      'Upload only what you have the right to share. Uploads are public at once.';

  @override
  String get marketTermsData =>
      'The server stores your Google account identifier, email, nickname, terms consent, market activity, and the files, photos, titles and descriptions you upload. Notes are never sent.';

  @override
  String get marketTermsDelete =>
      'A deleted product is hidden at once and erased after 30 days. Files already received remain.';

  @override
  String get marketTermsLink => 'Terms';

  @override
  String get marketTermsFull => 'Full terms';

  @override
  String get marketAgree => 'Agree';

  @override
  String get marketLinkFailed => 'Could not open the page. Try again.';

  @override
  String get marketTabAll => 'All';

  @override
  String get marketRowPopular => 'Popular now';

  @override
  String get marketRowLatest => 'New uploads';

  @override
  String get marketRowBrushes => 'New brushes';

  @override
  String get marketRowPapers => 'New paper';

  @override
  String get marketSearchHint => 'Search titles and nicknames';

  @override
  String get marketSearchClose => 'Close search';

  @override
  String get marketSortNew => 'Newest';

  @override
  String get marketSortPopular => 'Popular';

  @override
  String get marketBrowseEmpty => 'No products yet.';

  @override
  String get marketNoResults => 'No results.';

  @override
  String get marketReceive => 'Get';

  @override
  String get marketReceiving => 'Getting';

  @override
  String get marketReceived => 'Received';

  @override
  String get marketReceivedBrush => 'Added to your brushes';

  @override
  String get marketReceivedPaper => 'Added to your paper';

  @override
  String get marketReceivedCover => 'Added to your covers';

  @override
  String get marketReceivedItems => 'Received items';

  @override
  String get marketReceivedEmpty => 'You have not received anything yet.';

  @override
  String get marketRemove => 'Remove from my Kkeujeok';

  @override
  String get marketRemoveBody =>
      'Remove this item? Notes that use it still show it.';

  @override
  String get marketReceiveInvalid =>
      'The file did not pass the check, so nothing was saved.';

  @override
  String get marketLike => 'Like';

  @override
  String get marketLicense =>
      'Personal use, and free use of what you make with it. Do not redistribute the file.';

  @override
  String get marketLikeBlocked => 'You are blocked from liking.';

  @override
  String get marketProfile => 'Profile menu';

  @override
  String get marketNoNickname => 'No nickname';

  @override
  String get marketChangeNickname => 'Change nickname';

  @override
  String get marketNicknameLabel => 'Nickname';

  @override
  String get marketNicknameBad => 'Use 2 to 20 letters, digits, _ or -.';

  @override
  String get marketNicknameTaken => 'That nickname is taken.';

  @override
  String get marketRateLimited => 'Too many changes. Please try again later.';

  @override
  String get marketSave => 'Save';

  @override
  String get marketSetNickname => 'Set nickname';

  @override
  String get marketUpload => 'Upload';

  @override
  String get marketUploadClose => 'Close';

  @override
  String get marketUploadKind => 'Kind';

  @override
  String get marketUploadKindBrush => 'Brush';

  @override
  String get marketUploadKindPaper => 'Paper';

  @override
  String get marketUploadKindCover => 'Cover';

  @override
  String get marketUploadItem => 'Item to upload';

  @override
  String get marketUploadNoItems => 'You have no items of this kind.';

  @override
  String get marketUploadPickFile => 'Choose a file';

  @override
  String marketUploadPicked(Object name) {
    return 'Chosen file: $name';
  }

  @override
  String get marketUploadName => 'Title';

  @override
  String get marketUploadDescription => 'Description';

  @override
  String get marketUploadPhotos => 'Promo photos (1 to 5)';

  @override
  String get marketUploadAddPhoto => 'Add photos';

  @override
  String marketUploadRemovePhoto(Object n) {
    return 'Remove photo $n';
  }

  @override
  String marketUploadPhotoAlt(Object title, Object n, Object m) {
    return '$title photo $n/$m';
  }

  @override
  String get marketUploadPreparing => 'Getting ready';

  @override
  String get marketUploadRights => 'I made this or have the right to share it';

  @override
  String get marketUploadPublish => 'Publish';

  @override
  String get marketUploadPublishing => 'Uploading';

  @override
  String get marketUploadDone => 'Published';

  @override
  String get marketUploadUnapplied =>
      'The earlier version was already published. Your changes were not applied.';

  @override
  String get marketUploadDiscard => 'What you entered will be lost. Close?';

  @override
  String get marketUploadDiscardBusy =>
      'Still uploading. It may be published even if you close. Close?';

  @override
  String get marketUploadKeep => 'Keep editing';

  @override
  String marketUploadPhotoError(Object message) {
    return 'Promo photos: $message';
  }

  @override
  String get marketErrorTooLarge =>
      'The file is too large. Brushes can be up to 5 MB, papers and covers 2 MB, diaries 20 MB.';

  @override
  String get marketErrorBadIcon => 'The brush icon cannot be used.';

  @override
  String get marketErrorUnsupported =>
      'Only PNG or JPEG images can be uploaded.';

  @override
  String get marketErrorTooSmall =>
      'The image is too small. Each side must be at least 64 pixels.';

  @override
  String get marketErrorTooManyPixels =>
      'The image is too large. Each side must be 4096 pixels or less.';

  @override
  String get marketErrorNotOnDevice =>
      'An image it needs is not on this device, so it cannot be uploaded.';

  @override
  String get marketErrorBadPhoto =>
      'This photo cannot be read or is too small.';

  @override
  String get marketErrorBadPhotoCount => 'Add 1 to 5 photos.';

  @override
  String get marketErrorBadTitle =>
      'A title is 1 to 60 characters with no line break.';

  @override
  String get marketErrorBadDescription =>
      'A description is at most 1000 characters.';

  @override
  String get marketErrorRightsRequired => 'Please confirm your rights.';

  @override
  String get marketErrorBlocked => 'You are blocked from uploading.';

  @override
  String get marketErrorServiceFull => 'Uploads are not available right now';

  @override
  String get marketErrorUserQuotaExceeded =>
      'You have used all 200MB of upload space';

  @override
  String get marketErrorUploadRateLimited =>
      'Too many uploads. Please try again later.';

  @override
  String get marketErrorTermsRequired =>
      'The terms changed. Close this and agree again.';

  @override
  String get marketErrorNicknameRequired =>
      'A nickname is needed. Close this and open it again.';

  @override
  String get marketErrorProductIdTaken =>
      'Could not publish. Please try again.';

  @override
  String get marketFailed => 'Something went wrong. Please try again.';

  @override
  String get marketSignInAgain => 'Please sign in again.';

  @override
  String get marketDraftSave => 'Save draft';

  @override
  String get marketDraftSaved => 'Draft saved on this device.';

  @override
  String get marketDraftRestored => 'Restored your saved draft.';

  @override
  String get marketDraftClear => 'Start over';

  @override
  String get marketDraftFailed => 'Could not save the draft.';

  @override
  String get marketMine => 'My assets';

  @override
  String get marketMineEmpty => 'You have not uploaded anything yet.';

  @override
  String marketMineUsage(Object used, Object quota) {
    return '$used MB of $quota MB used';
  }

  @override
  String marketMineDownloads(Object n) {
    return 'Downloads $n';
  }

  @override
  String marketMineLikes(Object n) {
    return 'Likes $n';
  }

  @override
  String get marketMineHidden => 'Hidden';

  @override
  String get marketMineMore => 'Show more';

  @override
  String get marketMinePhotoFailed => 'Some photos could not be loaded.';

  @override
  String marketMineShowPhoto(Object n) {
    return 'Show photo $n';
  }

  @override
  String get marketMineEdit => 'Edit';

  @override
  String get marketMineDelete => 'Delete';

  @override
  String get marketMineDeleteBody =>
      'Delete this product? Files people already received remain.';

  @override
  String get marketMineDeleted => 'Deleted';

  @override
  String get marketMineSaved => 'Saved';

  @override
  String get marketMineSaving => 'Saving';

  @override
  String get marketMineDiscardBusy =>
      'Still saving. The changes may be saved even if you close. Close?';

  @override
  String get marketMineBlocked =>
      'You are blocked from editing. You can still delete.';

  @override
  String get marketErrorNotFound => 'This product is no longer available';

  @override
  String get marketLoading => 'Loading';

  @override
  String get marketReport => 'Report';

  @override
  String get marketReportTitle => 'Report';

  @override
  String get marketReportCopyright => 'Copyright';

  @override
  String get marketReportInappropriate => 'Inappropriate';

  @override
  String get marketReportSpam => 'Spam';

  @override
  String get marketReportOther => 'Other';

  @override
  String get marketReportDescription => 'Description (optional)';

  @override
  String get marketReportSend => 'Send';

  @override
  String get marketReportSent => 'Report received';

  @override
  String get marketUploadKindDiary => 'Diary';

  @override
  String get marketRowDiaries => 'Latest diaries';

  @override
  String get marketReceivedDiary => 'Added to received items';

  @override
  String get marketUploadPages => 'Mark pages';

  @override
  String get marketUploadPagesHint =>
      'Choose one cover page and any number of paper pages. Both are optional.';

  @override
  String marketUploadPageN(int n) {
    return 'Page $n';
  }

  @override
  String get marketUploadMarkCover => 'Cover';

  @override
  String get marketUploadMarkPaper => 'Paper';

  @override
  String get marketDiaryNewNote => 'New note';

  @override
  String get marketDiaryCreating => 'Creating';

  @override
  String get marketDiaryCreated => 'Made a new note';

  @override
  String get marketDiaryNoFile =>
      'The PDF could not be loaded, so no note was made.';

  @override
  String marketDiaryPaperPage(String name, int n) {
    return '$name page $n';
  }

  @override
  String get marketErrorNotPdf => 'Only PDF files can be uploaded.';

  @override
  String get marketErrorEncrypted =>
      'A password-protected PDF cannot be uploaded.';

  @override
  String get marketErrorCorrupt => 'This PDF cannot be read.';

  @override
  String get marketErrorTooManyPages =>
      'A PDF with more than 500 pages cannot be uploaded.';

  @override
  String get marketErrorPageOutOfRange => 'A marked page is not in the PDF.';

  @override
  String get marketErrorPageDuplicate => 'A paper page is marked twice.';

  @override
  String get marketErrorPageOrder => 'The paper pages are out of order.';

  @override
  String get iconTitle => 'Tool icons';

  @override
  String get iconAdd => 'Add SVG icons';

  @override
  String get iconBuiltIn => 'Built-in';

  @override
  String iconUnnamed(int n) {
    return 'Icon $n';
  }

  @override
  String iconRemove(String name) {
    return 'Remove $name';
  }

  @override
  String get iconRemoveBody =>
      'Remove this icon? Tools that use it show the built-in icon.';

  @override
  String get iconSaveFailed => 'Could not save the icon.';

  @override
  String get iconToolEraser => 'Eraser';

  @override
  String get iconToolEraserPartial => 'Partial eraser';

  @override
  String get iconToolShapes => 'Shapes';

  @override
  String get iconToolTriangle => 'Triangle';

  @override
  String get iconToolRect => 'Rectangle';

  @override
  String get iconToolCircle => 'Circle';

  @override
  String get iconToolRuler => 'Ruler';

  @override
  String get marketUploadKindIconpack => 'Icon pack';

  @override
  String get marketRowIconpacks => 'New icon packs';

  @override
  String get marketReceivedIconpack => 'Added to your icons';

  @override
  String get marketErrorPackTooLarge =>
      'The icon pack is too large (1 MB at most).';

  @override
  String get marketErrorPackNotJson => 'The icon pack file cannot be read.';

  @override
  String get marketErrorPackWrongFormat => 'This is not an icon pack file.';

  @override
  String get marketErrorPackUnsupportedVersion =>
      'This icon pack version is not supported.';

  @override
  String get marketErrorPackBadIconCount =>
      'An icon pack holds 1 to 100 icons.';

  @override
  String marketErrorPackBadName(int n) {
    return 'The name of icon $n is not valid.';
  }

  @override
  String marketErrorPackBadIcon(int n) {
    return 'Icon $n cannot be used.';
  }

  @override
  String get iconErrorTooBig => 'The file is too large (20 KB at most).';

  @override
  String get iconErrorForbiddenDoctype =>
      'A DOCTYPE declaration is not allowed.';

  @override
  String get iconErrorNotXml => 'This is not a well-formed SVG (XML) file.';

  @override
  String get iconErrorNotSvgRoot => 'This is not an SVG file.';

  @override
  String get iconErrorForbiddenElement =>
      'It has an element that is not allowed.';

  @override
  String get iconErrorForbiddenAttribute =>
      'It has an attribute that is not allowed.';

  @override
  String get iconErrorForbiddenValue => 'It has a value that is not allowed.';

  @override
  String get iconErrorBadNumber => 'A number is not valid.';

  @override
  String get iconErrorBadPath => 'The path data is not valid.';

  @override
  String get iconErrorBadId => 'An id is not valid or is used twice.';

  @override
  String get iconErrorBadRole => 'A role id is on an element it does not fit.';

  @override
  String get iconErrorTooDeep => 'The elements are nested too deeply.';

  @override
  String get iconErrorTooMany => 'There are too many elements or numbers.';

  @override
  String get iconErrorBadViewBox => 'The viewBox is not a supported size.';

  @override
  String get iconErrorBadMeta =>
      'The name or description is too long or not valid.';

  @override
  String get iconErrorEmpty => 'There is nothing to draw.';

  @override
  String get iconErrorNotString => 'The SVG text is missing.';

  @override
  String get marketReplaceFile => 'Replace file';

  @override
  String get marketReplaceDone => 'File replaced';

  @override
  String get marketReplaceUnapplied =>
      'The file sent earlier was already uploaded. The file you changed was not applied.';

  @override
  String get marketNewVersion => 'New version';

  @override
  String get marketUpdate => 'Update';

  @override
  String get marketUpdating => 'Updating';

  @override
  String get marketUpdated => 'Updated';

  @override
  String get marketUpdateFailed => 'Could not update. Try again.';

  @override
  String get marketComments => 'Comments';

  @override
  String get marketCommentEmpty => 'No comments yet.';

  @override
  String get marketCommentLoadFailed => 'Could not load the comments.';

  @override
  String get marketCommentHint => 'Write a comment';

  @override
  String get marketCommentReplyHint => 'Write a reply';

  @override
  String get marketCommentReply => 'Reply';

  @override
  String get marketCommentUploader => 'Uploader';

  @override
  String get marketCommentDeleteBody => 'Delete this comment?';

  @override
  String get marketCommentDeleted => 'This comment was deleted';

  @override
  String get marketCommentBlocked => 'You are blocked and cannot comment.';

  @override
  String get marketCommentBad => 'A comment has 1 to 500 characters.';

  @override
  String get marketCommentRateLimited =>
      'You are commenting too often. Try again later.';

  @override
  String get marketCommentNotReceived =>
      'Only people who received the item can comment.';

  @override
  String get marketCommentNotOwner => 'Only the uploader can reply.';
}
