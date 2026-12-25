import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ko'),
  ];

  /// No description provided for @productName.
  ///
  /// In en, this message translates to:
  /// **'Kkeujeok'**
  String get productName;

  /// No description provided for @library.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get library;

  /// No description provided for @viewLabel.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get viewLabel;

  /// No description provided for @viewList.
  ///
  /// In en, this message translates to:
  /// **'list'**
  String get viewList;

  /// No description provided for @viewGrid.
  ///
  /// In en, this message translates to:
  /// **'grid'**
  String get viewGrid;

  /// No description provided for @viewSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get viewSmall;

  /// No description provided for @viewStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get viewStandard;

  /// No description provided for @viewLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get viewLarge;

  /// No description provided for @sortNameAsc.
  ///
  /// In en, this message translates to:
  /// **'Name (A-Z)'**
  String get sortNameAsc;

  /// No description provided for @sortNameDesc.
  ///
  /// In en, this message translates to:
  /// **'Name (Z-A)'**
  String get sortNameDesc;

  /// No description provided for @sortCreatedDesc.
  ///
  /// In en, this message translates to:
  /// **'Created (newest first)'**
  String get sortCreatedDesc;

  /// No description provided for @sortCreatedAsc.
  ///
  /// In en, this message translates to:
  /// **'Created (oldest first)'**
  String get sortCreatedAsc;

  /// No description provided for @sortEditedDesc.
  ///
  /// In en, this message translates to:
  /// **'Edited (newest first)'**
  String get sortEditedDesc;

  /// No description provided for @sortEditedAsc.
  ///
  /// In en, this message translates to:
  /// **'Edited (oldest first)'**
  String get sortEditedAsc;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @openSidebar.
  ///
  /// In en, this message translates to:
  /// **'Open menu'**
  String get openSidebar;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system settings'**
  String get languageSystem;

  /// No description provided for @languageKo.
  ///
  /// In en, this message translates to:
  /// **'한국어'**
  String get languageKo;

  /// No description provided for @languageEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEn;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeAllDark.
  ///
  /// In en, this message translates to:
  /// **'All Dark'**
  String get themeAllDark;

  /// No description provided for @leftHanded.
  ///
  /// In en, this message translates to:
  /// **'Left-handed'**
  String get leftHanded;

  /// No description provided for @straighten.
  ///
  /// In en, this message translates to:
  /// **'Straighten lines'**
  String get straighten;

  /// No description provided for @straightenHint.
  ///
  /// In en, this message translates to:
  /// **'Hold the pen still to turn the stroke into a straight line'**
  String get straightenHint;

  /// No description provided for @smooth.
  ///
  /// In en, this message translates to:
  /// **'Smooth strokes'**
  String get smooth;

  /// No description provided for @smoothOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get smoothOff;

  /// No description provided for @pressureCurve.
  ///
  /// In en, this message translates to:
  /// **'Pressure curve'**
  String get pressureCurve;

  /// No description provided for @pressureCurveSoft.
  ///
  /// In en, this message translates to:
  /// **'Soft'**
  String get pressureCurveSoft;

  /// No description provided for @pressureCurveNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get pressureCurveNormal;

  /// No description provided for @pressureCurveFirm.
  ///
  /// In en, this message translates to:
  /// **'Firm'**
  String get pressureCurveFirm;

  /// No description provided for @pressureCurveGraph.
  ///
  /// In en, this message translates to:
  /// **'Pressure curve graph. Tap an empty spot to add a point, drag a point to move it, drag it out of the graph to delete it'**
  String get pressureCurveGraph;

  /// No description provided for @pressureCurveIn.
  ///
  /// In en, this message translates to:
  /// **'Selected point horizontal (pressure in)'**
  String get pressureCurveIn;

  /// No description provided for @pressureCurveOut.
  ///
  /// In en, this message translates to:
  /// **'Selected point vertical (pressure out)'**
  String get pressureCurveOut;

  /// No description provided for @pressureCurveAdd.
  ///
  /// In en, this message translates to:
  /// **'Add point'**
  String get pressureCurveAdd;

  /// No description provided for @pressureCurveRemove.
  ///
  /// In en, this message translates to:
  /// **'Delete point'**
  String get pressureCurveRemove;

  /// No description provided for @pressureCurveReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get pressureCurveReset;

  /// No description provided for @pressureCurvePad.
  ///
  /// In en, this message translates to:
  /// **'Test stroke area. Draw with a pen to try the pressure curve'**
  String get pressureCurvePad;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @privacyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The privacy policy address is not set.'**
  String get privacyUnavailable;

  /// No description provided for @privacyOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the privacy policy. Please try again.'**
  String get privacyOpenFailed;

  /// No description provided for @signInWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get signInWithGoogle;

  /// No description provided for @signingIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in'**
  String get signingIn;

  /// No description provided for @driveNotice.
  ///
  /// In en, this message translates to:
  /// **'Your notes are saved in the Kkeujeok folder of your Google Drive'**
  String get driveNotice;

  /// No description provided for @driveDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Google Drive access was denied.'**
  String get driveDeniedTitle;

  /// No description provided for @driveDeniedBody.
  ///
  /// In en, this message translates to:
  /// **'To save notes in the Kkeujeok folder of your Google Drive, you need to allow access. Kkeujeok can only see files it created.'**
  String get driveDeniedBody;

  /// No description provided for @requestAgain.
  ///
  /// In en, this message translates to:
  /// **'Request again'**
  String get requestAgain;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again'**
  String get networkError;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logOut;

  /// No description provided for @logOutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get logOutConfirmTitle;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @disconnectTitle.
  ///
  /// In en, this message translates to:
  /// **'Disconnect?'**
  String get disconnectTitle;

  /// No description provided for @disconnectBody.
  ///
  /// In en, this message translates to:
  /// **'The note copies and sign-in info on this device will be erased. The note files in your Drive stay as they are.'**
  String get disconnectBody;

  /// No description provided for @disconnecting.
  ///
  /// In en, this message translates to:
  /// **'Disconnecting'**
  String get disconnecting;

  /// No description provided for @disconnectDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t erase the note copies on this device. Please try again.'**
  String get disconnectDeleteFailed;

  /// No description provided for @newNote.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get newNote;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @newCanvas.
  ///
  /// In en, this message translates to:
  /// **'New canvas'**
  String get newCanvas;

  /// No description provided for @canvasBadge.
  ///
  /// In en, this message translates to:
  /// **'Canvas'**
  String get canvasBadge;

  /// No description provided for @canvasSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get canvasSize;

  /// No description provided for @canvasWidth.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get canvasWidth;

  /// No description provided for @canvasHeight.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get canvasHeight;

  /// No description provided for @canvasRotateReset.
  ///
  /// In en, this message translates to:
  /// **'Reset rotation'**
  String get canvasRotateReset;

  /// No description provided for @canvasAddSize.
  ///
  /// In en, this message translates to:
  /// **'Add current size to my sizes'**
  String get canvasAddSize;

  /// No description provided for @canvasRecentSizes.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get canvasRecentSizes;

  /// No description provided for @canvasCustomSizes.
  ///
  /// In en, this message translates to:
  /// **'My sizes'**
  String get canvasCustomSizes;

  /// No description provided for @canvasSwap.
  ///
  /// In en, this message translates to:
  /// **'Swap width and height'**
  String get canvasSwap;

  /// No description provided for @canvasSizeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number.'**
  String get canvasSizeInvalid;

  /// No description provided for @canvasSizeTooSmall.
  ///
  /// In en, this message translates to:
  /// **'At least {n}.'**
  String canvasSizeTooSmall(int n);

  /// No description provided for @canvasSizeTooLarge.
  ///
  /// In en, this message translates to:
  /// **'At most {n}.'**
  String canvasSizeTooLarge(int n);

  /// No description provided for @noteTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get noteTitle;

  /// No description provided for @pageBackground.
  ///
  /// In en, this message translates to:
  /// **'Page background'**
  String get pageBackground;

  /// No description provided for @backgroundPlain.
  ///
  /// In en, this message translates to:
  /// **'Plain'**
  String get backgroundPlain;

  /// No description provided for @backgroundLined.
  ///
  /// In en, this message translates to:
  /// **'Lined'**
  String get backgroundLined;

  /// No description provided for @backgroundGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get backgroundGrid;

  /// No description provided for @backgroundDot.
  ///
  /// In en, this message translates to:
  /// **'Dot'**
  String get backgroundDot;

  /// No description provided for @pageOrientation.
  ///
  /// In en, this message translates to:
  /// **'Page orientation'**
  String get pageOrientation;

  /// No description provided for @orientationPortrait.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get orientationPortrait;

  /// No description provided for @orientationLandscape.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get orientationLandscape;

  /// No description provided for @noteSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save to this device.'**
  String get noteSaveFailed;

  /// No description provided for @cannotOpen.
  ///
  /// In en, this message translates to:
  /// **'Can\'t open'**
  String get cannotOpen;

  /// No description provided for @addNote.
  ///
  /// In en, this message translates to:
  /// **'Create new'**
  String get addNote;

  /// No description provided for @closeMenu.
  ///
  /// In en, this message translates to:
  /// **'Close menu'**
  String get closeMenu;

  /// No description provided for @loadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your notes'**
  String get loadFailed;

  /// No description provided for @backToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Back to library'**
  String get backToLibrary;

  /// No description provided for @penSlotLabel.
  ///
  /// In en, this message translates to:
  /// **'Pen, {color}, width {width}'**
  String penSlotLabel(String color, String width);

  /// No description provided for @colorBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get colorBlack;

  /// No description provided for @colorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get colorBlue;

  /// No description provided for @colorYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get colorYellow;

  /// No description provided for @colorCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get colorCustom;

  /// No description provided for @highlighterSlotLabel.
  ///
  /// In en, this message translates to:
  /// **'Highlighter, {color}, width {width}'**
  String highlighterSlotLabel(String color, String width);

  /// No description provided for @addPenSlot.
  ///
  /// In en, this message translates to:
  /// **'Add pen slot'**
  String get addPenSlot;

  /// No description provided for @deletePenSlot.
  ///
  /// In en, this message translates to:
  /// **'Delete tool'**
  String get deletePenSlot;

  /// No description provided for @penSlotDeleted.
  ///
  /// In en, this message translates to:
  /// **'Tool deleted'**
  String get penSlotDeleted;

  /// No description provided for @moveSlotEarlier.
  ///
  /// In en, this message translates to:
  /// **'Move earlier'**
  String get moveSlotEarlier;

  /// No description provided for @moveSlotLater.
  ///
  /// In en, this message translates to:
  /// **'Move later'**
  String get moveSlotLater;

  /// No description provided for @scrollSlotsBack.
  ///
  /// In en, this message translates to:
  /// **'Show earlier slots'**
  String get scrollSlotsBack;

  /// No description provided for @scrollSlotsForward.
  ///
  /// In en, this message translates to:
  /// **'Show later slots'**
  String get scrollSlotsForward;

  /// No description provided for @pageSemantics.
  ///
  /// In en, this message translates to:
  /// **'Page {n} of {total}, {orientation}'**
  String pageSemantics(int n, int total, String orientation);

  /// No description provided for @handwriting.
  ///
  /// In en, this message translates to:
  /// **'Handwriting'**
  String get handwriting;

  /// No description provided for @strokeNotAdded.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add the stroke.'**
  String get strokeNotAdded;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @redo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get redo;

  /// No description provided for @historyNotApplied.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t apply that change.'**
  String get historyNotApplied;

  /// No description provided for @moreMenu.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreMenu;

  /// No description provided for @zoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOut;

  /// No description provided for @zoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomIn;

  /// No description provided for @zoomLevel.
  ///
  /// In en, this message translates to:
  /// **'Zoom {percent}%'**
  String zoomLevel(int percent);

  /// No description provided for @fitWidth.
  ///
  /// In en, this message translates to:
  /// **'Fit width'**
  String get fitWidth;

  /// No description provided for @fitPage.
  ///
  /// In en, this message translates to:
  /// **'Fit page'**
  String get fitPage;

  /// No description provided for @penEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Pen'**
  String get penEditTitle;

  /// No description provided for @usePressure.
  ///
  /// In en, this message translates to:
  /// **'Use pressure'**
  String get usePressure;

  /// No description provided for @lineDrawOn.
  ///
  /// In en, this message translates to:
  /// **'Straight lines on'**
  String get lineDrawOn;

  /// No description provided for @lineDraw.
  ///
  /// In en, this message translates to:
  /// **'Draw straight lines'**
  String get lineDraw;

  /// No description provided for @syncLogExport.
  ///
  /// In en, this message translates to:
  /// **'Export sync log'**
  String get syncLogExport;

  /// No description provided for @syncLogExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t export the log'**
  String get syncLogExportFailed;

  /// No description provided for @penDiagTitle.
  ///
  /// In en, this message translates to:
  /// **'Pen input diagnostic'**
  String get penDiagTitle;

  /// No description provided for @penDiagHint.
  ///
  /// In en, this message translates to:
  /// **'Touch, press the pen button, or use the eraser end inside the box below.'**
  String get penDiagHint;

  /// No description provided for @penDiagEmpty.
  ///
  /// In en, this message translates to:
  /// **'No events yet'**
  String get penDiagEmpty;

  /// No description provided for @penDiagCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy events'**
  String get penDiagCopy;

  /// No description provided for @penDiagCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get penDiagCopied;

  /// No description provided for @drivePreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing Drive'**
  String get drivePreparing;

  /// No description provided for @rootMissingTitle.
  ///
  /// In en, this message translates to:
  /// **'Can\'t find the Kkeujeok folder in Drive'**
  String get rootMissingTitle;

  /// No description provided for @rootMissingBody.
  ///
  /// In en, this message translates to:
  /// **'The folder was deleted or is in the trash. If you create a new one, the notes on this device are uploaded again. You can keep writing in the meantime.'**
  String get rootMissingBody;

  /// No description provided for @rootMissingCreate.
  ///
  /// In en, this message translates to:
  /// **'Create new'**
  String get rootMissingCreate;

  /// No description provided for @rootMissingLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get rootMissingLater;

  /// No description provided for @rootMissingSignOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get rootMissingSignOut;

  /// No description provided for @driveReauth.
  ///
  /// In en, this message translates to:
  /// **'Please sign in again'**
  String get driveReauth;

  /// No description provided for @driveReauthAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get driveReauthAction;

  /// No description provided for @drivePrepareFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t prepare Drive'**
  String get drivePrepareFailed;

  /// No description provided for @receiving.
  ///
  /// In en, this message translates to:
  /// **'Receiving'**
  String get receiving;

  /// No description provided for @receivingLatest.
  ///
  /// In en, this message translates to:
  /// **'Receiving the latest version'**
  String get receivingLatest;

  /// No description provided for @scanningNotes.
  ///
  /// In en, this message translates to:
  /// **'Checking your notes'**
  String get scanningNotes;

  /// No description provided for @accountMismatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Signed in with a different account'**
  String get accountMismatchTitle;

  /// No description provided for @accountMismatchBody.
  ///
  /// In en, this message translates to:
  /// **'Account {email} has {count, plural, =1{1 change} other{{count} changes}} that weren\'t sent.'**
  String accountMismatchBody(String email, int count);

  /// No description provided for @accountMismatchBodyUnknown.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check whether account {email} has changes that weren\'t sent. Discarding may lose them.'**
  String accountMismatchBodyUnknown(String email);

  /// No description provided for @accountMismatchBack.
  ///
  /// In en, this message translates to:
  /// **'Go back to the previous account'**
  String get accountMismatchBack;

  /// No description provided for @accountMismatchDownload.
  ///
  /// In en, this message translates to:
  /// **'Save as files'**
  String get accountMismatchDownload;

  /// No description provided for @accountMismatchDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard {count, plural, =1{1 change} other{{count} changes}} from the previous account'**
  String accountMismatchDiscard(int count);

  /// No description provided for @accountMismatchDiscardUnknown.
  ///
  /// In en, this message translates to:
  /// **'Discard changes from the previous account'**
  String get accountMismatchDiscardUnknown;

  /// No description provided for @discardAgain.
  ///
  /// In en, this message translates to:
  /// **'Press again to discard'**
  String get discardAgain;

  /// No description provided for @accountMismatchDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the files. Please try again.'**
  String get accountMismatchDownloadFailed;

  /// No description provided for @accountMismatchDownloadNone.
  ///
  /// In en, this message translates to:
  /// **'There are no notes to save.'**
  String get accountMismatchDownloadNone;

  /// No description provided for @accountMismatchDownloadSkipped.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save {skipped} of {total, plural, =1{1 note} other{{total} notes}}.'**
  String accountMismatchDownloadSkipped(int skipped, int total);

  /// No description provided for @accountClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t erase the previous account\'s note copies. Please try again.'**
  String get accountClearFailed;

  /// No description provided for @unsentLogoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Changes weren\'t sent'**
  String get unsentLogoutTitle;

  /// No description provided for @unsentLogoutBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change wasn\'t} other{{count} changes weren\'t}} sent. If you log out, they will be lost.'**
  String unsentLogoutBody(int count);

  /// No description provided for @unsentLogoutBodyUnknown.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check for changes that weren\'t sent. If you log out, they may be lost.'**
  String get unsentLogoutBodyUnknown;

  /// No description provided for @unsentLogoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard and log out'**
  String get unsentLogoutConfirm;

  /// No description provided for @unsentDisconnectLine.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change wasn\'t} other{{count} changes weren\'t}} sent.'**
  String unsentDisconnectLine(int count);

  /// No description provided for @unsentDisconnectLineUnknown.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check for changes that weren\'t sent.'**
  String get unsentDisconnectLineUnknown;

  /// No description provided for @unsentDisconnectConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard and disconnect'**
  String get unsentDisconnectConfirm;

  /// No description provided for @syncStateSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get syncStateSaved;

  /// No description provided for @syncStatePending.
  ///
  /// In en, this message translates to:
  /// **'Waiting to save'**
  String get syncStatePending;

  /// No description provided for @syncStateOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline · Kept on this device'**
  String get syncStateOffline;

  /// No description provided for @syncBadgeOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get syncBadgeOffline;

  /// No description provided for @syncStateSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving'**
  String get syncStateSaving;

  /// No description provided for @syncStateReceiving.
  ///
  /// In en, this message translates to:
  /// **'Getting the latest'**
  String get syncStateReceiving;

  /// No description provided for @syncStateTwoVersions.
  ///
  /// In en, this message translates to:
  /// **'Two versions'**
  String get syncStateTwoVersions;

  /// No description provided for @syncStateNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get syncStateNotSaved;

  /// No description provided for @syncIndicatorLabel.
  ///
  /// In en, this message translates to:
  /// **'Sync status: {state}. More details'**
  String syncIndicatorLabel(String state);

  /// No description provided for @syncDescSaved.
  ///
  /// In en, this message translates to:
  /// **'All changes are saved to Drive.'**
  String get syncDescSaved;

  /// No description provided for @syncDescPending.
  ///
  /// In en, this message translates to:
  /// **'Saving to Drive soon.'**
  String get syncDescPending;

  /// No description provided for @syncDescOffline.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Changes are kept on this device and saved when you\'re connected.'**
  String get syncDescOffline;

  /// No description provided for @syncDescSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving to Drive.'**
  String get syncDescSaving;

  /// No description provided for @syncDescReceiving.
  ///
  /// In en, this message translates to:
  /// **'Getting the latest version from another device.'**
  String get syncDescReceiving;

  /// No description provided for @syncDescTwoVersions.
  ///
  /// In en, this message translates to:
  /// **'A page was changed on two devices.'**
  String get syncDescTwoVersions;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @syncErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Changes are kept on this device. Try again or export the sync log.'**
  String get syncErrorBody;

  /// No description provided for @syncQuotaBody.
  ///
  /// In en, this message translates to:
  /// **'Drive is out of space. Changes are kept on this device.'**
  String get syncQuotaBody;

  /// No description provided for @syncManageDrive.
  ///
  /// In en, this message translates to:
  /// **'Manage Drive storage'**
  String get syncManageDrive;

  /// No description provided for @syncOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the page.'**
  String get syncOpenFailed;

  /// No description provided for @syncReauthBanner.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in expired. Changes are kept on this device.'**
  String get syncReauthBanner;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @deletedBanner.
  ///
  /// In en, this message translates to:
  /// **'This note was deleted on another device.'**
  String get deletedBanner;

  /// No description provided for @deletedRevive.
  ///
  /// In en, this message translates to:
  /// **'Bring it back'**
  String get deletedRevive;

  /// No description provided for @revivedSnack.
  ///
  /// In en, this message translates to:
  /// **'This note was deleted on another device but had changes not sent yet, so it was brought back.'**
  String get revivedSnack;

  /// No description provided for @newVersionBanner.
  ///
  /// In en, this message translates to:
  /// **'This note was made in a newer version. Update the app to edit it.'**
  String get newVersionBanner;

  /// No description provided for @cannotOpenBody.
  ///
  /// In en, this message translates to:
  /// **'This note file cannot be read. The file was left as it is.'**
  String get cannotOpenBody;

  /// No description provided for @cannotOpenViewInDrive.
  ///
  /// In en, this message translates to:
  /// **'View in Drive'**
  String get cannotOpenViewInDrive;

  /// No description provided for @cannotOpenDownload.
  ///
  /// In en, this message translates to:
  /// **'Download as file'**
  String get cannotOpenDownload;

  /// No description provided for @conflictBanner.
  ///
  /// In en, this message translates to:
  /// **'You edited this page on another device too. It is read-only until you choose.'**
  String get conflictBanner;

  /// No description provided for @conflictBannerDeleted.
  ///
  /// In en, this message translates to:
  /// **'A page was deleted on another device. This device\'s version is kept until you choose.'**
  String get conflictBannerDeleted;

  /// No description provided for @conflictResolveAction.
  ///
  /// In en, this message translates to:
  /// **'Resolve'**
  String get conflictResolveAction;

  /// No description provided for @conflictReadOnlyBlocked.
  ///
  /// In en, this message translates to:
  /// **'This page is read-only.'**
  String get conflictReadOnlyBlocked;

  /// No description provided for @conflictFound.
  ///
  /// In en, this message translates to:
  /// **'Page {n} was edited on both devices. It is read-only until you choose.'**
  String conflictFound(int n);

  /// No description provided for @conflictFoundDeleted.
  ///
  /// In en, this message translates to:
  /// **'Page {n} was deleted on another device. This device\'s version is kept until you choose.'**
  String conflictFoundDeleted(int n);

  /// No description provided for @conflictPageSemantics.
  ///
  /// In en, this message translates to:
  /// **'Read-only, page edited on both devices'**
  String get conflictPageSemantics;

  /// No description provided for @conflictNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'A page was edited on both devices'**
  String get conflictNotificationTitle;

  /// No description provided for @conflictNotificationChannel.
  ///
  /// In en, this message translates to:
  /// **'Conflicts'**
  String get conflictNotificationChannel;

  /// No description provided for @syncNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Syncing'**
  String get syncNotificationTitle;

  /// No description provided for @syncNotificationChannel.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get syncNotificationChannel;

  /// No description provided for @conflictSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Pages edited on both devices'**
  String get conflictSheetTitle;

  /// No description provided for @conflictSheetProgress.
  ///
  /// In en, this message translates to:
  /// **'Page {page} · {i}/{total}'**
  String conflictSheetProgress(int page, int i, int total);

  /// No description provided for @conflictPrev.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get conflictPrev;

  /// No description provided for @conflictNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get conflictNext;

  /// No description provided for @conflictQuestion.
  ///
  /// In en, this message translates to:
  /// **'Which one do you want to keep?'**
  String get conflictQuestion;

  /// No description provided for @conflictTagThis.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get conflictTagThis;

  /// No description provided for @conflictTagOther.
  ///
  /// In en, this message translates to:
  /// **'Other device'**
  String get conflictTagOther;

  /// No description provided for @conflictMoreRecent.
  ///
  /// In en, this message translates to:
  /// **'Newer'**
  String get conflictMoreRecent;

  /// No description provided for @conflictEditedAt.
  ///
  /// In en, this message translates to:
  /// **'{device} · {time}'**
  String conflictEditedAt(String device, String time);

  /// No description provided for @conflictKeepThis.
  ///
  /// In en, this message translates to:
  /// **'This device version'**
  String get conflictKeepThis;

  /// No description provided for @conflictKeepOther.
  ///
  /// In en, this message translates to:
  /// **'Other device version'**
  String get conflictKeepOther;

  /// No description provided for @conflictKeepBoth.
  ///
  /// In en, this message translates to:
  /// **'Keep both'**
  String get conflictKeepBoth;

  /// No description provided for @conflictRecoverNote.
  ///
  /// In en, this message translates to:
  /// **'The version you do not keep can be restored from version history for 30 days.'**
  String get conflictRecoverNote;

  /// No description provided for @conflictLater.
  ///
  /// In en, this message translates to:
  /// **'Decide later'**
  String get conflictLater;

  /// No description provided for @conflictDeletedHere.
  ///
  /// In en, this message translates to:
  /// **'Page deleted on this device'**
  String get conflictDeletedHere;

  /// No description provided for @conflictDeletedOther.
  ///
  /// In en, this message translates to:
  /// **'Page deleted on another device'**
  String get conflictDeletedOther;

  /// No description provided for @conflictRemovePage.
  ///
  /// In en, this message translates to:
  /// **'Delete page'**
  String get conflictRemovePage;

  /// No description provided for @conflictKeepVersion.
  ///
  /// In en, this message translates to:
  /// **'Keep this version'**
  String get conflictKeepVersion;

  /// No description provided for @conflictRestAllThis.
  ///
  /// In en, this message translates to:
  /// **'Rest: all this device version'**
  String get conflictRestAllThis;

  /// No description provided for @conflictRestAllOther.
  ///
  /// In en, this message translates to:
  /// **'Rest: all other device version'**
  String get conflictRestAllOther;

  /// No description provided for @conflictRestAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Tap again to apply to {n} pages'**
  String conflictRestAllConfirm(int n);

  /// No description provided for @conflictPreviewSemantics.
  ///
  /// In en, this message translates to:
  /// **'{tag} version of page {n}'**
  String conflictPreviewSemantics(String tag, int n);

  /// No description provided for @conflictResolvedBoth.
  ///
  /// In en, this message translates to:
  /// **'Page {n}: kept both'**
  String conflictResolvedBoth(int n);

  /// No description provided for @conflictResolvedThis.
  ///
  /// In en, this message translates to:
  /// **'Page {n}: kept this device version'**
  String conflictResolvedThis(int n);

  /// No description provided for @conflictResolvedOther.
  ///
  /// In en, this message translates to:
  /// **'Page {n}: kept the other device version'**
  String conflictResolvedOther(int n);

  /// No description provided for @conflictResolvedRemove.
  ///
  /// In en, this message translates to:
  /// **'Page {n}: deleted'**
  String conflictResolvedRemove(int n);

  /// No description provided for @conflictResolvedKeep.
  ///
  /// In en, this message translates to:
  /// **'Page {n}: kept'**
  String conflictResolvedKeep(int n);

  /// No description provided for @conflictResolvedAll.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 page resolved} other{{n} pages resolved}}'**
  String conflictResolvedAll(int n);

  /// No description provided for @conflictResolveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not resolve. Try again.'**
  String get conflictResolveFailed;

  /// No description provided for @viewOptions.
  ///
  /// In en, this message translates to:
  /// **'View options'**
  String get viewOptions;

  /// No description provided for @pagePrev.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get pagePrev;

  /// No description provided for @pageNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get pageNext;

  /// No description provided for @viewScroll.
  ///
  /// In en, this message translates to:
  /// **'Scroll'**
  String get viewScroll;

  /// No description provided for @viewTurn.
  ///
  /// In en, this message translates to:
  /// **'Page turn'**
  String get viewTurn;

  /// No description provided for @viewVertical.
  ///
  /// In en, this message translates to:
  /// **'Vertical'**
  String get viewVertical;

  /// No description provided for @viewHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Horizontal'**
  String get viewHorizontal;

  /// No description provided for @viewPages1.
  ///
  /// In en, this message translates to:
  /// **'1 page'**
  String get viewPages1;

  /// No description provided for @viewPages2.
  ///
  /// In en, this message translates to:
  /// **'2 pages'**
  String get viewPages2;

  /// No description provided for @versionHistory.
  ///
  /// In en, this message translates to:
  /// **'Version history'**
  String get versionHistory;

  /// No description provided for @versionHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No earlier versions yet. Refresh to check again.'**
  String get versionHistoryEmpty;

  /// No description provided for @versionHistoryRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get versionHistoryRefresh;

  /// No description provided for @versionRestoreChanged.
  ///
  /// In en, this message translates to:
  /// **'The note changed in the meantime, so nothing was restored. Press again.'**
  String get versionRestoreChanged;

  /// No description provided for @versionHistoryOffline.
  ///
  /// In en, this message translates to:
  /// **'Version history is available once you are connected.'**
  String get versionHistoryOffline;

  /// No description provided for @versionHistoryFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the version history.'**
  String get versionHistoryFailed;

  /// No description provided for @versionHistoryLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading version history'**
  String get versionHistoryLoading;

  /// No description provided for @versionTagConflict.
  ///
  /// In en, this message translates to:
  /// **'Version kept from a conflict'**
  String get versionTagConflict;

  /// No description provided for @versionTagBeforeRestore.
  ///
  /// In en, this message translates to:
  /// **'Before restore'**
  String get versionTagBeforeRestore;

  /// No description provided for @versionPreviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preview unavailable'**
  String get versionPreviewUnavailable;

  /// No description provided for @versionPreviewSemantics.
  ///
  /// In en, this message translates to:
  /// **'Version preview'**
  String get versionPreviewSemantics;

  /// No description provided for @versionRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore this version'**
  String get versionRestore;

  /// No description provided for @versionRestoreConfirm.
  ///
  /// In en, this message translates to:
  /// **'Tap again to switch to this version'**
  String get versionRestoreConfirm;

  /// No description provided for @versionRestoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring'**
  String get versionRestoring;

  /// No description provided for @versionRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored this version'**
  String get versionRestored;

  /// No description provided for @versionRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore. Try again in a moment.'**
  String get versionRestoreFailed;

  /// No description provided for @versionRestoreOffline.
  ///
  /// In en, this message translates to:
  /// **'You can restore once you are connected.'**
  String get versionRestoreOffline;

  /// No description provided for @versionRestoreNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Could not save the current state to Drive, so nothing was restored.'**
  String get versionRestoreNotSaved;

  /// No description provided for @versionRestorePinFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not mark the version before restore, so nothing was restored.'**
  String get versionRestorePinFailed;

  /// No description provided for @versionRestoreUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This version cannot be read.'**
  String get versionRestoreUnreadable;

  /// No description provided for @noteDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get noteDelete;

  /// No description provided for @noteDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Delete this note? It moves to the trash, where you can restore it.'**
  String get noteDeleteBody;

  /// No description provided for @noteDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get noteDeleteConfirm;

  /// No description provided for @ratioLock.
  ///
  /// In en, this message translates to:
  /// **'Lock aspect ratio'**
  String get ratioLock;

  /// No description provided for @scaleUp.
  ///
  /// In en, this message translates to:
  /// **'Scale up'**
  String get scaleUp;

  /// No description provided for @scaleDown.
  ///
  /// In en, this message translates to:
  /// **'Scale down'**
  String get scaleDown;

  /// No description provided for @rotate90.
  ///
  /// In en, this message translates to:
  /// **'Rotate 90°'**
  String get rotate90;

  /// No description provided for @strokeColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get strokeColor;

  /// No description provided for @strokeWidth.
  ///
  /// In en, this message translates to:
  /// **'Thickness'**
  String get strokeWidth;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @cut.
  ///
  /// In en, this message translates to:
  /// **'Cut'**
  String get cut;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @paste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get paste;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @lassoTool.
  ///
  /// In en, this message translates to:
  /// **'Lasso'**
  String get lassoTool;

  /// No description provided for @shapeTool.
  ///
  /// In en, this message translates to:
  /// **'Shapes'**
  String get shapeTool;

  /// No description provided for @shapeTriangle.
  ///
  /// In en, this message translates to:
  /// **'Triangle'**
  String get shapeTriangle;

  /// No description provided for @shapeRect.
  ///
  /// In en, this message translates to:
  /// **'Rectangle'**
  String get shapeRect;

  /// No description provided for @shapeCircle.
  ///
  /// In en, this message translates to:
  /// **'Circle'**
  String get shapeCircle;

  /// No description provided for @shapeLockRatio.
  ///
  /// In en, this message translates to:
  /// **'Lock ratio'**
  String get shapeLockRatio;

  /// No description provided for @textTool.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get textTool;

  /// No description provided for @eraserTool.
  ///
  /// In en, this message translates to:
  /// **'Eraser'**
  String get eraserTool;

  /// No description provided for @fillTool.
  ///
  /// In en, this message translates to:
  /// **'Paint bucket'**
  String get fillTool;

  /// No description provided for @eyedropperTool.
  ///
  /// In en, this message translates to:
  /// **'Eyedropper'**
  String get eyedropperTool;

  /// No description provided for @stickyTool.
  ///
  /// In en, this message translates to:
  /// **'Sticky note'**
  String get stickyTool;

  /// No description provided for @stickyOptions.
  ///
  /// In en, this message translates to:
  /// **'Sticky note options'**
  String get stickyOptions;

  /// No description provided for @stickyDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete sticky note'**
  String get stickyDelete;

  /// No description provided for @colorWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get colorWhite;

  /// No description provided for @laserTool.
  ///
  /// In en, this message translates to:
  /// **'Laser pointer'**
  String get laserTool;

  /// No description provided for @laserOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Laser pointer settings'**
  String get laserOptionsTitle;

  /// No description provided for @laserModeTracker.
  ///
  /// In en, this message translates to:
  /// **'Trail'**
  String get laserModeTracker;

  /// No description provided for @laserModePointer.
  ///
  /// In en, this message translates to:
  /// **'Pointer'**
  String get laserModePointer;

  /// No description provided for @eyedropperTransparent.
  ///
  /// In en, this message translates to:
  /// **'That spot is transparent, so the color was not changed.'**
  String get eyedropperTransparent;

  /// No description provided for @fillColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get fillColor;

  /// No description provided for @fillOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Paint bucket options'**
  String get fillOptionsTitle;

  /// No description provided for @fillTolerance.
  ///
  /// In en, this message translates to:
  /// **'Tolerance'**
  String get fillTolerance;

  /// No description provided for @fillGap.
  ///
  /// In en, this message translates to:
  /// **'Close gaps'**
  String get fillGap;

  /// No description provided for @fillSimplified.
  ///
  /// In en, this message translates to:
  /// **'The area was too detailed, so its outline was simplified.'**
  String get fillSimplified;

  /// No description provided for @fillFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t fill that area.'**
  String get fillFailed;

  /// No description provided for @eraserOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Eraser options'**
  String get eraserOptionsTitle;

  /// No description provided for @eraserSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get eraserSize;

  /// No description provided for @eraserSizeDecrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease size'**
  String get eraserSizeDecrease;

  /// No description provided for @eraserSizeIncrease.
  ///
  /// In en, this message translates to:
  /// **'Increase size'**
  String get eraserSizeIncrease;

  /// No description provided for @eraserModeStroke.
  ///
  /// In en, this message translates to:
  /// **'Stroke'**
  String get eraserModeStroke;

  /// No description provided for @eraserModePartial.
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get eraserModePartial;

  /// No description provided for @eraserReturnToPen.
  ///
  /// In en, this message translates to:
  /// **'Return to pen when done erasing'**
  String get eraserReturnToPen;

  /// No description provided for @eraserAnnounceStroke.
  ///
  /// In en, this message translates to:
  /// **'Erase whole strokes'**
  String get eraserAnnounceStroke;

  /// No description provided for @eraserAnnouncePartial.
  ///
  /// In en, this message translates to:
  /// **'Partial erase'**
  String get eraserAnnouncePartial;

  /// No description provided for @eraseNotApplied.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t erase.'**
  String get eraseNotApplied;

  /// No description provided for @imageTool.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get imageTool;

  /// No description provided for @imageFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get imageFromGallery;

  /// No description provided for @imageFromCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get imageFromCamera;

  /// No description provided for @imageTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Images larger than 10 MB cannot be added.'**
  String get imageTooLarge;

  /// No description provided for @imageUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This image format cannot be added. Only JPEG, PNG and WebP work.'**
  String get imageUnsupported;

  /// No description provided for @imageConvertFailed.
  ///
  /// In en, this message translates to:
  /// **'The image could not be converted, so it was not added.'**
  String get imageConvertFailed;

  /// No description provided for @imageConverted.
  ///
  /// In en, this message translates to:
  /// **'Converted to JPEG and added.'**
  String get imageConverted;

  /// No description provided for @imageStoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the image.'**
  String get imageStoreFailed;

  /// No description provided for @imagePermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Permission needed'**
  String get imagePermissionTitle;

  /// No description provided for @imagePermissionReason.
  ///
  /// In en, this message translates to:
  /// **'Adding a photo needs camera or photo access. Allow it in Settings.'**
  String get imagePermissionReason;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @imageSemantics.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get imageSemantics;

  /// No description provided for @imagePendingSemantics.
  ///
  /// In en, this message translates to:
  /// **'waiting to be saved'**
  String get imagePendingSemantics;

  /// No description provided for @imageDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading image'**
  String get imageDownloading;

  /// No description provided for @imageDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get imageDownloadFailed;

  /// No description provided for @imageRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get imageRetry;

  /// No description provided for @fontSize.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get fontSize;

  /// No description provided for @fontSizeValue.
  ///
  /// In en, this message translates to:
  /// **'Font size {size}'**
  String fontSizeValue(String size);

  /// No description provided for @textColor.
  ///
  /// In en, this message translates to:
  /// **'Text color'**
  String get textColor;

  /// No description provided for @bold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get bold;

  /// No description provided for @italic.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get italic;

  /// No description provided for @on.
  ///
  /// In en, this message translates to:
  /// **'on'**
  String get on;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'off'**
  String get off;

  /// No description provided for @lineSelected.
  ///
  /// In en, this message translates to:
  /// **'Line selected. Drag an end handle to change its length and angle.'**
  String get lineSelected;

  /// No description provided for @shapeSelected.
  ///
  /// In en, this message translates to:
  /// **'Shape selected. Drag a corner handle to resize, the top handle to rotate.'**
  String get shapeSelected;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{n} selected'**
  String selectedCount(int n);

  /// No description provided for @colorDarkGray.
  ///
  /// In en, this message translates to:
  /// **'Dark gray'**
  String get colorDarkGray;

  /// No description provided for @colorRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get colorRed;

  /// No description provided for @colorOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get colorOrange;

  /// No description provided for @colorGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get colorGreen;

  /// No description provided for @colorTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get colorTeal;

  /// No description provided for @colorIndigo.
  ///
  /// In en, this message translates to:
  /// **'Indigo'**
  String get colorIndigo;

  /// No description provided for @colorPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get colorPurple;

  /// No description provided for @colorPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get colorPink;

  /// No description provided for @colorBrown.
  ///
  /// In en, this message translates to:
  /// **'Brown'**
  String get colorBrown;

  /// No description provided for @colorSky.
  ///
  /// In en, this message translates to:
  /// **'Sky'**
  String get colorSky;

  /// No description provided for @colorLavender.
  ///
  /// In en, this message translates to:
  /// **'Lavender'**
  String get colorLavender;

  /// No description provided for @toolPen.
  ///
  /// In en, this message translates to:
  /// **'Pen'**
  String get toolPen;

  /// No description provided for @toolHighlighter.
  ///
  /// In en, this message translates to:
  /// **'Highlighter'**
  String get toolHighlighter;

  /// No description provided for @toolFountain.
  ///
  /// In en, this message translates to:
  /// **'Fountain pen'**
  String get toolFountain;

  /// No description provided for @toolPencil.
  ///
  /// In en, this message translates to:
  /// **'Pencil'**
  String get toolPencil;

  /// No description provided for @toolTape.
  ///
  /// In en, this message translates to:
  /// **'Answer tape'**
  String get toolTape;

  /// No description provided for @toolAirbrush.
  ///
  /// In en, this message translates to:
  /// **'Airbrush'**
  String get toolAirbrush;

  /// No description provided for @toolMarker.
  ///
  /// In en, this message translates to:
  /// **'Marker'**
  String get toolMarker;

  /// No description provided for @toolPaintbrush.
  ///
  /// In en, this message translates to:
  /// **'Paintbrush'**
  String get toolPaintbrush;

  /// No description provided for @toolWatercolor.
  ///
  /// In en, this message translates to:
  /// **'Watercolor'**
  String get toolWatercolor;

  /// No description provided for @toolCrayon.
  ///
  /// In en, this message translates to:
  /// **'Crayon'**
  String get toolCrayon;

  /// No description provided for @toolCharcoal.
  ///
  /// In en, this message translates to:
  /// **'Charcoal'**
  String get toolCharcoal;

  /// No description provided for @toolSpray.
  ///
  /// In en, this message translates to:
  /// **'Spray'**
  String get toolSpray;

  /// No description provided for @tapeClosedSemantics.
  ///
  /// In en, this message translates to:
  /// **'Hidden answer, press to show'**
  String get tapeClosedSemantics;

  /// No description provided for @tapeOpenSemantics.
  ///
  /// In en, this message translates to:
  /// **'Answer shown, press to hide'**
  String get tapeOpenSemantics;

  /// No description provided for @kindSlotLabel.
  ///
  /// In en, this message translates to:
  /// **'{kind}, {color}, width {width}'**
  String kindSlotLabel(String kind, String color, String width);

  /// No description provided for @recentColors.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recentColors;

  /// No description provided for @widthDecrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease thickness'**
  String get widthDecrease;

  /// No description provided for @widthIncrease.
  ///
  /// In en, this message translates to:
  /// **'Increase thickness'**
  String get widthIncrease;

  /// No description provided for @colorPickerApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get colorPickerApply;

  /// No description provided for @colorPickerCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get colorPickerCancel;

  /// No description provided for @colorHue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get colorHue;

  /// No description provided for @colorSaturation.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get colorSaturation;

  /// No description provided for @colorBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get colorBrightness;

  /// No description provided for @customColorSlotLabel.
  ///
  /// In en, this message translates to:
  /// **'Custom color {hex}'**
  String customColorSlotLabel(String hex);

  /// No description provided for @toolsButton.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get toolsButton;

  /// No description provided for @toolbarStyle.
  ///
  /// In en, this message translates to:
  /// **'Toolbar style'**
  String get toolbarStyle;

  /// No description provided for @toolbarStyleSlots.
  ///
  /// In en, this message translates to:
  /// **'Pen slots'**
  String get toolbarStyleSlots;

  /// No description provided for @toolbarStyleSplit.
  ///
  /// In en, this message translates to:
  /// **'Pens and colors'**
  String get toolbarStyleSplit;

  /// No description provided for @addPen.
  ///
  /// In en, this message translates to:
  /// **'Add pen'**
  String get addPen;

  /// No description provided for @addPenConfirm.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addPenConfirm;

  /// No description provided for @deletePen.
  ///
  /// In en, this message translates to:
  /// **'Delete pen'**
  String get deletePen;

  /// No description provided for @splitAddColor.
  ///
  /// In en, this message translates to:
  /// **'Add color'**
  String get splitAddColor;

  /// No description provided for @splitColorLabel.
  ///
  /// In en, this message translates to:
  /// **'Color: {name}'**
  String splitColorLabel(String name);

  /// No description provided for @splitWidthLabel.
  ///
  /// In en, this message translates to:
  /// **'Width {width} pt'**
  String splitWidthLabel(String width);

  /// No description provided for @splitOpacityLabel.
  ///
  /// In en, this message translates to:
  /// **'Opacity {percent}'**
  String splitOpacityLabel(String percent);

  /// No description provided for @toolArea.
  ///
  /// In en, this message translates to:
  /// **'Tool area'**
  String get toolArea;

  /// No description provided for @toolAreaInline.
  ///
  /// In en, this message translates to:
  /// **'Show on toolbar'**
  String get toolAreaInline;

  /// No description provided for @toolAreaPopup.
  ///
  /// In en, this message translates to:
  /// **'Open on tap'**
  String get toolAreaPopup;

  /// No description provided for @visibleToolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tools shown at once'**
  String get visibleToolsTitle;

  /// No description provided for @visibleToolsLess.
  ///
  /// In en, this message translates to:
  /// **'Show fewer tools'**
  String get visibleToolsLess;

  /// No description provided for @visibleToolsMore.
  ///
  /// In en, this message translates to:
  /// **'Show more tools'**
  String get visibleToolsMore;

  /// No description provided for @palettePenTitle.
  ///
  /// In en, this message translates to:
  /// **'Pen and highlighter palette'**
  String get palettePenTitle;

  /// No description provided for @paletteAdd.
  ///
  /// In en, this message translates to:
  /// **'Add color'**
  String get paletteAdd;

  /// No description provided for @paletteReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get paletteReset;

  /// No description provided for @paletteFull.
  ///
  /// In en, this message translates to:
  /// **'A palette holds at most 18 colors.'**
  String get paletteFull;

  /// No description provided for @paletteEarlier.
  ///
  /// In en, this message translates to:
  /// **'Move {color} earlier'**
  String paletteEarlier(String color);

  /// No description provided for @paletteLater.
  ///
  /// In en, this message translates to:
  /// **'Move {color} later'**
  String paletteLater(String color);

  /// No description provided for @paletteRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {color}'**
  String paletteRemove(String color);

  /// No description provided for @penOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Write with pen only'**
  String get penOnlyTitle;

  /// No description provided for @penOnlyAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get penOnlyAuto;

  /// No description provided for @penOnlyOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get penOnlyOn;

  /// No description provided for @penOnlyOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get penOnlyOff;

  /// No description provided for @toolbarMove.
  ///
  /// In en, this message translates to:
  /// **'Move toolbar'**
  String get toolbarMove;

  /// No description provided for @dockTop.
  ///
  /// In en, this message translates to:
  /// **'Top'**
  String get dockTop;

  /// No description provided for @dockLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get dockLeft;

  /// No description provided for @dockRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get dockRight;

  /// No description provided for @dockBottom.
  ///
  /// In en, this message translates to:
  /// **'Bottom'**
  String get dockBottom;

  /// No description provided for @toolbarDocked.
  ///
  /// In en, this message translates to:
  /// **'Toolbar docked: {place}'**
  String toolbarDocked(String place);

  /// No description provided for @noteChip.
  ///
  /// In en, this message translates to:
  /// **'{title} · {n}/{total}'**
  String noteChip(String title, int n, int total);

  /// No description provided for @noteBackTo.
  ///
  /// In en, this message translates to:
  /// **'Back to ‘{title}’'**
  String noteBackTo(String title);

  /// No description provided for @noteOpened.
  ///
  /// In en, this message translates to:
  /// **'‘{title}’ opened'**
  String noteOpened(String title);

  /// No description provided for @noteBackUndo.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get noteBackUndo;

  /// No description provided for @pageOverviewOpen.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get pageOverviewOpen;

  /// No description provided for @pageOverviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get pageOverviewTitle;

  /// No description provided for @pageAdd.
  ///
  /// In en, this message translates to:
  /// **'Add page'**
  String get pageAdd;

  /// No description provided for @pageSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get pageSelect;

  /// No description provided for @pageMenu.
  ///
  /// In en, this message translates to:
  /// **'Page menu'**
  String get pageMenu;

  /// No description provided for @pageCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get pageCurrent;

  /// No description provided for @pageConflictBadge.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get pageConflictBadge;

  /// No description provided for @pageOutOfBoundsBadge.
  ///
  /// In en, this message translates to:
  /// **'{n} elements outside the page'**
  String pageOutOfBoundsBadge(int n);

  /// No description provided for @pageLandscape.
  ///
  /// In en, this message translates to:
  /// **'landscape'**
  String get pageLandscape;

  /// No description provided for @pagePortrait.
  ///
  /// In en, this message translates to:
  /// **'portrait'**
  String get pagePortrait;

  /// No description provided for @pageAdded.
  ///
  /// In en, this message translates to:
  /// **'Page {n} added'**
  String pageAdded(int n);

  /// No description provided for @pageDeleted.
  ///
  /// In en, this message translates to:
  /// **'Page {n} deleted'**
  String pageDeleted(int n);

  /// No description provided for @pageDuplicated.
  ///
  /// In en, this message translates to:
  /// **'Page {n} duplicated'**
  String pageDuplicated(int n);

  /// No description provided for @pageUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get pageUndo;

  /// No description provided for @pageDeleteContentConfirm.
  ///
  /// In en, this message translates to:
  /// **'Some of these pages have content. Delete them anyway?'**
  String get pageDeleteContentConfirm;

  /// No description provided for @pageDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get pageDuplicate;

  /// No description provided for @pageDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get pageDelete;

  /// No description provided for @pagePullMore.
  ///
  /// In en, this message translates to:
  /// **'Keep pulling to add a page'**
  String get pagePullMore;

  /// No description provided for @pagePullRelease.
  ///
  /// In en, this message translates to:
  /// **'Release to add a page'**
  String get pagePullRelease;

  /// No description provided for @pageSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String pageSelected(int count);

  /// No description provided for @pageSelectDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get pageSelectDone;

  /// No description provided for @pageMoveEarlier.
  ///
  /// In en, this message translates to:
  /// **'Move earlier'**
  String get pageMoveEarlier;

  /// No description provided for @pageMoveLater.
  ///
  /// In en, this message translates to:
  /// **'Move later'**
  String get pageMoveLater;

  /// No description provided for @pageMoveFirst.
  ///
  /// In en, this message translates to:
  /// **'Move to start'**
  String get pageMoveFirst;

  /// No description provided for @pageMoveLast.
  ///
  /// In en, this message translates to:
  /// **'Move to end'**
  String get pageMoveLast;

  /// No description provided for @pageMoved.
  ///
  /// In en, this message translates to:
  /// **'Page {n} moved to position {pos}'**
  String pageMoved(int n, int pos);

  /// No description provided for @pagesMoved.
  ///
  /// In en, this message translates to:
  /// **'{count} pages moved'**
  String pagesMoved(int count);

  /// No description provided for @pagesDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count} pages deleted'**
  String pagesDeleted(int count);

  /// No description provided for @pagesDuplicated.
  ///
  /// In en, this message translates to:
  /// **'{count} pages duplicated'**
  String pagesDuplicated(int count);

  /// No description provided for @pageBackgroundShort.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get pageBackgroundShort;

  /// No description provided for @pageChangeBackground.
  ///
  /// In en, this message translates to:
  /// **'Change background'**
  String get pageChangeBackground;

  /// No description provided for @pageToLandscape.
  ///
  /// In en, this message translates to:
  /// **'Make landscape'**
  String get pageToLandscape;

  /// No description provided for @pageToPortrait.
  ///
  /// In en, this message translates to:
  /// **'Make portrait'**
  String get pageToPortrait;

  /// No description provided for @pageBackgroundChanged.
  ///
  /// In en, this message translates to:
  /// **'Page {n} background changed'**
  String pageBackgroundChanged(int n);

  /// No description provided for @pagesBackgroundChanged.
  ///
  /// In en, this message translates to:
  /// **'Background of {count} pages changed'**
  String pagesBackgroundChanged(int count);

  /// No description provided for @pageTurnedLandscape.
  ///
  /// In en, this message translates to:
  /// **'Page {n} is now landscape'**
  String pageTurnedLandscape(int n);

  /// No description provided for @pageTurnedPortrait.
  ///
  /// In en, this message translates to:
  /// **'Page {n} is now portrait'**
  String pageTurnedPortrait(int n);

  /// No description provided for @allNotes.
  ///
  /// In en, this message translates to:
  /// **'All notes'**
  String get allNotes;

  /// No description provided for @folderAdd.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get folderAdd;

  /// No description provided for @folderMenu.
  ///
  /// In en, this message translates to:
  /// **'{name} menu'**
  String folderMenu(String name);

  /// No description provided for @folderNewSub.
  ///
  /// In en, this message translates to:
  /// **'New subfolder'**
  String get folderNewSub;

  /// No description provided for @folderRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get folderRename;

  /// No description provided for @folderMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get folderMove;

  /// No description provided for @folderDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get folderDelete;

  /// No description provided for @folderNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get folderNameLabel;

  /// No description provided for @folderNameTooLong.
  ///
  /// In en, this message translates to:
  /// **'A folder name can have up to 100 characters.'**
  String get folderNameTooLong;

  /// No description provided for @folderSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get folderSave;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search titles'**
  String get searchHint;

  /// No description provided for @searchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get searchClear;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No notes match ‘{q}’'**
  String searchNoResults(String q);

  /// No description provided for @searchResultCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 note} other{{n} notes}}'**
  String searchResultCount(int n);

  /// No description provided for @folderEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notes in this folder'**
  String get folderEmpty;

  /// No description provided for @folderDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{This folder goes to the app trash.} =1{This folder and its note go to the app trash.} other{This folder and its {n} notes go to the app trash.}}'**
  String folderDeleteBody(int n);

  /// No description provided for @folderDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get folderDeleteConfirm;

  /// No description provided for @folderTopLevel.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get folderTopLevel;

  /// No description provided for @folderColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get folderColor;

  /// No description provided for @folderColorDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get folderColorDefault;

  /// No description provided for @folderColorOption.
  ///
  /// In en, this message translates to:
  /// **'Color {n}'**
  String folderColorOption(int n);

  /// No description provided for @folderMoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Move \"{name}\" to'**
  String folderMoveTitle(String name);

  /// No description provided for @folderMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved \"{name}\"'**
  String folderMoved(String name);

  /// No description provided for @folderFailed.
  ///
  /// In en, this message translates to:
  /// **'The folder could not be changed.'**
  String get folderFailed;

  /// No description provided for @noteRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get noteRename;

  /// No description provided for @noteMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get noteMove;

  /// No description provided for @noteMoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Move \"{name}\" to'**
  String noteMoveTitle(String name);

  /// No description provided for @noteMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved to \"{name}\"'**
  String noteMoved(String name);

  /// No description provided for @noteTitleTooLong.
  ///
  /// In en, this message translates to:
  /// **'A note title is 100 characters at most.'**
  String get noteTitleTooLong;

  /// No description provided for @noteActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not change the note.'**
  String get noteActionFailed;

  /// No description provided for @noteCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get noteCover;

  /// No description provided for @noteChangeCover.
  ///
  /// In en, this message translates to:
  /// **'Change cover'**
  String get noteChangeCover;

  /// No description provided for @coverNone.
  ///
  /// In en, this message translates to:
  /// **'No cover'**
  String get coverNone;

  /// No description provided for @coverOptionSelected.
  ///
  /// In en, this message translates to:
  /// **'Cover, {name}, selected'**
  String coverOptionSelected(String name);

  /// No description provided for @coverOptionUnselected.
  ///
  /// In en, this message translates to:
  /// **'Cover, {name}'**
  String coverOptionUnselected(String name);

  /// No description provided for @exportMenu.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportMenu;

  /// No description provided for @exportPngMenu.
  ///
  /// In en, this message translates to:
  /// **'Export PNG'**
  String get exportPngMenu;

  /// No description provided for @exportPngTitle.
  ///
  /// In en, this message translates to:
  /// **'PNG size'**
  String get exportPngTitle;

  /// No description provided for @exportPngTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Too large to export. Make the canvas smaller.'**
  String get exportPngTooLarge;

  /// No description provided for @exportSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved: {name}'**
  String exportSaved(String name);

  /// No description provided for @exportShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get exportShare;

  /// No description provided for @exportSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save.'**
  String get exportSaveFailed;

  /// No description provided for @exportPngFailed.
  ///
  /// In en, this message translates to:
  /// **'PNG export failed.'**
  String get exportPngFailed;

  /// No description provided for @exportPngBackground.
  ///
  /// In en, this message translates to:
  /// **'Include background'**
  String get exportPngBackground;

  /// No description provided for @exportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export as PDF'**
  String get exportTitle;

  /// No description provided for @exportRangeAll.
  ///
  /// In en, this message translates to:
  /// **'All pages'**
  String get exportRangeAll;

  /// No description provided for @exportRangeCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current page'**
  String get exportRangeCurrent;

  /// No description provided for @exportRangeCustom.
  ///
  /// In en, this message translates to:
  /// **'Page range'**
  String get exportRangeCustom;

  /// No description provided for @exportRangeLabel.
  ///
  /// In en, this message translates to:
  /// **'Pages, for example 3-7'**
  String get exportRangeLabel;

  /// No description provided for @exportErrEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter the pages to export.'**
  String get exportErrEmpty;

  /// No description provided for @exportErrFormat.
  ///
  /// In en, this message translates to:
  /// **'Use a page number or a range like 3-7.'**
  String get exportErrFormat;

  /// No description provided for @exportErrReversed.
  ///
  /// In en, this message translates to:
  /// **'The first page must not come after the last.'**
  String get exportErrReversed;

  /// No description provided for @exportErrOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'Pages must be between 1 and {count}.'**
  String exportErrOutOfRange(int count);

  /// No description provided for @exportStickies.
  ///
  /// In en, this message translates to:
  /// **'Include sticky notes'**
  String get exportStickies;

  /// No description provided for @exportStart.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportStart;

  /// No description provided for @exportProgress.
  ///
  /// In en, this message translates to:
  /// **'Making PDF · {done}/{total} pages'**
  String exportProgress(int done, int total);

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not make the PDF.'**
  String get exportFailed;

  /// No description provided for @exportPdfMissing.
  ///
  /// In en, this message translates to:
  /// **'The original PDF has not been downloaded yet, so it cannot be exported.'**
  String get exportPdfMissing;

  /// No description provided for @exportAssetMissing.
  ///
  /// In en, this message translates to:
  /// **'Some images are not on this device yet. Connect to the internet to download them, then try again.'**
  String get exportAssetMissing;

  /// No description provided for @folderParentCard.
  ///
  /// In en, this message translates to:
  /// **'Up one folder'**
  String get folderParentCard;

  /// No description provided for @folderOpenHint.
  ///
  /// In en, this message translates to:
  /// **'Opens the folder'**
  String get folderOpenHint;

  /// No description provided for @folderDropHint.
  ///
  /// In en, this message translates to:
  /// **'Press and hold, then drag onto a folder to move'**
  String get folderDropHint;

  /// No description provided for @selectCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel selection'**
  String get selectCancel;

  /// No description provided for @selectMove.
  ///
  /// In en, this message translates to:
  /// **'Move selected notes'**
  String get selectMove;

  /// No description provided for @selectDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete selected notes'**
  String get selectDelete;

  /// No description provided for @notesDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Delete this note? It moves to the trash, where you can restore it.} other{Delete these {n} notes? They move to the trash, where you can restore them.}}'**
  String notesDeleteBody(int n);

  /// No description provided for @notesMoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Move {n} notes to'**
  String notesMoveTitle(int n);

  /// No description provided for @notesMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved {n} notes to \"{name}\"'**
  String notesMoved(int n, String name);

  /// No description provided for @searchOpen.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchOpen;

  /// No description provided for @pdfImport.
  ///
  /// In en, this message translates to:
  /// **'Import PDF'**
  String get pdfImport;

  /// No description provided for @pdfImportProgress.
  ///
  /// In en, this message translates to:
  /// **'Importing PDF · {done}/{total} pages'**
  String pdfImportProgress(int done, int total);

  /// No description provided for @pdfErrTooLarge.
  ///
  /// In en, this message translates to:
  /// **'PDFs larger than 100 MB cannot be imported.'**
  String get pdfErrTooLarge;

  /// No description provided for @pdfErrTooManyPages.
  ///
  /// In en, this message translates to:
  /// **'PDFs longer than 500 pages cannot be imported.'**
  String get pdfErrTooManyPages;

  /// No description provided for @pdfErrEncrypted.
  ///
  /// In en, this message translates to:
  /// **'Password-protected PDFs cannot be imported.'**
  String get pdfErrEncrypted;

  /// No description provided for @pdfErrUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This file cannot be read.'**
  String get pdfErrUnreadable;

  /// No description provided for @pdfImportSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the PDF as a note.'**
  String get pdfImportSaveFailed;

  /// No description provided for @linkEdit.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get linkEdit;

  /// No description provided for @linkAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get linkAddress;

  /// No description provided for @linkAddressInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an address that starts with http:// or https://'**
  String get linkAddressInvalid;

  /// No description provided for @linkSetAddress.
  ///
  /// In en, this message translates to:
  /// **'Link to address'**
  String get linkSetAddress;

  /// No description provided for @linkToPage.
  ///
  /// In en, this message translates to:
  /// **'Link to page'**
  String get linkToPage;

  /// No description provided for @linkPage.
  ///
  /// In en, this message translates to:
  /// **'Page {n}'**
  String linkPage(int n);

  /// No description provided for @linkRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove link'**
  String get linkRemove;

  /// No description provided for @linkMoved.
  ///
  /// In en, this message translates to:
  /// **'Went to the linked page'**
  String get linkMoved;

  /// No description provided for @linkBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get linkBack;

  /// No description provided for @linkNotInNote.
  ///
  /// In en, this message translates to:
  /// **'The linked page is not in this note'**
  String get linkNotInNote;

  /// No description provided for @linkConfirm.
  ///
  /// In en, this message translates to:
  /// **'Open this address?'**
  String get linkConfirm;

  /// No description provided for @linkOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get linkOpen;

  /// No description provided for @linkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the address'**
  String get linkOpenFailed;

  /// No description provided for @pdfDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading PDF'**
  String get pdfDownloading;

  /// No description provided for @pdfDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download the PDF'**
  String get pdfDownloadFailed;

  /// No description provided for @pdfPageSemantics.
  ///
  /// In en, this message translates to:
  /// **'PDF page'**
  String get pdfPageSemantics;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help and gestures'**
  String get helpTitle;

  /// No description provided for @helpGesturesHeader.
  ///
  /// In en, this message translates to:
  /// **'Gestures'**
  String get helpGesturesHeader;

  /// No description provided for @helpOneFinger.
  ///
  /// In en, this message translates to:
  /// **'One finger'**
  String get helpOneFinger;

  /// No description provided for @helpOneFingerBody.
  ///
  /// In en, this message translates to:
  /// **'Writes, unless writing with pen only applies. Then it only moves the view, which One-finger scroll in Settings can turn off.'**
  String get helpOneFingerBody;

  /// No description provided for @helpTwoFingers.
  ///
  /// In en, this message translates to:
  /// **'Two fingers'**
  String get helpTwoFingers;

  /// No description provided for @helpTwoFingersBody.
  ///
  /// In en, this message translates to:
  /// **'Pinch to zoom and drag to move the view. Once a drag starts, the zoom stays put until you lift your fingers.'**
  String get helpTwoFingersBody;

  /// No description provided for @helpThreeFingers.
  ///
  /// In en, this message translates to:
  /// **'Three fingers'**
  String get helpThreeFingers;

  /// No description provided for @helpThreeFingersBody.
  ///
  /// In en, this message translates to:
  /// **'Swipe sideways to go to the previous or next note.'**
  String get helpThreeFingersBody;

  /// No description provided for @helpPenButton.
  ///
  /// In en, this message translates to:
  /// **'Pen button or pen end'**
  String get helpPenButton;

  /// No description provided for @helpPenButtonBody.
  ///
  /// In en, this message translates to:
  /// **'Hold the button while writing, or turn the pen around, to erase.'**
  String get helpPenButtonBody;

  /// No description provided for @helpPenOnlyHeader.
  ///
  /// In en, this message translates to:
  /// **'Write with pen only'**
  String get helpPenOnlyHeader;

  /// No description provided for @helpPenOnlyBody.
  ///
  /// In en, this message translates to:
  /// **'Auto: once the pen has been seen on this device, fingers no longer write. On: fingers never write. Off: fingers always write. Two fingers still zoom and move the view. Change it in Settings.'**
  String get helpPenOnlyBody;

  /// No description provided for @helpKeysHeader.
  ///
  /// In en, this message translates to:
  /// **'External keyboard'**
  String get helpKeysHeader;

  /// No description provided for @helpKeyTools.
  ///
  /// In en, this message translates to:
  /// **'P, H, L, E, T: pen, highlighter, lasso, eraser, text. 1 to 9: pick that pen.'**
  String get helpKeyTools;

  /// No description provided for @helpKeyUndo.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+Z: undo. Ctrl+Shift+Z or Ctrl+Y: redo.'**
  String get helpKeyUndo;

  /// No description provided for @helpKeyArrows.
  ///
  /// In en, this message translates to:
  /// **'Arrow keys: move the view.'**
  String get helpKeyArrows;

  /// No description provided for @tutorialNewNote.
  ///
  /// In en, this message translates to:
  /// **'Create a new note here'**
  String get tutorialNewNote;

  /// No description provided for @tutorialFolders.
  ///
  /// In en, this message translates to:
  /// **'Organize notes into folders'**
  String get tutorialFolders;

  /// No description provided for @tutorialSearch.
  ///
  /// In en, this message translates to:
  /// **'Find notes by title'**
  String get tutorialSearch;

  /// No description provided for @tutorialMarket.
  ///
  /// In en, this message translates to:
  /// **'Get papers, covers and brushes here'**
  String get tutorialMarket;

  /// No description provided for @tutorialTools.
  ///
  /// In en, this message translates to:
  /// **'Pick a pen or tool. Tap it again for settings'**
  String get tutorialTools;

  /// No description provided for @tutorialUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo your last action'**
  String get tutorialUndo;

  /// No description provided for @tutorialPages.
  ///
  /// In en, this message translates to:
  /// **'See and reorder pages'**
  String get tutorialPages;

  /// No description provided for @tutorialMore.
  ///
  /// In en, this message translates to:
  /// **'View, export and more are here'**
  String get tutorialMore;

  /// No description provided for @tutorialProducts.
  ///
  /// In en, this message translates to:
  /// **'Browse and tap what you like'**
  String get tutorialProducts;

  /// No description provided for @tutorialProductCard.
  ///
  /// In en, this message translates to:
  /// **'Open an item to get it'**
  String get tutorialProductCard;

  /// No description provided for @tutorialUpload.
  ///
  /// In en, this message translates to:
  /// **'Share your own creations'**
  String get tutorialUpload;

  /// No description provided for @tutorialLabel.
  ///
  /// In en, this message translates to:
  /// **'Tutorial'**
  String get tutorialLabel;

  /// No description provided for @tutorialSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get tutorialSkip;

  /// No description provided for @tutorialNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get tutorialNext;

  /// No description provided for @tutorialDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get tutorialDone;

  /// No description provided for @tutorialReplay.
  ///
  /// In en, this message translates to:
  /// **'Show tutorials again'**
  String get tutorialReplay;

  /// No description provided for @gestureValueSize.
  ///
  /// In en, this message translates to:
  /// **'{v} pt'**
  String gestureValueSize(String v);

  /// No description provided for @gestureValuePercent.
  ///
  /// In en, this message translates to:
  /// **'{v}%'**
  String gestureValuePercent(String v);

  /// No description provided for @trash.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get trash;

  /// No description provided for @trashEmpty.
  ///
  /// In en, this message translates to:
  /// **'The trash is empty.'**
  String get trashEmpty;

  /// No description provided for @trashNoteBanner.
  ///
  /// In en, this message translates to:
  /// **'This note is in the trash. Restore it to write in it again.'**
  String get trashNoteBanner;

  /// No description provided for @trashRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get trashRestore;

  /// No description provided for @trashPurge.
  ///
  /// In en, this message translates to:
  /// **'Delete forever'**
  String get trashPurge;

  /// No description provided for @trashPurgeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Tap again to delete forever'**
  String get trashPurgeConfirm;

  /// No description provided for @trashEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'Empty trash'**
  String get trashEmptyAction;

  /// No description provided for @trashEmptyConfirm.
  ///
  /// In en, this message translates to:
  /// **'Tap again to delete everything forever'**
  String get trashEmptyConfirm;

  /// No description provided for @trashRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get trashRestored;

  /// No description provided for @trashRestoredRoot.
  ///
  /// In en, this message translates to:
  /// **'The original folder is gone, so it was restored to the top level'**
  String get trashRestoredRoot;

  /// No description provided for @trashGone.
  ///
  /// In en, this message translates to:
  /// **'This item is already gone.'**
  String get trashGone;

  /// No description provided for @trashFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not finish. Please try again.'**
  String get trashFailed;

  /// No description provided for @trashNotes.
  ///
  /// In en, this message translates to:
  /// **'{n} notes'**
  String trashNotes(int n);

  /// No description provided for @trashKindNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get trashKindNote;

  /// No description provided for @trashKindFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get trashKindFolder;

  /// No description provided for @trashItemSemantics.
  ///
  /// In en, this message translates to:
  /// **'{name}, {kind}, deleted {date}'**
  String trashItemSemantics(String name, String kind, String date);

  /// No description provided for @trashItemMenu.
  ///
  /// In en, this message translates to:
  /// **'{name} menu'**
  String trashItemMenu(String name);

  /// No description provided for @trashCannotOpen.
  ///
  /// In en, this message translates to:
  /// **'Cannot open'**
  String get trashCannotOpen;

  /// No description provided for @noteDeleted.
  ///
  /// In en, this message translates to:
  /// **'Moved \"{title}\" to the trash.'**
  String noteDeleted(String title);

  /// No description provided for @notesDeleted.
  ///
  /// In en, this message translates to:
  /// **'Moved {n} notes to the trash.'**
  String notesDeleted(int n);

  /// No description provided for @folderDeleted.
  ///
  /// In en, this message translates to:
  /// **'Moved folder \"{name}\" to the trash.'**
  String folderDeleted(String name);

  /// No description provided for @itemsDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Delete {n} items? Folders go to the trash with their notes. You can restore them from the trash.'**
  String itemsDeleteBody(int n);

  /// No description provided for @itemsMoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Move {n} items to'**
  String itemsMoveTitle(int n);

  /// No description provided for @itemsMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved {n} items to \"{name}\"'**
  String itemsMoved(int n, String name);

  /// No description provided for @itemsDeleted.
  ///
  /// In en, this message translates to:
  /// **'Moved {n} items to the trash.'**
  String itemsDeleted(int n);

  /// No description provided for @brushCurvePressure.
  ///
  /// In en, this message translates to:
  /// **'Width pressure curve'**
  String get brushCurvePressure;

  /// No description provided for @brushCurveSizeTilt.
  ///
  /// In en, this message translates to:
  /// **'Width tilt curve'**
  String get brushCurveSizeTilt;

  /// No description provided for @brushCurveOpacityPressure.
  ///
  /// In en, this message translates to:
  /// **'Opacity pressure curve'**
  String get brushCurveOpacityPressure;

  /// No description provided for @brushCurveOpacityTilt.
  ///
  /// In en, this message translates to:
  /// **'Opacity tilt curve'**
  String get brushCurveOpacityTilt;

  /// No description provided for @brushCurveDensityPressure.
  ///
  /// In en, this message translates to:
  /// **'Density pressure curve'**
  String get brushCurveDensityPressure;

  /// No description provided for @brushWidth.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get brushWidth;

  /// No description provided for @brushLibrary.
  ///
  /// In en, this message translates to:
  /// **'Brush library'**
  String get brushLibrary;

  /// No description provided for @brushAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced brush settings'**
  String get brushAdvanced;

  /// No description provided for @brushOpacity.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get brushOpacity;

  /// No description provided for @brushTexture.
  ///
  /// In en, this message translates to:
  /// **'Texture'**
  String get brushTexture;

  /// No description provided for @brushTexturePlain.
  ///
  /// In en, this message translates to:
  /// **'Plain'**
  String get brushTexturePlain;

  /// No description provided for @brushTexturePencil.
  ///
  /// In en, this message translates to:
  /// **'Pencil grain'**
  String get brushTexturePencil;

  /// No description provided for @brushTextureNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get brushTextureNone;

  /// No description provided for @brushTextureStamp.
  ///
  /// In en, this message translates to:
  /// **'Pencil stamp'**
  String get brushTextureStamp;

  /// No description provided for @brushDensity.
  ///
  /// In en, this message translates to:
  /// **'Density'**
  String get brushDensity;

  /// No description provided for @brushTipImage.
  ///
  /// In en, this message translates to:
  /// **'Tip image'**
  String get brushTipImage;

  /// No description provided for @brushTextureImage.
  ///
  /// In en, this message translates to:
  /// **'Texture image'**
  String get brushTextureImage;

  /// No description provided for @brushImportImage.
  ///
  /// In en, this message translates to:
  /// **'Import image'**
  String get brushImportImage;

  /// No description provided for @brushImageRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get brushImageRemove;

  /// No description provided for @brushImageNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get brushImageNone;

  /// No description provided for @brushImageSet.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get brushImageSet;

  /// No description provided for @brushSpacing.
  ///
  /// In en, this message translates to:
  /// **'Spacing'**
  String get brushSpacing;

  /// No description provided for @brushScatter.
  ///
  /// In en, this message translates to:
  /// **'Scatter'**
  String get brushScatter;

  /// No description provided for @brushRotation.
  ///
  /// In en, this message translates to:
  /// **'Rotation'**
  String get brushRotation;

  /// No description provided for @brushSizeJitter.
  ///
  /// In en, this message translates to:
  /// **'Size jitter'**
  String get brushSizeJitter;

  /// No description provided for @brushOpacityJitter.
  ///
  /// In en, this message translates to:
  /// **'Opacity jitter'**
  String get brushOpacityJitter;

  /// No description provided for @brushAngleJitter.
  ///
  /// In en, this message translates to:
  /// **'Angle jitter'**
  String get brushAngleJitter;

  /// No description provided for @brushTipScale.
  ///
  /// In en, this message translates to:
  /// **'Tip scale'**
  String get brushTipScale;

  /// No description provided for @brushTipRotation.
  ///
  /// In en, this message translates to:
  /// **'Tip rotation'**
  String get brushTipRotation;

  /// No description provided for @brushTipFlip.
  ///
  /// In en, this message translates to:
  /// **'Flip'**
  String get brushTipFlip;

  /// No description provided for @brushFlipNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get brushFlipNone;

  /// No description provided for @brushFlipH.
  ///
  /// In en, this message translates to:
  /// **'Left-right'**
  String get brushFlipH;

  /// No description provided for @brushFlipV.
  ///
  /// In en, this message translates to:
  /// **'Up-down'**
  String get brushFlipV;

  /// No description provided for @brushFlipHV.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get brushFlipHV;

  /// No description provided for @brushTextureScale.
  ///
  /// In en, this message translates to:
  /// **'Texture size'**
  String get brushTextureScale;

  /// No description provided for @brushTextureStrength.
  ///
  /// In en, this message translates to:
  /// **'Texture strength'**
  String get brushTextureStrength;

  /// No description provided for @brushStabilizer.
  ///
  /// In en, this message translates to:
  /// **'Stabilizer'**
  String get brushStabilizer;

  /// No description provided for @brushValueDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get brushValueDefault;

  /// No description provided for @brushResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get brushResetDefault;

  /// No description provided for @brushImageUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Only PNG and WebP images can be imported.'**
  String get brushImageUnsupported;

  /// No description provided for @brushImageTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Images larger than 2 MB cannot be imported.'**
  String get brushImageTooLarge;

  /// No description provided for @brushImageTooManyPixels.
  ///
  /// In en, this message translates to:
  /// **'Images wider or taller than 1024 px cannot be imported.'**
  String get brushImageTooManyPixels;

  /// No description provided for @brushImageUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This image could not be read.'**
  String get brushImageUnreadable;

  /// No description provided for @brushImageBlank.
  ///
  /// In en, this message translates to:
  /// **'This image has nothing to draw with.'**
  String get brushImageBlank;

  /// No description provided for @brushImageStoreFailed.
  ///
  /// In en, this message translates to:
  /// **'The image could not be saved.'**
  String get brushImageStoreFailed;

  /// No description provided for @tiltCurveGraph.
  ///
  /// In en, this message translates to:
  /// **'Tilt curve graph. Tap an empty spot to add a point, move a point with the arrow keys or drag it, drag it out of the graph to delete it'**
  String get tiltCurveGraph;

  /// No description provided for @tiltCurveIn.
  ///
  /// In en, this message translates to:
  /// **'Tilt'**
  String get tiltCurveIn;

  /// No description provided for @tiltCurveOut.
  ///
  /// In en, this message translates to:
  /// **'Effect'**
  String get tiltCurveOut;

  /// No description provided for @opacityCurveGraph.
  ///
  /// In en, this message translates to:
  /// **'Opacity curve graph. Tap an empty spot to add a point, move a point with the arrow keys or drag it, drag it out of the graph to delete it; drag an end point up or down to flip the curve'**
  String get opacityCurveGraph;

  /// No description provided for @opacityCurveIn.
  ///
  /// In en, this message translates to:
  /// **'Pressure'**
  String get opacityCurveIn;

  /// No description provided for @opacityCurveOut.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get opacityCurveOut;

  /// No description provided for @brushPresets.
  ///
  /// In en, this message translates to:
  /// **'Brush presets'**
  String get brushPresets;

  /// No description provided for @brushPresetUse.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get brushPresetUse;

  /// No description provided for @brushPresetDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete preset'**
  String get brushPresetDelete;

  /// No description provided for @brushPresetName.
  ///
  /// In en, this message translates to:
  /// **'Preset name'**
  String get brushPresetName;

  /// No description provided for @brushPresetRename.
  ///
  /// In en, this message translates to:
  /// **'Rename preset'**
  String get brushPresetRename;

  /// No description provided for @brushPresetSave.
  ///
  /// In en, this message translates to:
  /// **'Save preset'**
  String get brushPresetSave;

  /// No description provided for @settingsCategoryGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get settingsCategoryGeneral;

  /// No description provided for @settingsCategoryInput.
  ///
  /// In en, this message translates to:
  /// **'Input and writing'**
  String get settingsCategoryInput;

  /// No description provided for @settingsCategoryTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get settingsCategoryTools;

  /// No description provided for @settingsCategorySupport.
  ///
  /// In en, this message translates to:
  /// **'Help and diagnostics'**
  String get settingsCategorySupport;

  /// No description provided for @settingsCategoryDevInfo.
  ///
  /// In en, this message translates to:
  /// **'Developer info'**
  String get settingsCategoryDevInfo;

  /// No description provided for @devInfoText.
  ///
  /// In en, this message translates to:
  /// **'Everything in this app except the server is open source, so you can help improve it by contributing or opening an issue. We would be grateful for feedback by any route: the GitHub link below, email, a Play Store review and so on.'**
  String get devInfoText;

  /// No description provided for @devInfoEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get devInfoEmail;

  /// No description provided for @devInfoOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link.'**
  String get devInfoOpenFailed;

  /// No description provided for @settingsCategoryAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsCategoryAccount;

  /// No description provided for @settingsCategoryGestures.
  ///
  /// In en, this message translates to:
  /// **'Gesture settings'**
  String get settingsCategoryGestures;

  /// No description provided for @oneFingerScroll.
  ///
  /// In en, this message translates to:
  /// **'One-finger scroll'**
  String get oneFingerScroll;

  /// No description provided for @oneFingerScrollHint.
  ///
  /// In en, this message translates to:
  /// **'Move the view with one finger while writing with pen only'**
  String get oneFingerScrollHint;

  /// No description provided for @gestureTwoPinch.
  ///
  /// In en, this message translates to:
  /// **'Two fingers: pinch'**
  String get gestureTwoPinch;

  /// No description provided for @gestureTwoDrag.
  ///
  /// In en, this message translates to:
  /// **'Two fingers: drag'**
  String get gestureTwoDrag;

  /// No description provided for @gestureThreeHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Three fingers: sideways'**
  String get gestureThreeHorizontal;

  /// No description provided for @gestureThreeVertical.
  ///
  /// In en, this message translates to:
  /// **'Three fingers: up or down'**
  String get gestureThreeVertical;

  /// No description provided for @gestureFourHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Four fingers: sideways'**
  String get gestureFourHorizontal;

  /// No description provided for @gestureFourVertical.
  ///
  /// In en, this message translates to:
  /// **'Four fingers: up or down'**
  String get gestureFourVertical;

  /// No description provided for @gestureActionZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get gestureActionZoom;

  /// No description provided for @gestureActionPan.
  ///
  /// In en, this message translates to:
  /// **'Move view'**
  String get gestureActionPan;

  /// No description provided for @gestureActionNoteMove.
  ///
  /// In en, this message translates to:
  /// **'Previous / next note'**
  String get gestureActionNoteMove;

  /// No description provided for @gestureActionBrushSize.
  ///
  /// In en, this message translates to:
  /// **'Brush size'**
  String get gestureActionBrushSize;

  /// No description provided for @gestureActionOpacity.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get gestureActionOpacity;

  /// No description provided for @gestureActionNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get gestureActionNone;

  /// No description provided for @gestureMovedNotice.
  ///
  /// In en, this message translates to:
  /// **'{action} moved from \"{from}\"'**
  String gestureMovedNotice(String action, String from);

  /// No description provided for @gesturesReset.
  ///
  /// In en, this message translates to:
  /// **'Reset gestures to default'**
  String get gesturesReset;

  /// No description provided for @settingsCategoriesLabel.
  ///
  /// In en, this message translates to:
  /// **'Settings categories'**
  String get settingsCategoriesLabel;

  /// No description provided for @settingsSearchLabel.
  ///
  /// In en, this message translates to:
  /// **'Search settings'**
  String get settingsSearchLabel;

  /// No description provided for @settingsSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get settingsSearchClear;

  /// No description provided for @settingsSearchNone.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get settingsSearchNone;

  /// No description provided for @settingsSearchCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 result} other{{count} results}}'**
  String settingsSearchCount(int count);

  /// No description provided for @backgroundGridSmall.
  ///
  /// In en, this message translates to:
  /// **'Small grid'**
  String get backgroundGridSmall;

  /// No description provided for @backgroundDotSmall.
  ///
  /// In en, this message translates to:
  /// **'Small dot'**
  String get backgroundDotSmall;

  /// No description provided for @backgroundCornell.
  ///
  /// In en, this message translates to:
  /// **'Cornell'**
  String get backgroundCornell;

  /// No description provided for @backgroundCornellLined.
  ///
  /// In en, this message translates to:
  /// **'Lined Cornell'**
  String get backgroundCornellLined;

  /// No description provided for @backgroundLinedWide.
  ///
  /// In en, this message translates to:
  /// **'Wide lined'**
  String get backgroundLinedWide;

  /// No description provided for @pagePaper.
  ///
  /// In en, this message translates to:
  /// **'Paper color'**
  String get pagePaper;

  /// No description provided for @paperWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get paperWhite;

  /// No description provided for @paperCream.
  ///
  /// In en, this message translates to:
  /// **'Cream'**
  String get paperCream;

  /// No description provided for @paperBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get paperBlack;

  /// No description provided for @paperBlackHint.
  ///
  /// In en, this message translates to:
  /// **'On black paper, light pen colors such as white show best.'**
  String get paperBlackHint;

  /// No description provided for @customAddCover.
  ///
  /// In en, this message translates to:
  /// **'Add cover'**
  String get customAddCover;

  /// No description provided for @customAddPaper.
  ///
  /// In en, this message translates to:
  /// **'Add paper'**
  String get customAddPaper;

  /// No description provided for @customMine.
  ///
  /// In en, this message translates to:
  /// **'My images'**
  String get customMine;

  /// No description provided for @customDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get customDelete;

  /// No description provided for @customRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get customRename;

  /// No description provided for @customMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get customMore;

  /// No description provided for @customNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get customNameLabel;

  /// No description provided for @customSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get customSave;

  /// No description provided for @customDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this image from the list?'**
  String get customDeleteTitle;

  /// No description provided for @customDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Notes that already use it keep showing it.'**
  String get customDeleteBody;

  /// No description provided for @customUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Only PNG or JPEG images can be added.'**
  String get customUnsupported;

  /// No description provided for @customTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Images larger than 2 MB cannot be added.'**
  String get customTooLarge;

  /// No description provided for @customTooSmall.
  ///
  /// In en, this message translates to:
  /// **'The image is too small. Both sides must be at least 64 pixels.'**
  String get customTooSmall;

  /// No description provided for @customTooManyPixels.
  ///
  /// In en, this message translates to:
  /// **'The image is too large. Both sides must be at most 4096 pixels.'**
  String get customTooManyPixels;

  /// No description provided for @customLimitReached.
  ///
  /// In en, this message translates to:
  /// **'You can add up to 20. Delete one and try again.'**
  String get customLimitReached;

  /// No description provided for @customPaperPage.
  ///
  /// In en, this message translates to:
  /// **'Added a page with {name}'**
  String customPaperPage(String name);

  /// No description provided for @customPaperNew.
  ///
  /// In en, this message translates to:
  /// **'Add a page with this paper'**
  String get customPaperNew;

  /// No description provided for @customImageName.
  ///
  /// In en, this message translates to:
  /// **'My image {n}'**
  String customImageName(int n);

  /// No description provided for @pagePaperChanged.
  ///
  /// In en, this message translates to:
  /// **'Changed paper color of page {n}'**
  String pagePaperChanged(int n);

  /// No description provided for @pagesPaperChanged.
  ///
  /// In en, this message translates to:
  /// **'Changed paper color of {count} pages'**
  String pagesPaperChanged(int count);

  /// No description provided for @brushBlend.
  ///
  /// In en, this message translates to:
  /// **'Blend mode'**
  String get brushBlend;

  /// No description provided for @brushBlendNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get brushBlendNormal;

  /// No description provided for @brushBlendMultiply.
  ///
  /// In en, this message translates to:
  /// **'Multiply'**
  String get brushBlendMultiply;

  /// No description provided for @brushBlendScreen.
  ///
  /// In en, this message translates to:
  /// **'Screen'**
  String get brushBlendScreen;

  /// No description provided for @brushBlendOverlay.
  ///
  /// In en, this message translates to:
  /// **'Overlay'**
  String get brushBlendOverlay;

  /// No description provided for @brushBlendDarken.
  ///
  /// In en, this message translates to:
  /// **'Darken'**
  String get brushBlendDarken;

  /// No description provided for @brushBlendLighten.
  ///
  /// In en, this message translates to:
  /// **'Lighten'**
  String get brushBlendLighten;

  /// No description provided for @brushFileExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get brushFileExport;

  /// No description provided for @brushFileImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get brushFileImport;

  /// No description provided for @brushFileExportFailed.
  ///
  /// In en, this message translates to:
  /// **'The brush file could not be saved.'**
  String get brushFileExportFailed;

  /// No description provided for @brushFileImported.
  ///
  /// In en, this message translates to:
  /// **'Brush imported as a preset.'**
  String get brushFileImported;

  /// No description provided for @brushFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The brush file is larger than 8 MB.'**
  String get brushFileTooLarge;

  /// No description provided for @brushFileInvalid.
  ///
  /// In en, this message translates to:
  /// **'This is not a valid brush file.'**
  String get brushFileInvalid;

  /// No description provided for @brushFileNewer.
  ///
  /// In en, this message translates to:
  /// **'This brush file was made by a newer version of the app.'**
  String get brushFileNewer;

  /// No description provided for @brushFileAssetBad.
  ///
  /// In en, this message translates to:
  /// **'The images in this brush file are missing or damaged.'**
  String get brushFileAssetBad;

  /// No description provided for @brushFileFull.
  ///
  /// In en, this message translates to:
  /// **'The preset list is full. Delete one first.'**
  String get brushFileFull;

  /// No description provided for @layers.
  ///
  /// In en, this message translates to:
  /// **'Layers'**
  String get layers;

  /// No description provided for @layerName.
  ///
  /// In en, this message translates to:
  /// **'Layer {n}'**
  String layerName(int n);

  /// No description provided for @layerAdd.
  ///
  /// In en, this message translates to:
  /// **'Add layer'**
  String get layerAdd;

  /// No description provided for @layerDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate layer'**
  String get layerDuplicate;

  /// No description provided for @layerMergeDown.
  ///
  /// In en, this message translates to:
  /// **'Merge down'**
  String get layerMergeDown;

  /// No description provided for @layerRename.
  ///
  /// In en, this message translates to:
  /// **'Rename layer'**
  String get layerRename;

  /// No description provided for @layerDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete layer'**
  String get layerDelete;

  /// No description provided for @layerShow.
  ///
  /// In en, this message translates to:
  /// **'Show layer'**
  String get layerShow;

  /// No description provided for @layerHide.
  ///
  /// In en, this message translates to:
  /// **'Hide layer'**
  String get layerHide;

  /// No description provided for @layerOpacity.
  ///
  /// In en, this message translates to:
  /// **'Opacity {p}%'**
  String layerOpacity(int p);

  /// No description provided for @layerMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move layer up'**
  String get layerMoveUp;

  /// No description provided for @layerMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move layer down'**
  String get layerMoveDown;

  /// No description provided for @layerActive.
  ///
  /// In en, this message translates to:
  /// **'Active layer'**
  String get layerActive;

  /// No description provided for @layerSelect.
  ///
  /// In en, this message translates to:
  /// **'Draw on this layer'**
  String get layerSelect;

  /// No description provided for @layerLimit.
  ///
  /// In en, this message translates to:
  /// **'A page has at most 32 layers.'**
  String get layerLimit;

  /// No description provided for @layerLast.
  ///
  /// In en, this message translates to:
  /// **'The last layer cannot be deleted.'**
  String get layerLast;

  /// No description provided for @layerMergeWarnTitle.
  ///
  /// In en, this message translates to:
  /// **'Merge changes the picture'**
  String get layerMergeWarnTitle;

  /// No description provided for @layerMergeWarnBody.
  ///
  /// In en, this message translates to:
  /// **'The two layers differ in visibility, opacity or blend. Merging keeps the settings of the lower layer. Merge anyway?'**
  String get layerMergeWarnBody;

  /// No description provided for @layerMergeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get layerMergeConfirm;

  /// No description provided for @layerMoveTo.
  ///
  /// In en, this message translates to:
  /// **'Move to layer'**
  String get layerMoveTo;

  /// No description provided for @layerMoveToTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to which layer?'**
  String get layerMoveToTitle;

  /// No description provided for @fillSource.
  ///
  /// In en, this message translates to:
  /// **'Fill region from'**
  String get fillSource;

  /// No description provided for @fillSourceLayer.
  ///
  /// In en, this message translates to:
  /// **'Active layer'**
  String get fillSourceLayer;

  /// No description provided for @fillSourceAll.
  ///
  /// In en, this message translates to:
  /// **'All visible'**
  String get fillSourceAll;

  /// No description provided for @puckReset.
  ///
  /// In en, this message translates to:
  /// **'Reset puck position'**
  String get puckReset;

  /// No description provided for @puckLabel.
  ///
  /// In en, this message translates to:
  /// **'Drawing puck. {tool}, size {size}, opacity {opacity} percent. Double tap to open the menu'**
  String puckLabel(String tool, String size, int opacity);

  /// No description provided for @puckLabelBare.
  ///
  /// In en, this message translates to:
  /// **'Drawing puck. {tool}. Double tap to open the menu'**
  String puckLabelBare(String tool);

  /// No description provided for @puckMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move puck up'**
  String get puckMoveUp;

  /// No description provided for @puckMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move puck down'**
  String get puckMoveDown;

  /// No description provided for @puckMoveLeft.
  ///
  /// In en, this message translates to:
  /// **'Move puck left'**
  String get puckMoveLeft;

  /// No description provided for @puckMoveRight.
  ///
  /// In en, this message translates to:
  /// **'Move puck right'**
  String get puckMoveRight;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @favoriteAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get favoriteAdd;

  /// No description provided for @favoriteRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get favoriteRemove;

  /// No description provided for @favoritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet. Tap the star on a note or folder.'**
  String get favoritesEmpty;

  /// No description provided for @noteDock.
  ///
  /// In en, this message translates to:
  /// **'Note tool UI'**
  String get noteDock;

  /// No description provided for @canvasDock.
  ///
  /// In en, this message translates to:
  /// **'Canvas tool UI'**
  String get canvasDock;

  /// No description provided for @dockToolbar.
  ///
  /// In en, this message translates to:
  /// **'Toolbar'**
  String get dockToolbar;

  /// No description provided for @dockPuck.
  ///
  /// In en, this message translates to:
  /// **'Puck'**
  String get dockPuck;

  /// No description provided for @puckDwell.
  ///
  /// In en, this message translates to:
  /// **'Puck dwell time'**
  String get puckDwell;

  /// No description provided for @puckItemBrush.
  ///
  /// In en, this message translates to:
  /// **'Brush'**
  String get puckItemBrush;

  /// No description provided for @puckItemColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get puckItemColor;

  /// No description provided for @puckItemSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get puckItemSize;

  /// No description provided for @puckItemOpacity.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get puckItemOpacity;

  /// No description provided for @puckMenu.
  ///
  /// In en, this message translates to:
  /// **'Tool menu'**
  String get puckMenu;

  /// No description provided for @puckDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get puckDone;

  /// No description provided for @puckMenuOpened.
  ///
  /// In en, this message translates to:
  /// **'Menu opened'**
  String get puckMenuOpened;

  /// No description provided for @puckMenuClosed.
  ///
  /// In en, this message translates to:
  /// **'Menu closed'**
  String get puckMenuClosed;

  /// No description provided for @puckEditing.
  ///
  /// In en, this message translates to:
  /// **'Editing {name}, {value}'**
  String puckEditing(String name, String value);

  /// No description provided for @puckItemSelected.
  ///
  /// In en, this message translates to:
  /// **'{name}, selected'**
  String puckItemSelected(String name);

  /// No description provided for @puckItemValue.
  ///
  /// In en, this message translates to:
  /// **'{name}, {value}. Double tap to adjust'**
  String puckItemValue(String name, String value);

  /// No description provided for @puckItemUnavailable.
  ///
  /// In en, this message translates to:
  /// **'{name}, unavailable'**
  String puckItemUnavailable(String name);

  /// No description provided for @toolVisibilityTitle.
  ///
  /// In en, this message translates to:
  /// **'Show or hide tools'**
  String get toolVisibilityTitle;

  /// No description provided for @toolVisibilityLastPen.
  ///
  /// In en, this message translates to:
  /// **'At least one pen kind stays on'**
  String get toolVisibilityLastPen;

  /// No description provided for @paperVisibilityTitle.
  ///
  /// In en, this message translates to:
  /// **'Show or hide page backgrounds'**
  String get paperVisibilityTitle;

  /// No description provided for @coverVisibilityTitle.
  ///
  /// In en, this message translates to:
  /// **'Show or hide covers'**
  String get coverVisibilityTitle;

  /// No description provided for @market.
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get market;

  /// No description provided for @marketWaking.
  ///
  /// In en, this message translates to:
  /// **'Waking the server. This takes about a minute.'**
  String get marketWaking;

  /// No description provided for @marketOffline.
  ///
  /// In en, this message translates to:
  /// **'The market opens when you are online.'**
  String get marketOffline;

  /// No description provided for @marketError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the market. Try again in a moment.'**
  String get marketError;

  /// No description provided for @marketLoginExpired.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in expired. Sign in again with the account that holds your notes.'**
  String get marketLoginExpired;

  /// No description provided for @marketTermsTitle.
  ///
  /// In en, this message translates to:
  /// **'Market terms'**
  String get marketTermsTitle;

  /// No description provided for @marketTermsLicense.
  ///
  /// In en, this message translates to:
  /// **'You may use received files personally, and what you make with them is free to use. Do not redistribute the files.'**
  String get marketTermsLicense;

  /// No description provided for @marketTermsUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload only what you have the right to share. Uploads are public at once.'**
  String get marketTermsUpload;

  /// No description provided for @marketTermsData.
  ///
  /// In en, this message translates to:
  /// **'The server stores your Google account identifier, email, nickname, terms consent, market activity, and the files, photos, titles and descriptions you upload. Notes are never sent.'**
  String get marketTermsData;

  /// No description provided for @marketTermsDelete.
  ///
  /// In en, this message translates to:
  /// **'A deleted product is hidden at once and erased after 30 days. Files already received remain.'**
  String get marketTermsDelete;

  /// No description provided for @marketTermsLink.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get marketTermsLink;

  /// No description provided for @marketTermsFull.
  ///
  /// In en, this message translates to:
  /// **'Full terms'**
  String get marketTermsFull;

  /// No description provided for @marketAgree.
  ///
  /// In en, this message translates to:
  /// **'Agree'**
  String get marketAgree;

  /// No description provided for @marketLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the page. Try again.'**
  String get marketLinkFailed;

  /// No description provided for @marketTabAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get marketTabAll;

  /// No description provided for @marketRowPopular.
  ///
  /// In en, this message translates to:
  /// **'Popular now'**
  String get marketRowPopular;

  /// No description provided for @marketRowLatest.
  ///
  /// In en, this message translates to:
  /// **'New uploads'**
  String get marketRowLatest;

  /// No description provided for @marketRowBrushes.
  ///
  /// In en, this message translates to:
  /// **'New brushes'**
  String get marketRowBrushes;

  /// No description provided for @marketRowPapers.
  ///
  /// In en, this message translates to:
  /// **'New paper'**
  String get marketRowPapers;

  /// No description provided for @marketSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search titles and nicknames'**
  String get marketSearchHint;

  /// No description provided for @marketSearchClose.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get marketSearchClose;

  /// No description provided for @marketSortNew.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get marketSortNew;

  /// No description provided for @marketSortPopular.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get marketSortPopular;

  /// No description provided for @marketBrowseEmpty.
  ///
  /// In en, this message translates to:
  /// **'No products yet.'**
  String get marketBrowseEmpty;

  /// No description provided for @marketNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results.'**
  String get marketNoResults;

  /// No description provided for @marketReceive.
  ///
  /// In en, this message translates to:
  /// **'Get'**
  String get marketReceive;

  /// No description provided for @marketReceiving.
  ///
  /// In en, this message translates to:
  /// **'Getting'**
  String get marketReceiving;

  /// No description provided for @marketReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get marketReceived;

  /// No description provided for @marketReceivedBrush.
  ///
  /// In en, this message translates to:
  /// **'Added to your brushes'**
  String get marketReceivedBrush;

  /// No description provided for @marketReceivedPaper.
  ///
  /// In en, this message translates to:
  /// **'Added to your paper'**
  String get marketReceivedPaper;

  /// No description provided for @marketReceivedCover.
  ///
  /// In en, this message translates to:
  /// **'Added to your covers'**
  String get marketReceivedCover;

  /// No description provided for @marketReceivedItems.
  ///
  /// In en, this message translates to:
  /// **'Received items'**
  String get marketReceivedItems;

  /// No description provided for @marketReceivedEmpty.
  ///
  /// In en, this message translates to:
  /// **'You have not received anything yet.'**
  String get marketReceivedEmpty;

  /// No description provided for @marketRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from my Kkeujeok'**
  String get marketRemove;

  /// No description provided for @marketRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'Remove this item? Notes that use it still show it.'**
  String get marketRemoveBody;

  /// No description provided for @marketReceiveInvalid.
  ///
  /// In en, this message translates to:
  /// **'The file did not pass the check, so nothing was saved.'**
  String get marketReceiveInvalid;

  /// No description provided for @marketLike.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get marketLike;

  /// No description provided for @marketLicense.
  ///
  /// In en, this message translates to:
  /// **'Personal use, and free use of what you make with it. Do not redistribute the file.'**
  String get marketLicense;

  /// No description provided for @marketLikeBlocked.
  ///
  /// In en, this message translates to:
  /// **'You are blocked from liking.'**
  String get marketLikeBlocked;

  /// No description provided for @marketProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile menu'**
  String get marketProfile;

  /// No description provided for @marketNoNickname.
  ///
  /// In en, this message translates to:
  /// **'No nickname'**
  String get marketNoNickname;

  /// No description provided for @marketChangeNickname.
  ///
  /// In en, this message translates to:
  /// **'Change nickname'**
  String get marketChangeNickname;

  /// No description provided for @marketNicknameLabel.
  ///
  /// In en, this message translates to:
  /// **'Nickname'**
  String get marketNicknameLabel;

  /// No description provided for @marketNicknameBad.
  ///
  /// In en, this message translates to:
  /// **'Use 2 to 20 letters, digits, _ or -.'**
  String get marketNicknameBad;

  /// No description provided for @marketNicknameTaken.
  ///
  /// In en, this message translates to:
  /// **'That nickname is taken.'**
  String get marketNicknameTaken;

  /// No description provided for @marketRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many changes. Please try again later.'**
  String get marketRateLimited;

  /// No description provided for @marketSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get marketSave;

  /// No description provided for @marketSetNickname.
  ///
  /// In en, this message translates to:
  /// **'Set nickname'**
  String get marketSetNickname;

  /// No description provided for @marketUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get marketUpload;

  /// No description provided for @marketUploadClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get marketUploadClose;

  /// No description provided for @marketUploadKind.
  ///
  /// In en, this message translates to:
  /// **'Kind'**
  String get marketUploadKind;

  /// No description provided for @marketUploadKindBrush.
  ///
  /// In en, this message translates to:
  /// **'Brush'**
  String get marketUploadKindBrush;

  /// No description provided for @marketUploadKindPaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get marketUploadKindPaper;

  /// No description provided for @marketUploadKindCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get marketUploadKindCover;

  /// No description provided for @marketUploadItem.
  ///
  /// In en, this message translates to:
  /// **'Item to upload'**
  String get marketUploadItem;

  /// No description provided for @marketUploadNoItems.
  ///
  /// In en, this message translates to:
  /// **'You have no items of this kind.'**
  String get marketUploadNoItems;

  /// No description provided for @marketUploadPickFile.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get marketUploadPickFile;

  /// No description provided for @marketUploadPicked.
  ///
  /// In en, this message translates to:
  /// **'Chosen file: {name}'**
  String marketUploadPicked(Object name);

  /// No description provided for @marketUploadName.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get marketUploadName;

  /// No description provided for @marketUploadDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get marketUploadDescription;

  /// No description provided for @marketUploadPhotos.
  ///
  /// In en, this message translates to:
  /// **'Promo photos (1 to 5)'**
  String get marketUploadPhotos;

  /// No description provided for @marketUploadAddPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photos'**
  String get marketUploadAddPhoto;

  /// No description provided for @marketUploadRemovePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo {n}'**
  String marketUploadRemovePhoto(Object n);

  /// No description provided for @marketUploadPhotoAlt.
  ///
  /// In en, this message translates to:
  /// **'{title} photo {n}/{m}'**
  String marketUploadPhotoAlt(Object title, Object n, Object m);

  /// No description provided for @marketUploadPreparing.
  ///
  /// In en, this message translates to:
  /// **'Getting ready'**
  String get marketUploadPreparing;

  /// No description provided for @marketUploadRights.
  ///
  /// In en, this message translates to:
  /// **'I made this or have the right to share it'**
  String get marketUploadRights;

  /// No description provided for @marketUploadPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get marketUploadPublish;

  /// No description provided for @marketUploadPublishing.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get marketUploadPublishing;

  /// No description provided for @marketUploadDone.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get marketUploadDone;

  /// No description provided for @marketUploadUnapplied.
  ///
  /// In en, this message translates to:
  /// **'The earlier version was already published. Your changes were not applied.'**
  String get marketUploadUnapplied;

  /// No description provided for @marketUploadDiscard.
  ///
  /// In en, this message translates to:
  /// **'What you entered will be lost. Close?'**
  String get marketUploadDiscard;

  /// No description provided for @marketUploadDiscardBusy.
  ///
  /// In en, this message translates to:
  /// **'Still uploading. It may be published even if you close. Close?'**
  String get marketUploadDiscardBusy;

  /// No description provided for @marketUploadKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get marketUploadKeep;

  /// No description provided for @marketUploadPhotoError.
  ///
  /// In en, this message translates to:
  /// **'Promo photos: {message}'**
  String marketUploadPhotoError(Object message);

  /// No description provided for @marketErrorTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file is too large. Brushes can be up to 5 MB, papers and covers 2 MB, diaries 20 MB.'**
  String get marketErrorTooLarge;

  /// No description provided for @marketErrorBadIcon.
  ///
  /// In en, this message translates to:
  /// **'The brush icon cannot be used.'**
  String get marketErrorBadIcon;

  /// No description provided for @marketErrorUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Only PNG or JPEG images can be uploaded.'**
  String get marketErrorUnsupported;

  /// No description provided for @marketErrorTooSmall.
  ///
  /// In en, this message translates to:
  /// **'The image is too small. Each side must be at least 64 pixels.'**
  String get marketErrorTooSmall;

  /// No description provided for @marketErrorTooManyPixels.
  ///
  /// In en, this message translates to:
  /// **'The image is too large. Each side must be 4096 pixels or less.'**
  String get marketErrorTooManyPixels;

  /// No description provided for @marketErrorNotOnDevice.
  ///
  /// In en, this message translates to:
  /// **'An image it needs is not on this device, so it cannot be uploaded.'**
  String get marketErrorNotOnDevice;

  /// No description provided for @marketErrorBadPhoto.
  ///
  /// In en, this message translates to:
  /// **'This photo cannot be read or is too small.'**
  String get marketErrorBadPhoto;

  /// No description provided for @marketErrorBadPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'Add 1 to 5 photos.'**
  String get marketErrorBadPhotoCount;

  /// No description provided for @marketErrorBadTitle.
  ///
  /// In en, this message translates to:
  /// **'A title is 1 to 60 characters with no line break.'**
  String get marketErrorBadTitle;

  /// No description provided for @marketErrorBadDescription.
  ///
  /// In en, this message translates to:
  /// **'A description is at most 1000 characters.'**
  String get marketErrorBadDescription;

  /// No description provided for @marketErrorRightsRequired.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your rights.'**
  String get marketErrorRightsRequired;

  /// No description provided for @marketErrorBlocked.
  ///
  /// In en, this message translates to:
  /// **'You are blocked from uploading.'**
  String get marketErrorBlocked;

  /// No description provided for @marketErrorServiceFull.
  ///
  /// In en, this message translates to:
  /// **'Uploads are not available right now'**
  String get marketErrorServiceFull;

  /// No description provided for @marketErrorUserQuotaExceeded.
  ///
  /// In en, this message translates to:
  /// **'You have used all 200MB of upload space'**
  String get marketErrorUserQuotaExceeded;

  /// No description provided for @marketErrorUploadRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many uploads. Please try again later.'**
  String get marketErrorUploadRateLimited;

  /// No description provided for @marketErrorTermsRequired.
  ///
  /// In en, this message translates to:
  /// **'The terms changed. Close this and agree again.'**
  String get marketErrorTermsRequired;

  /// No description provided for @marketErrorNicknameRequired.
  ///
  /// In en, this message translates to:
  /// **'A nickname is needed. Close this and open it again.'**
  String get marketErrorNicknameRequired;

  /// No description provided for @marketErrorProductIdTaken.
  ///
  /// In en, this message translates to:
  /// **'Could not publish. Please try again.'**
  String get marketErrorProductIdTaken;

  /// No description provided for @marketFailed.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get marketFailed;

  /// No description provided for @marketSignInAgain.
  ///
  /// In en, this message translates to:
  /// **'Please sign in again.'**
  String get marketSignInAgain;

  /// No description provided for @marketDraftSave.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get marketDraftSave;

  /// No description provided for @marketDraftSaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved on this device.'**
  String get marketDraftSaved;

  /// No description provided for @marketDraftRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored your saved draft.'**
  String get marketDraftRestored;

  /// No description provided for @marketDraftClear.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get marketDraftClear;

  /// No description provided for @marketDraftFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the draft.'**
  String get marketDraftFailed;

  /// No description provided for @marketMine.
  ///
  /// In en, this message translates to:
  /// **'My assets'**
  String get marketMine;

  /// No description provided for @marketMineEmpty.
  ///
  /// In en, this message translates to:
  /// **'You have not uploaded anything yet.'**
  String get marketMineEmpty;

  /// No description provided for @marketMineUsage.
  ///
  /// In en, this message translates to:
  /// **'{used} MB of {quota} MB used'**
  String marketMineUsage(Object used, Object quota);

  /// No description provided for @marketMineDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads {n}'**
  String marketMineDownloads(Object n);

  /// No description provided for @marketMineLikes.
  ///
  /// In en, this message translates to:
  /// **'Likes {n}'**
  String marketMineLikes(Object n);

  /// No description provided for @marketMineHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get marketMineHidden;

  /// No description provided for @marketMineMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get marketMineMore;

  /// No description provided for @marketMinePhotoFailed.
  ///
  /// In en, this message translates to:
  /// **'Some photos could not be loaded.'**
  String get marketMinePhotoFailed;

  /// No description provided for @marketMineShowPhoto.
  ///
  /// In en, this message translates to:
  /// **'Show photo {n}'**
  String marketMineShowPhoto(Object n);

  /// No description provided for @marketMineEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get marketMineEdit;

  /// No description provided for @marketMineDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get marketMineDelete;

  /// No description provided for @marketMineDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Delete this product? Files people already received remain.'**
  String get marketMineDeleteBody;

  /// No description provided for @marketMineDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get marketMineDeleted;

  /// No description provided for @marketMineSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get marketMineSaved;

  /// No description provided for @marketMineSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving'**
  String get marketMineSaving;

  /// No description provided for @marketMineDiscardBusy.
  ///
  /// In en, this message translates to:
  /// **'Still saving. The changes may be saved even if you close. Close?'**
  String get marketMineDiscardBusy;

  /// No description provided for @marketMineBlocked.
  ///
  /// In en, this message translates to:
  /// **'You are blocked from editing. You can still delete.'**
  String get marketMineBlocked;

  /// No description provided for @marketErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This product is no longer available'**
  String get marketErrorNotFound;

  /// No description provided for @marketLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get marketLoading;

  /// No description provided for @marketReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get marketReport;

  /// No description provided for @marketReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get marketReportTitle;

  /// No description provided for @marketReportCopyright.
  ///
  /// In en, this message translates to:
  /// **'Copyright'**
  String get marketReportCopyright;

  /// No description provided for @marketReportInappropriate.
  ///
  /// In en, this message translates to:
  /// **'Inappropriate'**
  String get marketReportInappropriate;

  /// No description provided for @marketReportSpam.
  ///
  /// In en, this message translates to:
  /// **'Spam'**
  String get marketReportSpam;

  /// No description provided for @marketReportOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get marketReportOther;

  /// No description provided for @marketReportDescription.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get marketReportDescription;

  /// No description provided for @marketReportSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get marketReportSend;

  /// No description provided for @marketReportSent.
  ///
  /// In en, this message translates to:
  /// **'Report received'**
  String get marketReportSent;

  /// No description provided for @marketUploadKindDiary.
  ///
  /// In en, this message translates to:
  /// **'Diary'**
  String get marketUploadKindDiary;

  /// No description provided for @marketRowDiaries.
  ///
  /// In en, this message translates to:
  /// **'Latest diaries'**
  String get marketRowDiaries;

  /// No description provided for @marketReceivedDiary.
  ///
  /// In en, this message translates to:
  /// **'Added to received items'**
  String get marketReceivedDiary;

  /// No description provided for @marketUploadPages.
  ///
  /// In en, this message translates to:
  /// **'Mark pages'**
  String get marketUploadPages;

  /// No description provided for @marketUploadPagesHint.
  ///
  /// In en, this message translates to:
  /// **'Choose one cover page and any number of paper pages. Both are optional.'**
  String get marketUploadPagesHint;

  /// No description provided for @marketUploadPageN.
  ///
  /// In en, this message translates to:
  /// **'Page {n}'**
  String marketUploadPageN(int n);

  /// No description provided for @marketUploadMarkCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get marketUploadMarkCover;

  /// No description provided for @marketUploadMarkPaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get marketUploadMarkPaper;

  /// No description provided for @marketDiaryNewNote.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get marketDiaryNewNote;

  /// No description provided for @marketDiaryCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating'**
  String get marketDiaryCreating;

  /// No description provided for @marketDiaryCreated.
  ///
  /// In en, this message translates to:
  /// **'Made a new note'**
  String get marketDiaryCreated;

  /// No description provided for @marketDiaryNoFile.
  ///
  /// In en, this message translates to:
  /// **'The PDF could not be loaded, so no note was made.'**
  String get marketDiaryNoFile;

  /// No description provided for @marketDiaryPaperPage.
  ///
  /// In en, this message translates to:
  /// **'{name} page {n}'**
  String marketDiaryPaperPage(String name, int n);

  /// No description provided for @marketErrorNotPdf.
  ///
  /// In en, this message translates to:
  /// **'Only PDF files can be uploaded.'**
  String get marketErrorNotPdf;

  /// No description provided for @marketErrorEncrypted.
  ///
  /// In en, this message translates to:
  /// **'A password-protected PDF cannot be uploaded.'**
  String get marketErrorEncrypted;

  /// No description provided for @marketErrorCorrupt.
  ///
  /// In en, this message translates to:
  /// **'This PDF cannot be read.'**
  String get marketErrorCorrupt;

  /// No description provided for @marketErrorTooManyPages.
  ///
  /// In en, this message translates to:
  /// **'A PDF with more than 500 pages cannot be uploaded.'**
  String get marketErrorTooManyPages;

  /// No description provided for @marketErrorPageOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'A marked page is not in the PDF.'**
  String get marketErrorPageOutOfRange;

  /// No description provided for @marketErrorPageDuplicate.
  ///
  /// In en, this message translates to:
  /// **'A paper page is marked twice.'**
  String get marketErrorPageDuplicate;

  /// No description provided for @marketErrorPageOrder.
  ///
  /// In en, this message translates to:
  /// **'The paper pages are out of order.'**
  String get marketErrorPageOrder;

  /// No description provided for @iconTitle.
  ///
  /// In en, this message translates to:
  /// **'Tool icons'**
  String get iconTitle;

  /// No description provided for @iconAdd.
  ///
  /// In en, this message translates to:
  /// **'Add SVG icons'**
  String get iconAdd;

  /// No description provided for @iconBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get iconBuiltIn;

  /// No description provided for @iconUnnamed.
  ///
  /// In en, this message translates to:
  /// **'Icon {n}'**
  String iconUnnamed(int n);

  /// No description provided for @iconRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String iconRemove(String name);

  /// No description provided for @iconRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'Remove this icon? Tools that use it show the built-in icon.'**
  String get iconRemoveBody;

  /// No description provided for @iconSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the icon.'**
  String get iconSaveFailed;

  /// No description provided for @iconToolEraser.
  ///
  /// In en, this message translates to:
  /// **'Eraser'**
  String get iconToolEraser;

  /// No description provided for @iconToolEraserPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial eraser'**
  String get iconToolEraserPartial;

  /// No description provided for @iconToolShapes.
  ///
  /// In en, this message translates to:
  /// **'Shapes'**
  String get iconToolShapes;

  /// No description provided for @iconToolTriangle.
  ///
  /// In en, this message translates to:
  /// **'Triangle'**
  String get iconToolTriangle;

  /// No description provided for @iconToolRect.
  ///
  /// In en, this message translates to:
  /// **'Rectangle'**
  String get iconToolRect;

  /// No description provided for @iconToolCircle.
  ///
  /// In en, this message translates to:
  /// **'Circle'**
  String get iconToolCircle;

  /// No description provided for @iconToolRuler.
  ///
  /// In en, this message translates to:
  /// **'Ruler'**
  String get iconToolRuler;

  /// No description provided for @marketUploadKindIconpack.
  ///
  /// In en, this message translates to:
  /// **'Icon pack'**
  String get marketUploadKindIconpack;

  /// No description provided for @marketRowIconpacks.
  ///
  /// In en, this message translates to:
  /// **'New icon packs'**
  String get marketRowIconpacks;

  /// No description provided for @marketReceivedIconpack.
  ///
  /// In en, this message translates to:
  /// **'Added to your icons'**
  String get marketReceivedIconpack;

  /// No description provided for @marketErrorPackTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The icon pack is too large (1 MB at most).'**
  String get marketErrorPackTooLarge;

  /// No description provided for @marketErrorPackNotJson.
  ///
  /// In en, this message translates to:
  /// **'The icon pack file cannot be read.'**
  String get marketErrorPackNotJson;

  /// No description provided for @marketErrorPackWrongFormat.
  ///
  /// In en, this message translates to:
  /// **'This is not an icon pack file.'**
  String get marketErrorPackWrongFormat;

  /// No description provided for @marketErrorPackUnsupportedVersion.
  ///
  /// In en, this message translates to:
  /// **'This icon pack version is not supported.'**
  String get marketErrorPackUnsupportedVersion;

  /// No description provided for @marketErrorPackBadIconCount.
  ///
  /// In en, this message translates to:
  /// **'An icon pack holds 1 to 100 icons.'**
  String get marketErrorPackBadIconCount;

  /// No description provided for @marketErrorPackBadName.
  ///
  /// In en, this message translates to:
  /// **'The name of icon {n} is not valid.'**
  String marketErrorPackBadName(int n);

  /// No description provided for @marketErrorPackBadIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon {n} cannot be used.'**
  String marketErrorPackBadIcon(int n);

  /// No description provided for @iconErrorTooBig.
  ///
  /// In en, this message translates to:
  /// **'The file is too large (20 KB at most).'**
  String get iconErrorTooBig;

  /// No description provided for @iconErrorForbiddenDoctype.
  ///
  /// In en, this message translates to:
  /// **'A DOCTYPE declaration is not allowed.'**
  String get iconErrorForbiddenDoctype;

  /// No description provided for @iconErrorNotXml.
  ///
  /// In en, this message translates to:
  /// **'This is not a well-formed SVG (XML) file.'**
  String get iconErrorNotXml;

  /// No description provided for @iconErrorNotSvgRoot.
  ///
  /// In en, this message translates to:
  /// **'This is not an SVG file.'**
  String get iconErrorNotSvgRoot;

  /// No description provided for @iconErrorForbiddenElement.
  ///
  /// In en, this message translates to:
  /// **'It has an element that is not allowed.'**
  String get iconErrorForbiddenElement;

  /// No description provided for @iconErrorForbiddenAttribute.
  ///
  /// In en, this message translates to:
  /// **'It has an attribute that is not allowed.'**
  String get iconErrorForbiddenAttribute;

  /// No description provided for @iconErrorForbiddenValue.
  ///
  /// In en, this message translates to:
  /// **'It has a value that is not allowed.'**
  String get iconErrorForbiddenValue;

  /// No description provided for @iconErrorBadNumber.
  ///
  /// In en, this message translates to:
  /// **'A number is not valid.'**
  String get iconErrorBadNumber;

  /// No description provided for @iconErrorBadPath.
  ///
  /// In en, this message translates to:
  /// **'The path data is not valid.'**
  String get iconErrorBadPath;

  /// No description provided for @iconErrorBadId.
  ///
  /// In en, this message translates to:
  /// **'An id is not valid or is used twice.'**
  String get iconErrorBadId;

  /// No description provided for @iconErrorBadRole.
  ///
  /// In en, this message translates to:
  /// **'A role id is on an element it does not fit.'**
  String get iconErrorBadRole;

  /// No description provided for @iconErrorTooDeep.
  ///
  /// In en, this message translates to:
  /// **'The elements are nested too deeply.'**
  String get iconErrorTooDeep;

  /// No description provided for @iconErrorTooMany.
  ///
  /// In en, this message translates to:
  /// **'There are too many elements or numbers.'**
  String get iconErrorTooMany;

  /// No description provided for @iconErrorBadViewBox.
  ///
  /// In en, this message translates to:
  /// **'The viewBox is not a supported size.'**
  String get iconErrorBadViewBox;

  /// No description provided for @iconErrorBadMeta.
  ///
  /// In en, this message translates to:
  /// **'The name or description is too long or not valid.'**
  String get iconErrorBadMeta;

  /// No description provided for @iconErrorEmpty.
  ///
  /// In en, this message translates to:
  /// **'There is nothing to draw.'**
  String get iconErrorEmpty;

  /// No description provided for @iconErrorNotString.
  ///
  /// In en, this message translates to:
  /// **'The SVG text is missing.'**
  String get iconErrorNotString;

  /// No description provided for @marketReplaceFile.
  ///
  /// In en, this message translates to:
  /// **'Replace file'**
  String get marketReplaceFile;

  /// No description provided for @marketReplaceDone.
  ///
  /// In en, this message translates to:
  /// **'File replaced'**
  String get marketReplaceDone;

  /// No description provided for @marketReplaceUnapplied.
  ///
  /// In en, this message translates to:
  /// **'The file sent earlier was already uploaded. The file you changed was not applied.'**
  String get marketReplaceUnapplied;

  /// No description provided for @marketNewVersion.
  ///
  /// In en, this message translates to:
  /// **'New version'**
  String get marketNewVersion;

  /// No description provided for @marketUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get marketUpdate;

  /// No description provided for @marketUpdating.
  ///
  /// In en, this message translates to:
  /// **'Updating'**
  String get marketUpdating;

  /// No description provided for @marketUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get marketUpdated;

  /// No description provided for @marketUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update. Try again.'**
  String get marketUpdateFailed;

  /// No description provided for @marketComments.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get marketComments;

  /// No description provided for @marketCommentEmpty.
  ///
  /// In en, this message translates to:
  /// **'No comments yet.'**
  String get marketCommentEmpty;

  /// No description provided for @marketCommentLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the comments.'**
  String get marketCommentLoadFailed;

  /// No description provided for @marketCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Write a comment'**
  String get marketCommentHint;

  /// No description provided for @marketCommentReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a reply'**
  String get marketCommentReplyHint;

  /// No description provided for @marketCommentReply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get marketCommentReply;

  /// No description provided for @marketCommentUploader.
  ///
  /// In en, this message translates to:
  /// **'Uploader'**
  String get marketCommentUploader;

  /// No description provided for @marketCommentDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Delete this comment?'**
  String get marketCommentDeleteBody;

  /// No description provided for @marketCommentDeleted.
  ///
  /// In en, this message translates to:
  /// **'This comment was deleted'**
  String get marketCommentDeleted;

  /// No description provided for @marketCommentBlocked.
  ///
  /// In en, this message translates to:
  /// **'You are blocked and cannot comment.'**
  String get marketCommentBlocked;

  /// No description provided for @marketCommentBad.
  ///
  /// In en, this message translates to:
  /// **'A comment has 1 to 500 characters.'**
  String get marketCommentBad;

  /// No description provided for @marketCommentRateLimited.
  ///
  /// In en, this message translates to:
  /// **'You are commenting too often. Try again later.'**
  String get marketCommentRateLimited;

  /// No description provided for @marketCommentNotReceived.
  ///
  /// In en, this message translates to:
  /// **'Only people who received the item can comment.'**
  String get marketCommentNotReceived;

  /// No description provided for @marketCommentNotOwner.
  ///
  /// In en, this message translates to:
  /// **'Only the uploader can reply.'**
  String get marketCommentNotOwner;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
