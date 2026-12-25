// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get productName => 'Kkeujeok';

  @override
  String get library => '노트';

  @override
  String get viewLabel => '보기 방식';

  @override
  String get viewList => '리스트';

  @override
  String get viewGrid => '그리드';

  @override
  String get viewSmall => '작은';

  @override
  String get viewStandard => '표준';

  @override
  String get viewLarge => '큰';

  @override
  String get sortNameAsc => '이름순 (ㄱ-ㅎ)';

  @override
  String get sortNameDesc => '이름순 (ㅎ-ㄱ)';

  @override
  String get sortCreatedDesc => '만든 날짜순 (최신부터)';

  @override
  String get sortCreatedAsc => '만든 날짜순 (오래된 것부터)';

  @override
  String get sortEditedDesc => '수정한 날짜순 (최신부터)';

  @override
  String get sortEditedAsc => '수정한 날짜순 (오래된 것부터)';

  @override
  String get settings => '설정';

  @override
  String get openSidebar => '메뉴 열기';

  @override
  String get language => '언어';

  @override
  String get languageSystem => '시스템 설정 따름';

  @override
  String get languageKo => '한국어';

  @override
  String get languageEn => 'English';

  @override
  String get theme => '테마';

  @override
  String get themeLight => '라이트';

  @override
  String get themeDark => '다크';

  @override
  String get themeAllDark => '올 다크';

  @override
  String get leftHanded => '왼손잡이';

  @override
  String get straighten => '직선 보정';

  @override
  String get straightenHint => '멈추면 획을 일직선으로 바꿔요';

  @override
  String get smooth => '스트로크 부드럽게';

  @override
  String get smoothOff => '끔';

  @override
  String get pressureCurve => '필압 커브';

  @override
  String get pressureCurveSoft => '부드럽게';

  @override
  String get pressureCurveNormal => '보통';

  @override
  String get pressureCurveFirm => '단단하게';

  @override
  String get pressureCurveGraph =>
      '필압 커브 그래프. 빈 곳을 눌러 점을 더하고, 점을 끌어 옮기고, 그래프 밖으로 끌어 놓으면 지워요';

  @override
  String get pressureCurveIn => '선택한 점 가로 (누르는 힘)';

  @override
  String get pressureCurveOut => '선택한 점 세로 (굵기 반영)';

  @override
  String get pressureCurveAdd => '점 추가';

  @override
  String get pressureCurveRemove => '점 삭제';

  @override
  String get pressureCurveReset => '초기화';

  @override
  String get pressureCurvePad => '시험 획 영역. 펜으로 그어 필압 커브를 확인해요';

  @override
  String get privacyPolicy => '개인정보처리방침';

  @override
  String get privacyUnavailable => '개인정보처리방침 주소가 설정되지 않았어요.';

  @override
  String get privacyOpenFailed => '개인정보처리방침을 열지 못했어요. 다시 시도해 주세요.';

  @override
  String get signInWithGoogle => 'Google로 로그인';

  @override
  String get signingIn => '로그인 중';

  @override
  String get driveNotice => '노트는 내 Google Drive의 Kkeujeok 폴더에 저장돼요';

  @override
  String get driveDeniedTitle => 'Google Drive 접근이 거부됐어요.';

  @override
  String get driveDeniedBody =>
      '노트를 내 Google Drive의 Kkeujeok 폴더에 저장하려면 접근을 허용해야 해요. Kkeujeok이 만든 파일만 볼 수 있어요.';

  @override
  String get requestAgain => '다시 요청';

  @override
  String get networkError => '연결을 확인하고 다시 시도해 주세요';

  @override
  String get retry => '다시 시도';

  @override
  String get logOut => '로그아웃';

  @override
  String get logOutConfirmTitle => '로그아웃할까요?';

  @override
  String get disconnect => '연결 해제';

  @override
  String get cancel => '취소';

  @override
  String get disconnectTitle => '연결을 해제할까요?';

  @override
  String get disconnectBody =>
      '이 기기의 노트 사본과 로그인 정보가 지워져요. Drive의 노트 파일은 그대로 남아요.';

  @override
  String get disconnecting => '연결을 해제하는 중';

  @override
  String get disconnectDeleteFailed => '이 기기의 노트 사본을 지우지 못했어요. 다시 시도해 주세요.';

  @override
  String get newNote => '새 노트';

  @override
  String get create => '만들기';

  @override
  String get newCanvas => '새 캔버스';

  @override
  String get canvasBadge => '캔버스';

  @override
  String get canvasSize => '크기';

  @override
  String get canvasWidth => '너비';

  @override
  String get canvasHeight => '높이';

  @override
  String get canvasRotateReset => '회전 초기화';

  @override
  String get canvasAddSize => '현재 크기를 내 크기로 추가';

  @override
  String get canvasRecentSizes => '최근 사용';

  @override
  String get canvasCustomSizes => '내 크기';

  @override
  String get canvasSwap => '가로·세로 바꾸기';

  @override
  String get canvasSizeInvalid => '정수를 입력해 주세요.';

  @override
  String canvasSizeTooSmall(int n) {
    return '$n 이상이어야 해요.';
  }

  @override
  String canvasSizeTooLarge(int n) {
    return '$n 이하여야 해요.';
  }

  @override
  String get noteTitle => '제목';

  @override
  String get pageBackground => '페이지 배경';

  @override
  String get backgroundPlain => '무지';

  @override
  String get backgroundLined => '줄';

  @override
  String get backgroundGrid => '모눈';

  @override
  String get backgroundDot => '점';

  @override
  String get pageOrientation => '페이지 방향';

  @override
  String get orientationPortrait => '세로';

  @override
  String get orientationLandscape => '가로';

  @override
  String get noteSaveFailed => '이 기기에 저장하지 못했어요.';

  @override
  String get cannotOpen => '열 수 없음';

  @override
  String get addNote => '새로 만들기';

  @override
  String get closeMenu => '메뉴 닫기';

  @override
  String get loadFailed => '목록을 불러오지 못했어요';

  @override
  String get backToLibrary => 'Notes로';

  @override
  String penSlotLabel(String color, String width) {
    return '펜, $color, 두께 $width';
  }

  @override
  String get colorBlack => '검정';

  @override
  String get colorBlue => '파랑';

  @override
  String get colorYellow => '노랑';

  @override
  String get colorCustom => '사용자 지정';

  @override
  String highlighterSlotLabel(String color, String width) {
    return '형광펜, $color, 두께 $width';
  }

  @override
  String get addPenSlot => '펜 슬롯 추가';

  @override
  String get deletePenSlot => '도구 삭제';

  @override
  String get penSlotDeleted => '도구를 지웠어요';

  @override
  String get moveSlotEarlier => '앞으로 이동';

  @override
  String get moveSlotLater => '뒤로 이동';

  @override
  String get scrollSlotsBack => '앞쪽 슬롯 보기';

  @override
  String get scrollSlotsForward => '뒤쪽 슬롯 보기';

  @override
  String pageSemantics(int n, int total, String orientation) {
    return '$n페이지 / $total, $orientation';
  }

  @override
  String get handwriting => '손글씨';

  @override
  String get strokeNotAdded => '획을 추가하지 못했어요.';

  @override
  String get undo => '실행 취소';

  @override
  String get redo => '다시 실행';

  @override
  String get historyNotApplied => '변경을 적용하지 못했어요.';

  @override
  String get moreMenu => '더 보기';

  @override
  String get zoomOut => '축소';

  @override
  String get zoomIn => '확대';

  @override
  String zoomLevel(int percent) {
    return '배율 $percent%';
  }

  @override
  String get fitWidth => '너비 맞춤';

  @override
  String get fitPage => '페이지 맞춤';

  @override
  String get penEditTitle => '펜';

  @override
  String get usePressure => '필압 반영';

  @override
  String get lineDrawOn => '직선 그리기 켜짐';

  @override
  String get lineDraw => '직선 그리기';

  @override
  String get syncLogExport => '동기화 로그 내보내기';

  @override
  String get syncLogExportFailed => '로그를 내보내지 못했어요';

  @override
  String get penDiagTitle => '펜 입력 진단';

  @override
  String get penDiagHint => '아래 영역에 펜을 대거나, 펜 버튼을 누르거나, 지우개 끝으로 그어 보세요.';

  @override
  String get penDiagEmpty => '아직 이벤트가 없어요';

  @override
  String get penDiagCopy => '이벤트 복사';

  @override
  String get penDiagCopied => '복사했어요';

  @override
  String get drivePreparing => 'Drive 준비 중';

  @override
  String get rootMissingTitle => 'Drive의 Kkeujeok 폴더를 찾을 수 없어요';

  @override
  String get rootMissingBody =>
      '폴더가 삭제되었거나 휴지통에 있어요. 새로 만들면 이 기기의 노트가 다시 올라가요. 그동안 노트는 계속 쓸 수 있어요.';

  @override
  String get rootMissingCreate => '새로 만들기';

  @override
  String get rootMissingLater => '나중에';

  @override
  String get rootMissingSignOut => '로그아웃';

  @override
  String get driveReauth => '다시 로그인해 주세요';

  @override
  String get driveReauthAction => '다시 로그인';

  @override
  String get drivePrepareFailed => 'Drive를 준비하지 못했어요';

  @override
  String get receiving => '받는 중';

  @override
  String get receivingLatest => '최신 내용 받는 중';

  @override
  String get scanningNotes => '노트 확인 중';

  @override
  String get accountMismatchTitle => '다른 계정으로 로그인했어요';

  @override
  String accountMismatchBody(String email, int count) {
    return '이전 계정($email)에서 보내지 못한 변경 $count개가 있어요.';
  }

  @override
  String accountMismatchBodyUnknown(String email) {
    return '이전 계정($email)에서 보내지 못한 변경이 있는지 확인하지 못했어요. 버리면 그 변경이 사라질 수 있어요.';
  }

  @override
  String get accountMismatchBack => '이전 계정으로 돌아가기';

  @override
  String get accountMismatchDownload => '파일로 내려받기';

  @override
  String accountMismatchDiscard(int count) {
    return '이전 계정 변경 $count개 버리기';
  }

  @override
  String get accountMismatchDiscardUnknown => '이전 계정 변경 버리기';

  @override
  String get discardAgain => '한 번 더 누르면 버려져요';

  @override
  String get accountMismatchDownloadFailed => '파일로 내려받지 못했어요. 다시 시도해 주세요.';

  @override
  String get accountMismatchDownloadNone => '내려받을 수 있는 노트가 없어요.';

  @override
  String accountMismatchDownloadSkipped(int skipped, int total) {
    return '노트 $total개 중 $skipped개를 저장하지 못했어요.';
  }

  @override
  String get accountClearFailed => '이전 계정의 노트 사본을 지우지 못했어요. 다시 시도해 주세요.';

  @override
  String get unsentLogoutTitle => '보내지 못한 변경이 있어요';

  @override
  String unsentLogoutBody(int count) {
    return '보내지 못한 변경 $count개가 있어요. 로그아웃하면 이 변경이 사라져요.';
  }

  @override
  String get unsentLogoutBodyUnknown =>
      '보내지 못한 변경이 있는지 확인하지 못했어요. 로그아웃하면 사라질 수 있어요.';

  @override
  String get unsentLogoutConfirm => '버리고 로그아웃';

  @override
  String unsentDisconnectLine(int count) {
    return '보내지 못한 변경 $count개가 있어요.';
  }

  @override
  String get unsentDisconnectLineUnknown => '보내지 못한 변경이 있는지 확인하지 못했어요.';

  @override
  String get unsentDisconnectConfirm => '버리고 연결 해제';

  @override
  String get syncStateSaved => '저장됨';

  @override
  String get syncStatePending => '저장 대기';

  @override
  String get syncStateOffline => '오프라인 · 이 기기에 보관 중';

  @override
  String get syncBadgeOffline => '오프라인';

  @override
  String get syncStateSaving => '저장 중';

  @override
  String get syncStateReceiving => '최신 내용 받는 중';

  @override
  String get syncStateTwoVersions => '두 버전';

  @override
  String get syncStateNotSaved => '저장 안 됨';

  @override
  String syncIndicatorLabel(String state) {
    return '동기화 상태: $state. 자세히 보기';
  }

  @override
  String get syncDescSaved => '모든 변경이 Drive에 저장됐어요.';

  @override
  String get syncDescPending => '곧 Drive에 저장해요.';

  @override
  String get syncDescOffline => '오프라인이에요. 변경은 이 기기에 보관 중이고, 연결되면 저장해요.';

  @override
  String get syncDescSaving => 'Drive에 저장하는 중이에요.';

  @override
  String get syncDescReceiving => '다른 기기의 최신 내용을 받는 중이에요.';

  @override
  String get syncDescTwoVersions => '두 기기에서 고친 페이지가 있어요.';

  @override
  String get syncNow => '지금 동기화';

  @override
  String get syncErrorBody => '변경은 이 기기에 보관 중이에요. 다시 시도하거나 동기화 로그 내보내기를 해 주세요.';

  @override
  String get syncQuotaBody => 'Drive 저장 공간이 부족해요. 이 기기에 보관 중이에요.';

  @override
  String get syncManageDrive => 'Drive 공간 관리';

  @override
  String get syncOpenFailed => '페이지를 열지 못했어요.';

  @override
  String get syncReauthBanner => '로그인이 만료됐어요. 변경은 이 기기에 보관 중이에요.';

  @override
  String get close => '닫기';

  @override
  String get deletedBanner => '다른 기기에서 지운 노트예요.';

  @override
  String get deletedRevive => '다시 살리기';

  @override
  String get revivedSnack => '다른 기기에서 지운 노트에 보내지 않은 변경이 있어 되살렸어요.';

  @override
  String get newVersionBanner => '새 버전에서 만든 노트예요. 앱을 업데이트하면 편집할 수 있어요.';

  @override
  String get cannotOpenBody => '이 노트 파일을 읽을 수 없어요. 파일은 그대로 두었어요.';

  @override
  String get cannotOpenViewInDrive => 'Drive에서 보기';

  @override
  String get cannotOpenDownload => '파일로 내려받기';

  @override
  String get conflictBanner => '다른 기기에서도 고친 페이지예요. 고를 때까지는 읽기만 돼요.';

  @override
  String get conflictBannerDeleted =>
      '다른 기기에서 지운 페이지가 있어요. 고를 때까지 이 기기 버전을 보관해요.';

  @override
  String get conflictResolveAction => '해결하기';

  @override
  String get conflictReadOnlyBlocked => '읽기 전용 페이지예요';

  @override
  String conflictFound(int n) {
    return '$n페이지를 두 기기에서 고쳤어요. 고를 때까지 읽기만 돼요.';
  }

  @override
  String conflictFoundDeleted(int n) {
    return '$n페이지를 다른 기기에서 지웠어요. 고를 때까지 이 기기 버전을 보관해요.';
  }

  @override
  String get conflictPageSemantics => '읽기 전용, 두 기기에서 고친 페이지';

  @override
  String get conflictNotificationTitle => '두 기기에서 고친 페이지가 있어요';

  @override
  String get conflictNotificationChannel => '충돌';

  @override
  String get syncNotificationTitle => '동기화 중';

  @override
  String get syncNotificationChannel => '동기화';

  @override
  String get conflictSheetTitle => '두 기기에서 고친 페이지가 있어요';

  @override
  String conflictSheetProgress(int page, int i, int total) {
    return '$page페이지 · $i/$total';
  }

  @override
  String get conflictPrev => '이전 충돌 페이지';

  @override
  String get conflictNext => '다음 충돌 페이지';

  @override
  String get conflictQuestion => '어느 쪽을 남길까요?';

  @override
  String get conflictTagThis => '이 기기';

  @override
  String get conflictTagOther => '다른 기기';

  @override
  String get conflictMoreRecent => '더 최근';

  @override
  String conflictEditedAt(String device, String time) {
    return '$device · $time';
  }

  @override
  String get conflictKeepThis => '이 기기 버전';

  @override
  String get conflictKeepOther => '다른 기기 버전';

  @override
  String get conflictKeepBoth => '둘 다 남기기';

  @override
  String get conflictRecoverNote => '고르지 않은 버전은 30일 동안 버전 기록에서 되살릴 수 있어요.';

  @override
  String get conflictLater => '나중에 결정';

  @override
  String get conflictDeletedHere => '이 기기에서 지운 페이지';

  @override
  String get conflictDeletedOther => '다른 기기에서 지운 페이지';

  @override
  String get conflictRemovePage => '페이지 지우기';

  @override
  String get conflictKeepVersion => '이 버전 남기기';

  @override
  String get conflictRestAllThis => '나머지 모두 이 기기 버전';

  @override
  String get conflictRestAllOther => '나머지 모두 다른 기기 버전';

  @override
  String conflictRestAllConfirm(int n) {
    return '한 번 더 누르면 $n페이지에 적용돼요';
  }

  @override
  String conflictPreviewSemantics(String tag, int n) {
    return '$n페이지 $tag 버전';
  }

  @override
  String conflictResolvedBoth(int n) {
    return '$n페이지: 둘 다 남겼어요';
  }

  @override
  String conflictResolvedThis(int n) {
    return '$n페이지: 이 기기 버전을 남겼어요';
  }

  @override
  String conflictResolvedOther(int n) {
    return '$n페이지: 다른 기기 버전을 남겼어요';
  }

  @override
  String conflictResolvedRemove(int n) {
    return '$n페이지: 지웠어요';
  }

  @override
  String conflictResolvedKeep(int n) {
    return '$n페이지: 남겼어요';
  }

  @override
  String conflictResolvedAll(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n페이지를 정했어요',
    );
    return '$_temp0';
  }

  @override
  String get conflictResolveFailed => '정하지 못했어요. 다시 시도해 주세요.';

  @override
  String get viewOptions => '보기 설정';

  @override
  String get pagePrev => '이전 페이지';

  @override
  String get pageNext => '다음 페이지';

  @override
  String get viewScroll => '스크롤';

  @override
  String get viewTurn => '페이지 넘김';

  @override
  String get viewVertical => '세로';

  @override
  String get viewHorizontal => '가로';

  @override
  String get viewPages1 => '1쪽';

  @override
  String get viewPages2 => '2쪽';

  @override
  String get versionHistory => '버전 기록';

  @override
  String get versionHistoryEmpty => '아직 이전 버전이 없어요. 새로고침하면 다시 확인해요.';

  @override
  String get versionHistoryRefresh => '새로고침';

  @override
  String get versionRestoreChanged => '그사이 노트가 바뀌어서 복원하지 않았어요. 다시 눌러 주세요.';

  @override
  String get versionHistoryOffline => '연결되면 버전 기록을 볼 수 있어요.';

  @override
  String get versionHistoryFailed => '버전 기록을 불러오지 못했어요.';

  @override
  String get versionHistoryLoading => '버전 기록을 불러오는 중이에요';

  @override
  String get versionTagConflict => '충돌로 남긴 버전';

  @override
  String get versionTagBeforeRestore => '복원 전';

  @override
  String get versionPreviewUnavailable => '미리 볼 수 없어요';

  @override
  String get versionPreviewSemantics => '버전 미리보기';

  @override
  String get versionRestore => '이 버전으로 복원';

  @override
  String get versionRestoreConfirm => '한 번 더 누르면 이 버전으로 바뀌어요';

  @override
  String get versionRestoring => '복원하는 중이에요';

  @override
  String get versionRestored => '이 버전으로 되돌렸어요';

  @override
  String get versionRestoreFailed => '복원하지 못했어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get versionRestoreOffline => '연결되면 복원할 수 있어요.';

  @override
  String get versionRestoreNotSaved => '지금 상태를 Drive에 저장하지 못해서 복원하지 않았어요.';

  @override
  String get versionRestorePinFailed => '복원 전 버전을 표시하지 못해서 복원하지 않았어요.';

  @override
  String get versionRestoreUnreadable => '이 버전을 읽을 수 없어요.';

  @override
  String get noteDelete => '삭제';

  @override
  String get noteDeleteBody => '노트를 지울까요? 휴지통으로 옮겨져요. 휴지통에서 복구할 수 있어요.';

  @override
  String get noteDeleteConfirm => '지우기';

  @override
  String get ratioLock => '비율 잠금';

  @override
  String get scaleUp => '크게';

  @override
  String get scaleDown => '작게';

  @override
  String get rotate90 => '90° 회전';

  @override
  String get strokeColor => '색';

  @override
  String get strokeWidth => '두께';

  @override
  String get copy => '복사';

  @override
  String get cut => '잘라내기';

  @override
  String get delete => '삭제';

  @override
  String get paste => '붙여넣기';

  @override
  String get selectAll => '전체 선택';

  @override
  String get lassoTool => '올가미';

  @override
  String get shapeTool => '도형';

  @override
  String get shapeTriangle => '삼각형';

  @override
  String get shapeRect => '사각형';

  @override
  String get shapeCircle => '원';

  @override
  String get shapeLockRatio => '비율 고정';

  @override
  String get textTool => '텍스트';

  @override
  String get eraserTool => '지우개';

  @override
  String get fillTool => '페인트통';

  @override
  String get eyedropperTool => '스포이트';

  @override
  String get stickyTool => '스티커 메모';

  @override
  String get stickyOptions => '스티커 메모 옵션';

  @override
  String get stickyDelete => '스티커 메모 삭제';

  @override
  String get colorWhite => '흰색';

  @override
  String get laserTool => '레이저 포인터';

  @override
  String get laserOptionsTitle => '레이저 포인터 설정';

  @override
  String get laserModeTracker => '트래커';

  @override
  String get laserModePointer => '포인터';

  @override
  String get eyedropperTransparent => '투명한 곳이라 색을 바꾸지 않았어요.';

  @override
  String get fillColor => '색';

  @override
  String get fillOptionsTitle => '페인트통 설정';

  @override
  String get fillTolerance => '허용 오차';

  @override
  String get fillGap => '틈 메움';

  @override
  String get fillSimplified => '영역이 너무 복잡해 윤곽을 단순화했어요.';

  @override
  String get fillFailed => '그 영역을 채우지 못했어요.';

  @override
  String get eraserOptionsTitle => '지우개 설정';

  @override
  String get eraserSize => '크기';

  @override
  String get eraserSizeDecrease => '크기 줄이기';

  @override
  String get eraserSizeIncrease => '크기 늘리기';

  @override
  String get eraserModeStroke => '획 단위';

  @override
  String get eraserModePartial => '부분';

  @override
  String get eraserReturnToPen => '다 지우면 펜으로 돌아가기';

  @override
  String get eraserAnnounceStroke => '획 단위 지우기';

  @override
  String get eraserAnnouncePartial => '부분 지우기';

  @override
  String get eraseNotApplied => '지우지 못했어요.';

  @override
  String get imageTool => '이미지';

  @override
  String get imageFromGallery => '갤러리';

  @override
  String get imageFromCamera => '카메라';

  @override
  String get imageTooLarge => '10MB보다 큰 이미지는 넣을 수 없어요.';

  @override
  String get imageUnsupported => '이 형식의 이미지는 넣을 수 없어요. JPEG, PNG, WebP만 가능해요.';

  @override
  String get imageConvertFailed => '이미지를 변환하지 못해서 넣을 수 없어요.';

  @override
  String get imageConverted => 'JPEG로 변환해서 넣었어요.';

  @override
  String get imageStoreFailed => '이미지를 저장하지 못했어요.';

  @override
  String get imagePermissionTitle => '권한이 필요해요';

  @override
  String get imagePermissionReason =>
      '사진을 넣으려면 카메라나 사진 접근 권한이 필요해요. 설정에서 허용해 주세요.';

  @override
  String get openSettings => '설정 열기';

  @override
  String get imageSemantics => '이미지';

  @override
  String get imagePendingSemantics => '저장 대기 중';

  @override
  String get imageDownloading => '이미지 받는 중';

  @override
  String get imageDownloadFailed => '받기 실패';

  @override
  String get imageRetry => '다시 시도';

  @override
  String get fontSize => '글자 크기';

  @override
  String fontSizeValue(String size) {
    return '글자 크기 $size';
  }

  @override
  String get textColor => '글자 색';

  @override
  String get bold => '굵게';

  @override
  String get italic => '기울임';

  @override
  String get on => '켜짐';

  @override
  String get off => '꺼짐';

  @override
  String get lineSelected => '직선 선택됨. 끝점 핸들을 끌어 길이와 각도를 바꿉니다.';

  @override
  String get shapeSelected => '도형 선택됨. 모서리 핸들로 크기를, 위쪽 핸들로 회전을 바꿉니다.';

  @override
  String selectedCount(int n) {
    return '$n개 선택됨';
  }

  @override
  String get colorDarkGray => '진회색';

  @override
  String get colorRed => '빨강';

  @override
  String get colorOrange => '주황';

  @override
  String get colorGreen => '초록';

  @override
  String get colorTeal => '청록';

  @override
  String get colorIndigo => '남색';

  @override
  String get colorPurple => '보라';

  @override
  String get colorPink => '분홍';

  @override
  String get colorBrown => '갈색';

  @override
  String get colorSky => '하늘';

  @override
  String get colorLavender => '연보라';

  @override
  String get toolPen => '펜';

  @override
  String get toolHighlighter => '형광펜';

  @override
  String get toolFountain => '만년필';

  @override
  String get toolPencil => '연필';

  @override
  String get toolTape => '정답지 테이프';

  @override
  String get toolAirbrush => '에어브러시';

  @override
  String get toolMarker => '마커';

  @override
  String get toolPaintbrush => '붓';

  @override
  String get toolWatercolor => '수채';

  @override
  String get toolCrayon => '크레용';

  @override
  String get toolCharcoal => '목탄';

  @override
  String get toolSpray => '스프레이';

  @override
  String get tapeClosedSemantics => '가려진 정답, 누르면 보임';

  @override
  String get tapeOpenSemantics => '정답이 보임, 누르면 가림';

  @override
  String kindSlotLabel(String kind, String color, String width) {
    return '$kind, $color, 두께 $width';
  }

  @override
  String get recentColors => '최근';

  @override
  String get widthDecrease => '두께 줄이기';

  @override
  String get widthIncrease => '두께 늘리기';

  @override
  String get colorPickerApply => '적용';

  @override
  String get colorPickerCancel => '취소';

  @override
  String get colorHue => '색조';

  @override
  String get colorSaturation => '채도';

  @override
  String get colorBrightness => '밝기';

  @override
  String customColorSlotLabel(String hex) {
    return '사용자 지정 색 $hex';
  }

  @override
  String get toolsButton => '도구';

  @override
  String get toolbarStyle => '툴바 스타일';

  @override
  String get toolbarStyleSlots => '펜 슬롯';

  @override
  String get toolbarStyleSplit => '펜과 색 따로';

  @override
  String get addPen => '펜 추가';

  @override
  String get addPenConfirm => '추가';

  @override
  String get deletePen => '펜 삭제';

  @override
  String get splitAddColor => '색 추가';

  @override
  String splitColorLabel(String name) {
    return '색: $name';
  }

  @override
  String splitWidthLabel(String width) {
    return '두께 $width pt';
  }

  @override
  String splitOpacityLabel(String percent) {
    return '불투명도 $percent';
  }

  @override
  String get toolArea => '도구 영역';

  @override
  String get toolAreaInline => '툴바에 펼쳐놓기';

  @override
  String get toolAreaPopup => '눌러서 펼치기';

  @override
  String get visibleToolsTitle => '한 번에 볼 도구 수';

  @override
  String get visibleToolsLess => '도구 수 줄이기';

  @override
  String get visibleToolsMore => '도구 수 늘리기';

  @override
  String get palettePenTitle => '펜·형광펜 팔레트';

  @override
  String get paletteAdd => '색 추가';

  @override
  String get paletteReset => '기본값으로';

  @override
  String get paletteFull => '팔레트는 최대 18색이에요.';

  @override
  String paletteEarlier(String color) {
    return '$color 앞으로 이동';
  }

  @override
  String paletteLater(String color) {
    return '$color 뒤로 이동';
  }

  @override
  String paletteRemove(String color) {
    return '$color 삭제';
  }

  @override
  String get penOnlyTitle => '펜으로만 필기';

  @override
  String get penOnlyAuto => '자동';

  @override
  String get penOnlyOn => '켜기';

  @override
  String get penOnlyOff => '끄기';

  @override
  String get toolbarMove => '툴바 위치 바꾸기';

  @override
  String get dockTop => '상단';

  @override
  String get dockLeft => '왼쪽';

  @override
  String get dockRight => '오른쪽';

  @override
  String get dockBottom => '하단';

  @override
  String toolbarDocked(String place) {
    return '툴바를 $place에 붙였어요';
  }

  @override
  String noteChip(String title, int n, int total) {
    return '$title · $n/$total';
  }

  @override
  String noteBackTo(String title) {
    return '‘$title’로 돌아가기';
  }

  @override
  String noteOpened(String title) {
    return '‘$title’ 열림';
  }

  @override
  String get noteBackUndo => '돌아가기';

  @override
  String get pageOverviewOpen => '페이지';

  @override
  String get pageOverviewTitle => '페이지';

  @override
  String get pageAdd => '페이지 추가';

  @override
  String get pageSelect => '선택';

  @override
  String get pageMenu => '페이지 메뉴';

  @override
  String get pageCurrent => '현재';

  @override
  String get pageConflictBadge => '충돌';

  @override
  String pageOutOfBoundsBadge(int n) {
    return '페이지 밖 요소 $n개';
  }

  @override
  String get pageLandscape => '가로';

  @override
  String get pagePortrait => '세로';

  @override
  String pageAdded(int n) {
    return '$n페이지를 추가했어요';
  }

  @override
  String pageDeleted(int n) {
    return '$n페이지를 지웠어요';
  }

  @override
  String pageDuplicated(int n) {
    return '$n페이지를 복제했어요';
  }

  @override
  String get pageUndo => '되돌리기';

  @override
  String get pageDeleteContentConfirm => '내용이 있는 페이지가 있습니다. 정말 삭제하시겠습니까?';

  @override
  String get pageDuplicate => '복제';

  @override
  String get pageDelete => '삭제';

  @override
  String get pagePullMore => '계속 당기면 페이지 추가';

  @override
  String get pagePullRelease => '놓으면 페이지 추가';

  @override
  String pageSelected(int count) {
    return '$count장 선택';
  }

  @override
  String get pageSelectDone => '완료';

  @override
  String get pageMoveEarlier => '앞으로';

  @override
  String get pageMoveLater => '뒤로';

  @override
  String get pageMoveFirst => '맨 앞으로';

  @override
  String get pageMoveLast => '맨 뒤로';

  @override
  String pageMoved(int n, int pos) {
    return '$n페이지를 $pos번째로 옮겼어요';
  }

  @override
  String pagesMoved(int count) {
    return '$count장을 옮겼어요';
  }

  @override
  String pagesDeleted(int count) {
    return '$count장을 지웠어요';
  }

  @override
  String pagesDuplicated(int count) {
    return '$count장을 복제했어요';
  }

  @override
  String get pageBackgroundShort => '배경';

  @override
  String get pageChangeBackground => '배경 바꾸기';

  @override
  String get pageToLandscape => '가로로 바꾸기';

  @override
  String get pageToPortrait => '세로로 바꾸기';

  @override
  String pageBackgroundChanged(int n) {
    return '$n페이지 배경을 바꿨어요';
  }

  @override
  String pagesBackgroundChanged(int count) {
    return '$count장의 배경을 바꿨어요';
  }

  @override
  String pageTurnedLandscape(int n) {
    return '$n페이지를 가로로 바꿨어요';
  }

  @override
  String pageTurnedPortrait(int n) {
    return '$n페이지를 세로로 바꿨어요';
  }

  @override
  String get allNotes => '모든 노트';

  @override
  String get folderAdd => '새 폴더';

  @override
  String folderMenu(String name) {
    return '$name 메뉴';
  }

  @override
  String get folderNewSub => '새 하위 폴더';

  @override
  String get folderRename => '이름 변경';

  @override
  String get folderMove => '이동';

  @override
  String get folderDelete => '삭제';

  @override
  String get folderNameLabel => '폴더 이름';

  @override
  String get folderNameTooLong => '폴더 이름은 100자까지예요.';

  @override
  String get folderSave => '저장';

  @override
  String get searchHint => '제목 검색';

  @override
  String get searchClear => '검색어 지우기';

  @override
  String searchNoResults(String q) {
    return '‘$q’와 맞는 노트가 없어요';
  }

  @override
  String searchResultCount(int n) {
    return '노트 $n개';
  }

  @override
  String get folderEmpty => '이 폴더에 노트가 없어요';

  @override
  String folderDeleteBody(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '이 폴더와 안의 노트 $n개를 앱 휴지통으로 옮겨요.',
      zero: '이 폴더를 앱 휴지통으로 옮겨요.',
    );
    return '$_temp0';
  }

  @override
  String get folderDeleteConfirm => '지우기';

  @override
  String get folderTopLevel => '홈';

  @override
  String get folderColor => '색상';

  @override
  String get folderColorDefault => '기본';

  @override
  String folderColorOption(int n) {
    return '색상 $n';
  }

  @override
  String folderMoveTitle(String name) {
    return '\"$name\" 옮길 곳';
  }

  @override
  String folderMoved(String name) {
    return '\"$name\" 폴더를 옮겼어요';
  }

  @override
  String get folderFailed => '폴더를 바꾸지 못했어요.';

  @override
  String get noteRename => '이름 변경';

  @override
  String get noteMove => '이동';

  @override
  String noteMoveTitle(String name) {
    return '\"$name\" 옮길 곳';
  }

  @override
  String noteMoved(String name) {
    return '\"$name\" 폴더로 옮겼어요';
  }

  @override
  String get noteTitleTooLong => '노트 제목은 100자까지예요.';

  @override
  String get noteActionFailed => '노트를 바꾸지 못했어요.';

  @override
  String get noteCover => '표지';

  @override
  String get noteChangeCover => '표지 변경';

  @override
  String get coverNone => '표지 없음';

  @override
  String coverOptionSelected(String name) {
    return '표지, $name, 선택됨';
  }

  @override
  String coverOptionUnselected(String name) {
    return '표지, $name';
  }

  @override
  String get exportMenu => '내보내기';

  @override
  String get exportPngMenu => 'PNG 내보내기';

  @override
  String get exportPngTitle => 'PNG 크기';

  @override
  String get exportPngTooLarge => '내보내기에는 너무 커요. 캔버스 크기를 줄여 주세요.';

  @override
  String exportSaved(String name) {
    return '저장했어요: $name';
  }

  @override
  String get exportShare => '공유';

  @override
  String get exportSaveFailed => '저장하지 못했어요.';

  @override
  String get exportPngFailed => 'PNG를 내보내지 못했어요.';

  @override
  String get exportPngBackground => '배경 포함';

  @override
  String get exportTitle => 'PDF 내보내기';

  @override
  String get exportRangeAll => '전체';

  @override
  String get exportRangeCurrent => '현재 페이지';

  @override
  String get exportRangeCustom => '페이지 범위';

  @override
  String get exportRangeLabel => '페이지, 예: 3-7';

  @override
  String get exportErrEmpty => '내보낼 페이지를 입력해 주세요.';

  @override
  String get exportErrFormat => '페이지 번호나 3-7처럼 범위로 입력해 주세요.';

  @override
  String get exportErrReversed => '시작 페이지가 끝 페이지보다 뒤에 있어요.';

  @override
  String exportErrOutOfRange(int count) {
    return '페이지는 1부터 $count 사이여야 해요.';
  }

  @override
  String get exportStickies => '스티커 메모 포함';

  @override
  String get exportStart => '내보내기';

  @override
  String exportProgress(int done, int total) {
    return 'PDF 만드는 중 · $done/$total페이지';
  }

  @override
  String get exportFailed => 'PDF를 만들지 못했어요.';

  @override
  String get exportPdfMissing => 'PDF 원본을 아직 받지 못해 내보낼 수 없어요.';

  @override
  String get exportAssetMissing =>
      '아직 이 기기에 없는 이미지가 있어요. 인터넷에 연결해 이미지를 받은 뒤 다시 시도해 주세요.';

  @override
  String get folderParentCard => '상위 폴더로';

  @override
  String get folderOpenHint => '폴더를 열어요';

  @override
  String get folderDropHint => '길게 눌러 다른 폴더 위로 끌면 옮겨요';

  @override
  String get selectCancel => '선택 취소';

  @override
  String get selectMove => '선택한 노트 이동';

  @override
  String get selectDelete => '선택한 노트 삭제';

  @override
  String notesDeleteBody(int n) {
    return '노트 $n개를 지울까요? 휴지통으로 옮겨져요. 휴지통에서 복구할 수 있어요.';
  }

  @override
  String notesMoveTitle(int n) {
    return '노트 $n개 옮길 곳';
  }

  @override
  String notesMoved(int n, String name) {
    return '노트 $n개를 \"$name\" 폴더로 옮겼어요';
  }

  @override
  String get searchOpen => '검색';

  @override
  String get pdfImport => 'PDF 가져오기';

  @override
  String pdfImportProgress(int done, int total) {
    return 'PDF 가져오는 중 · $done/$total페이지';
  }

  @override
  String get pdfErrTooLarge => '100MB보다 큰 PDF는 가져올 수 없어요.';

  @override
  String get pdfErrTooManyPages => '500페이지보다 긴 PDF는 가져올 수 없어요.';

  @override
  String get pdfErrEncrypted => '암호가 걸린 PDF는 가져올 수 없어요.';

  @override
  String get pdfErrUnreadable => '이 파일을 읽을 수 없어요.';

  @override
  String get pdfImportSaveFailed => 'PDF를 노트로 저장하지 못했어요.';

  @override
  String get linkEdit => '링크';

  @override
  String get linkAddress => '주소';

  @override
  String get linkAddressInvalid => 'http://나 https://로 시작하는 주소를 넣으세요';

  @override
  String get linkSetAddress => '주소로 링크';

  @override
  String get linkToPage => '페이지로 링크';

  @override
  String linkPage(int n) {
    return '$n페이지';
  }

  @override
  String get linkRemove => '링크 지우기';

  @override
  String get linkMoved => '링크한 페이지로 이동했어요';

  @override
  String get linkBack => '돌아가기';

  @override
  String get linkNotInNote => '연결된 페이지가 이 노트에 없어요';

  @override
  String get linkConfirm => '이 주소를 열까요?';

  @override
  String get linkOpen => '열기';

  @override
  String get linkOpenFailed => '주소를 열 수 없어요';

  @override
  String get pdfDownloading => 'PDF 받는 중';

  @override
  String get pdfDownloadFailed => 'PDF를 받지 못했어요';

  @override
  String get pdfPageSemantics => 'PDF 페이지';

  @override
  String get helpTitle => '도움말·제스처';

  @override
  String get helpGesturesHeader => '제스처';

  @override
  String get helpOneFinger => '손가락 한 개';

  @override
  String get helpOneFingerBody =>
      '펜으로만 필기가 꺼져 있으면 써요. 켜져 있으면 화면을 옮기기만 해요. 화면 이동은 설정의 한 손가락 스크롤에서 끌 수 있어요.';

  @override
  String get helpTwoFingers => '손가락 두 개';

  @override
  String get helpTwoFingersBody =>
      '모으거나 벌려서 확대·축소하고, 끌어서 화면을 옮겨요. 끌기 시작하면 손을 뗄 때까지 확대되지 않아요.';

  @override
  String get helpThreeFingers => '손가락 세 개';

  @override
  String get helpThreeFingersBody => '옆으로 쓸어서 이전·다음 노트로 가요.';

  @override
  String get helpPenButton => '펜 버튼·펜 뒤쪽';

  @override
  String get helpPenButtonBody => '버튼을 누른 채 쓰거나 펜을 뒤집으면 지워요.';

  @override
  String get helpPenOnlyHeader => '펜으로만 필기';

  @override
  String get helpPenOnlyBody =>
      '자동: 이 기기에서 펜이 한 번 감지되면 손가락으로는 쓰지 않아요. 켜기: 손가락으로 쓰지 않아요. 끄기: 손가락으로도 써요. 두 손가락으로 확대·축소와 화면 이동은 언제나 돼요. 설정에서 바꿀 수 있어요.';

  @override
  String get helpKeysHeader => '외장 키보드';

  @override
  String get helpKeyTools =>
      'P, H, L, E, T: 펜, 형광펜, 올가미, 지우개, 텍스트. 1~9: 그 번호의 펜.';

  @override
  String get helpKeyUndo => 'Ctrl+Z: 실행 취소. Ctrl+Shift+Z 또는 Ctrl+Y: 다시 실행.';

  @override
  String get helpKeyArrows => '방향키: 화면 이동.';

  @override
  String get tutorialNewNote => '여기서 새 노트를 만들어요';

  @override
  String get tutorialFolders => '폴더로 노트를 정리해요';

  @override
  String get tutorialSearch => '제목으로 노트를 찾아요';

  @override
  String get tutorialMarket => '속지, 표지, 브러시를 받아 쓸 수 있어요';

  @override
  String get tutorialTools => '펜과 도구를 골라요. 선택한 도구를 다시 누르면 설정이 열려요';

  @override
  String get tutorialUndo => '방금 한 작업을 되돌려요';

  @override
  String get tutorialPages => '페이지를 훑어보고 옮겨요';

  @override
  String get tutorialMore => '보기 방식, 내보내기 등은 여기에 있어요';

  @override
  String get tutorialProducts => '둘러보고, 마음에 드는 것을 눌러요';

  @override
  String get tutorialProductCard => '상품을 열면 받을 수 있어요';

  @override
  String get tutorialUpload => '직접 만든 것을 올려 나눠요';

  @override
  String get tutorialLabel => '튜토리얼';

  @override
  String get tutorialSkip => '건너뛰기';

  @override
  String get tutorialNext => '다음';

  @override
  String get tutorialDone => '완료';

  @override
  String get tutorialReplay => '튜토리얼 다시 보기';

  @override
  String gestureValueSize(String v) {
    return '$v pt';
  }

  @override
  String gestureValuePercent(String v) {
    return '$v%';
  }

  @override
  String get trash => '휴지통';

  @override
  String get trashEmpty => '휴지통이 비어 있어요.';

  @override
  String get trashNoteBanner => '휴지통의 노트예요. 복구하면 다시 쓸 수 있어요.';

  @override
  String get trashRestore => '복구';

  @override
  String get trashPurge => '영구 삭제';

  @override
  String get trashPurgeConfirm => '한 번 더 누르면 영구 삭제돼요';

  @override
  String get trashEmptyAction => '휴지통 비우기';

  @override
  String get trashEmptyConfirm => '한 번 더 누르면 모두 영구 삭제돼요';

  @override
  String get trashRestored => '복구했어요';

  @override
  String get trashRestoredRoot => '원래 폴더가 없어서 최상위로 복구했어요';

  @override
  String get trashGone => '이미 없어진 항목이에요.';

  @override
  String get trashFailed => '처리하지 못했어요. 다시 시도해 주세요.';

  @override
  String trashNotes(int n) {
    return '노트 $n개';
  }

  @override
  String get trashKindNote => '노트';

  @override
  String get trashKindFolder => '폴더';

  @override
  String trashItemSemantics(String name, String kind, String date) {
    return '$name, $kind, $date에 지움';
  }

  @override
  String trashItemMenu(String name) {
    return '$name 메뉴';
  }

  @override
  String get trashCannotOpen => '열 수 없음';

  @override
  String noteDeleted(String title) {
    return '\"$title\" 노트를 휴지통으로 옮겼어요.';
  }

  @override
  String notesDeleted(int n) {
    return '노트 $n개를 휴지통으로 옮겼어요.';
  }

  @override
  String folderDeleted(String name) {
    return '\"$name\" 폴더를 휴지통으로 옮겼어요.';
  }

  @override
  String itemsDeleteBody(int n) {
    return '$n개 항목을 지울까요? 폴더는 안의 노트와 함께 휴지통으로 옮겨져요. 휴지통에서 복구할 수 있어요.';
  }

  @override
  String itemsMoveTitle(int n) {
    return '항목 $n개 옮길 곳';
  }

  @override
  String itemsMoved(int n, String name) {
    return '항목 $n개를 \"$name\" 폴더로 옮겼어요';
  }

  @override
  String itemsDeleted(int n) {
    return '항목 $n개를 휴지통으로 옮겼어요.';
  }

  @override
  String get brushCurvePressure => '두께 필압 커브';

  @override
  String get brushCurveSizeTilt => '두께 기울기 커브';

  @override
  String get brushCurveOpacityPressure => '불투명도 필압 커브';

  @override
  String get brushCurveOpacityTilt => '불투명도 기울기 커브';

  @override
  String get brushCurveDensityPressure => '농도 필압 커브';

  @override
  String get brushWidth => '두께';

  @override
  String get brushLibrary => '브러시 라이브러리';

  @override
  String get brushAdvanced => '고급 브러시 설정';

  @override
  String get brushOpacity => '불투명도';

  @override
  String get brushTexture => '질감';

  @override
  String get brushTexturePlain => '매끈하게';

  @override
  String get brushTexturePencil => '연필 결';

  @override
  String get brushTextureNone => '없음';

  @override
  String get brushTextureStamp => '연필 스탬프';

  @override
  String get brushDensity => '농도';

  @override
  String get brushTipImage => '팁 이미지';

  @override
  String get brushTextureImage => '텍스처 이미지';

  @override
  String get brushImportImage => '이미지 가져오기';

  @override
  String get brushImageRemove => '이미지 제거';

  @override
  String get brushImageNone => '없음';

  @override
  String get brushImageSet => '설정됨';

  @override
  String get brushSpacing => '간격';

  @override
  String get brushScatter => '산포';

  @override
  String get brushRotation => '회전';

  @override
  String get brushSizeJitter => '크기 지터';

  @override
  String get brushOpacityJitter => '불투명도 지터';

  @override
  String get brushAngleJitter => '각도 지터';

  @override
  String get brushTipScale => '팁 배율';

  @override
  String get brushTipRotation => '팁 회전';

  @override
  String get brushTipFlip => '반전';

  @override
  String get brushFlipNone => '없음';

  @override
  String get brushFlipH => '좌우';

  @override
  String get brushFlipV => '상하';

  @override
  String get brushFlipHV => '상하좌우';

  @override
  String get brushTextureScale => '텍스처 크기';

  @override
  String get brushTextureStrength => '텍스처 강도';

  @override
  String get brushStabilizer => '손떨림 보정';

  @override
  String get brushValueDefault => '기본';

  @override
  String get brushResetDefault => '기본값으로';

  @override
  String get brushImageUnsupported => 'PNG, WebP 이미지만 가져올 수 있어요.';

  @override
  String get brushImageTooLarge => '2MB보다 큰 이미지는 가져올 수 없어요.';

  @override
  String get brushImageTooManyPixels => '가로나 세로가 1024px보다 큰 이미지는 가져올 수 없어요.';

  @override
  String get brushImageUnreadable => '이미지를 읽지 못했어요.';

  @override
  String get brushImageBlank => '그릴 수 있는 부분이 없는 이미지예요.';

  @override
  String get brushImageStoreFailed => '이미지를 저장하지 못했어요.';

  @override
  String get tiltCurveGraph =>
      '기울기 커브 그래프. 빈 곳을 눌러 점을 더하고, 방향키로 점을 옮기거나 끌어서 옮기고, 그래프 밖으로 끌어 놓으면 지워요';

  @override
  String get tiltCurveIn => '기울기';

  @override
  String get tiltCurveOut => '효과';

  @override
  String get opacityCurveGraph =>
      '불투명도 커브 그래프. 빈 곳을 눌러 점을 더하고, 방향키로 점을 옮기거나 끌어서 옮기고, 그래프 밖으로 끌어 놓으면 지워요. 양 끝점을 위아래로 끌면 곡선이 뒤집혀요';

  @override
  String get opacityCurveIn => '필압';

  @override
  String get opacityCurveOut => '농도';

  @override
  String get brushPresets => '브러시 프리셋';

  @override
  String get brushPresetUse => '쓰기:';

  @override
  String get brushPresetDelete => '프리셋 지우기';

  @override
  String get brushPresetName => '프리셋 이름';

  @override
  String get brushPresetRename => '프리셋 이름 바꾸기';

  @override
  String get brushPresetSave => '프리셋 저장';

  @override
  String get settingsCategoryGeneral => '일반';

  @override
  String get settingsCategoryInput => '입력·필기';

  @override
  String get settingsCategoryTools => '도구';

  @override
  String get settingsCategorySupport => '도움말·진단';

  @override
  String get settingsCategoryDevInfo => '개발 정보';

  @override
  String get devInfoText =>
      '이 프로그램은 서버를 제외한 모든 부분이 오픈소스이며, 직접 기여하거나 이슈를 제기해 함께 개선할 수 있습니다. 아래 GitHub 링크, 메일, 플레이스토어 리뷰 등 다양한 방식으로 피드백을 주시면 감사하겠습니다.';

  @override
  String get devInfoEmail => '메일';

  @override
  String get devInfoOpenFailed => '링크를 열 수 없습니다.';

  @override
  String get settingsCategoryAccount => '계정';

  @override
  String get settingsCategoryGestures => '제스처 설정';

  @override
  String get oneFingerScroll => '한 손가락 스크롤';

  @override
  String get oneFingerScrollHint => '펜으로만 필기할 때 한 손가락으로 화면을 옮겨요';

  @override
  String get gestureTwoPinch => '두 손가락: 모으기·벌리기';

  @override
  String get gestureTwoDrag => '두 손가락: 끌기';

  @override
  String get gestureThreeHorizontal => '세 손가락: 좌우';

  @override
  String get gestureThreeVertical => '세 손가락: 위/아래';

  @override
  String get gestureFourHorizontal => '네 손가락: 좌우';

  @override
  String get gestureFourVertical => '네 손가락: 위/아래';

  @override
  String get gestureActionZoom => '확대·축소';

  @override
  String get gestureActionPan => '화면 이동';

  @override
  String get gestureActionNoteMove => '이전·다음 노트';

  @override
  String get gestureActionBrushSize => '브러시 크기';

  @override
  String get gestureActionOpacity => '불투명도';

  @override
  String get gestureActionNone => '없음';

  @override
  String gestureMovedNotice(String action, String from) {
    return '$action을(를) \"$from\"에서 옮겼어요';
  }

  @override
  String get gesturesReset => '제스처를 기본값으로 되돌리기';

  @override
  String get settingsCategoriesLabel => '설정 카테고리';

  @override
  String get settingsSearchLabel => '설정 검색';

  @override
  String get settingsSearchClear => '검색 지우기';

  @override
  String get settingsSearchNone => '결과 없음';

  @override
  String settingsSearchCount(int count) {
    return '결과 $count개';
  }

  @override
  String get backgroundGridSmall => '작은 모눈';

  @override
  String get backgroundDotSmall => '작은 점';

  @override
  String get backgroundCornell => '코넬';

  @override
  String get backgroundCornellLined => '줄 코넬';

  @override
  String get backgroundLinedWide => '넓은 줄';

  @override
  String get pagePaper => '속지색';

  @override
  String get paperWhite => '흰색';

  @override
  String get paperCream => '크림';

  @override
  String get paperBlack => '검정';

  @override
  String get paperBlackHint => '검은 속지에서는 흰색 같은 밝은 펜색이 잘 보여요.';

  @override
  String get customAddCover => '표지 추가';

  @override
  String get customAddPaper => '속지 추가';

  @override
  String get customMine => '내 이미지';

  @override
  String get customDelete => '삭제';

  @override
  String get customRename => '이름 변경';

  @override
  String get customMore => '더 보기';

  @override
  String get customNameLabel => '이름';

  @override
  String get customSave => '저장';

  @override
  String get customDeleteTitle => '이 이미지를 목록에서 삭제할까요?';

  @override
  String get customDeleteBody => '이미 사용 중인 노트는 그대로 보여요.';

  @override
  String get customUnsupported => 'PNG 또는 JPEG 이미지만 추가할 수 있어요.';

  @override
  String get customTooLarge => '2MB보다 큰 이미지는 추가할 수 없어요.';

  @override
  String get customTooSmall => '이미지가 너무 작아요. 가로와 세로가 64픽셀 이상이어야 해요.';

  @override
  String get customTooManyPixels => '이미지가 너무 커요. 가로와 세로가 4096픽셀 이하여야 해요.';

  @override
  String get customLimitReached => '20개까지 추가할 수 있어요. 하나를 삭제한 뒤 다시 해 주세요.';

  @override
  String customPaperPage(String name) {
    return '$name 속지 페이지를 추가했어요';
  }

  @override
  String get customPaperNew => '이 속지로 새 페이지 추가';

  @override
  String customImageName(int n) {
    return '내 이미지 $n';
  }

  @override
  String pagePaperChanged(int n) {
    return '$n페이지 속지색을 바꿨어요';
  }

  @override
  String pagesPaperChanged(int count) {
    return '$count장의 속지색을 바꿨어요';
  }

  @override
  String get brushBlend => '혼합 모드';

  @override
  String get brushBlendNormal => '보통';

  @override
  String get brushBlendMultiply => '곱하기';

  @override
  String get brushBlendScreen => '스크린';

  @override
  String get brushBlendOverlay => '오버레이';

  @override
  String get brushBlendDarken => '어둡게';

  @override
  String get brushBlendLighten => '밝게';

  @override
  String get brushFileExport => '내보내기';

  @override
  String get brushFileImport => '가져오기';

  @override
  String get brushFileExportFailed => '브러시 파일을 저장하지 못했어요.';

  @override
  String get brushFileImported => '브러시를 프리셋으로 가져왔어요.';

  @override
  String get brushFileTooLarge => '브러시 파일이 8MB보다 커요.';

  @override
  String get brushFileInvalid => '올바른 브러시 파일이 아니에요.';

  @override
  String get brushFileNewer => '더 새로운 버전의 앱에서 만든 브러시 파일이에요.';

  @override
  String get brushFileAssetBad => '브러시 파일의 이미지가 없거나 손상됐어요.';

  @override
  String get brushFileFull => '프리셋이 가득 찼어요. 먼저 하나를 지워 주세요.';

  @override
  String get layers => '레이어';

  @override
  String layerName(int n) {
    return '레이어 $n';
  }

  @override
  String get layerAdd => '레이어 추가';

  @override
  String get layerDuplicate => '레이어 복제';

  @override
  String get layerMergeDown => '밑 레이어로 병합';

  @override
  String get layerRename => '이름 바꾸기';

  @override
  String get layerDelete => '레이어 삭제';

  @override
  String get layerShow => '레이어 보이기';

  @override
  String get layerHide => '레이어 숨기기';

  @override
  String layerOpacity(int p) {
    return '불투명도 $p%';
  }

  @override
  String get layerMoveUp => '레이어 위로';

  @override
  String get layerMoveDown => '레이어 아래로';

  @override
  String get layerActive => '활성 레이어';

  @override
  String get layerSelect => '이 레이어에 그리기';

  @override
  String get layerLimit => '레이어는 한 페이지에 최대 32개예요.';

  @override
  String get layerLast => '마지막 레이어는 지울 수 없어요.';

  @override
  String get layerMergeWarnTitle => '병합하면 그림이 달라져요';

  @override
  String get layerMergeWarnBody =>
      '두 레이어의 표시·불투명도·혼합이 달라서, 병합하면 아래 레이어의 설정을 따라요. 병합할까요?';

  @override
  String get layerMergeConfirm => '병합';

  @override
  String get layerMoveTo => '레이어로 이동';

  @override
  String get layerMoveToTitle => '어느 레이어로 옮길까요?';

  @override
  String get fillSource => '채울 대상';

  @override
  String get fillSourceLayer => '활성 레이어';

  @override
  String get fillSourceAll => '보이는 전체';

  @override
  String get puckReset => '퍽 위치 초기화';

  @override
  String puckLabel(String tool, String size, int opacity) {
    return '그림 퍽. $tool, 크기 $size, 불투명도 $opacity퍼센트. 두 번 탭하여 메뉴 열기';
  }

  @override
  String puckLabelBare(String tool) {
    return '그림 퍽. $tool. 두 번 탭하여 메뉴 열기';
  }

  @override
  String get puckMoveUp => '퍽 위로 이동';

  @override
  String get puckMoveDown => '퍽 아래로 이동';

  @override
  String get puckMoveLeft => '퍽 왼쪽으로 이동';

  @override
  String get puckMoveRight => '퍽 오른쪽으로 이동';

  @override
  String get favorites => '즐겨찾기';

  @override
  String get favoriteAdd => '즐겨찾기에 추가';

  @override
  String get favoriteRemove => '즐겨찾기에서 제거';

  @override
  String get favoritesEmpty => '아직 즐겨찾기가 없습니다. 노트나 폴더의 별을 눌러 보세요.';

  @override
  String get noteDock => '노트 도구 UI';

  @override
  String get canvasDock => '캔버스 도구 UI';

  @override
  String get dockToolbar => '툴바';

  @override
  String get dockPuck => '퍽';

  @override
  String get puckDwell => '퍽 편집 상태 진입 시간';

  @override
  String get puckItemBrush => '브러시';

  @override
  String get puckItemColor => '색';

  @override
  String get puckItemSize => '크기';

  @override
  String get puckItemOpacity => '불투명도';

  @override
  String get puckMenu => '도구 메뉴';

  @override
  String get puckDone => '완료';

  @override
  String get puckMenuOpened => '메뉴 열림';

  @override
  String get puckMenuClosed => '메뉴 닫힘';

  @override
  String puckEditing(String name, String value) {
    return '$name 조절 중, $value';
  }

  @override
  String puckItemSelected(String name) {
    return '$name, 선택됨';
  }

  @override
  String puckItemValue(String name, String value) {
    return '$name, $value. 두 번 탭하여 조절';
  }

  @override
  String puckItemUnavailable(String name) {
    return '$name, 사용할 수 없음';
  }

  @override
  String get toolVisibilityTitle => '도구 켜고 끄기';

  @override
  String get toolVisibilityLastPen => '펜 종류는 하나 이상 켜져 있어야 합니다';

  @override
  String get paperVisibilityTitle => '속지 켜고 끄기';

  @override
  String get coverVisibilityTitle => '표지 켜고 끄기';

  @override
  String get market => '마켓';

  @override
  String get marketWaking => '서버를 깨우는 중이에요. 1분쯤 걸려요';

  @override
  String get marketOffline => '인터넷에 연결되면 마켓을 열 수 있어요';

  @override
  String get marketError => '마켓을 열지 못했어요. 잠시 뒤 다시 시도해 주세요.';

  @override
  String get marketLoginExpired => '로그인이 만료됐어요. 노트를 쓰는 계정으로 다시 로그인해 주세요.';

  @override
  String get marketTermsTitle => '마켓 약관 동의';

  @override
  String get marketTermsLicense =>
      '받은 파일은 개인적으로 쓸 수 있고, 그것으로 만든 결과물은 자유롭게 쓸 수 있어요. 파일을 다시 배포하면 안 돼요.';

  @override
  String get marketTermsUpload => '나눌 권리가 있는 것만 올릴 수 있고, 올린 상품은 바로 공개돼요.';

  @override
  String get marketTermsData =>
      '서버는 Google 계정 식별자, 이메일, 닉네임, 약관 동의, 마켓 활동, 올린 파일과 사진, 제목, 설명을 저장해요. 노트는 보내지 않아요.';

  @override
  String get marketTermsDelete =>
      '삭제한 상품은 바로 숨겨지고 30일 뒤에 완전히 삭제돼요. 이미 받은 파일은 남아요.';

  @override
  String get marketTermsLink => '약관';

  @override
  String get marketTermsFull => '약관 전문';

  @override
  String get marketAgree => '동의';

  @override
  String get marketLinkFailed => '페이지를 열지 못했어요. 다시 시도해 주세요.';

  @override
  String get marketTabAll => '전체';

  @override
  String get marketRowPopular => '최신 인기';

  @override
  String get marketRowLatest => '최신 업로드';

  @override
  String get marketRowBrushes => '최신 브러시';

  @override
  String get marketRowPapers => '최신 속지';

  @override
  String get marketSearchHint => '제목, 닉네임 검색';

  @override
  String get marketSearchClose => '검색 닫기';

  @override
  String get marketSortNew => '최신순';

  @override
  String get marketSortPopular => '인기순';

  @override
  String get marketBrowseEmpty => '아직 상품이 없어요.';

  @override
  String get marketNoResults => '검색 결과가 없어요.';

  @override
  String get marketReceive => '받기';

  @override
  String get marketReceiving => '받는 중';

  @override
  String get marketReceived => '받음';

  @override
  String get marketReceivedBrush => '브러시 목록에 추가했어요';

  @override
  String get marketReceivedPaper => '속지 목록에 추가했어요';

  @override
  String get marketReceivedCover => '표지 목록에 추가했어요';

  @override
  String get marketReceivedItems => '받은 상품';

  @override
  String get marketReceivedEmpty => '아직 받은 상품이 없어요.';

  @override
  String get marketRemove => '내 끄적에서 제거';

  @override
  String get marketRemoveBody => '내 끄적에서 제거할까요? 이 상품을 쓴 노트는 그대로 보여요.';

  @override
  String get marketReceiveInvalid => '파일을 확인하지 못해 받지 않았어요.';

  @override
  String get marketLike => '좋아요';

  @override
  String get marketLicense => '개인 사용과 결과물의 자유 사용 가능. 파일 재배포 금지.';

  @override
  String get marketLikeBlocked => '차단되어 좋아요를 누를 수 없어요.';

  @override
  String get marketProfile => '프로필 메뉴';

  @override
  String get marketNoNickname => '닉네임 없음';

  @override
  String get marketChangeNickname => '닉네임 바꾸기';

  @override
  String get marketNicknameLabel => '닉네임';

  @override
  String get marketNicknameBad => '글자, 숫자, _, - 로 2~20자를 써 주세요.';

  @override
  String get marketNicknameTaken => '이미 쓰는 닉네임이에요.';

  @override
  String get marketRateLimited => '너무 자주 바꿨어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get marketSave => '저장';

  @override
  String get marketSetNickname => '닉네임 정하기';

  @override
  String get marketUpload => '업로드';

  @override
  String get marketUploadClose => '닫기';

  @override
  String get marketUploadKind => '종류';

  @override
  String get marketUploadKindBrush => '브러시';

  @override
  String get marketUploadKindPaper => '속지';

  @override
  String get marketUploadKindCover => '표지';

  @override
  String get marketUploadItem => '올릴 항목';

  @override
  String get marketUploadNoItems => '앱에 있는 항목이 없어요.';

  @override
  String get marketUploadPickFile => '파일에서 고르기';

  @override
  String marketUploadPicked(Object name) {
    return '고른 파일: $name';
  }

  @override
  String get marketUploadName => '제목';

  @override
  String get marketUploadDescription => '설명';

  @override
  String get marketUploadPhotos => '홍보 사진 (1~5장)';

  @override
  String get marketUploadAddPhoto => '사진 추가';

  @override
  String marketUploadRemovePhoto(Object n) {
    return '사진 $n 빼기';
  }

  @override
  String marketUploadPhotoAlt(Object title, Object n, Object m) {
    return '$title 사진 $n/$m';
  }

  @override
  String get marketUploadPreparing => '준비하는 중이에요';

  @override
  String get marketUploadRights => '직접 만들었거나 나눌 권리가 있어요';

  @override
  String get marketUploadPublish => '게시하기';

  @override
  String get marketUploadPublishing => '올리는 중이에요';

  @override
  String get marketUploadDone => '게시했어요';

  @override
  String get marketUploadUnapplied => '이전 내용으로 이미 게시됐어요. 바꾼 내용은 반영되지 않았어요.';

  @override
  String get marketUploadDiscard => '입력한 내용이 사라져요. 닫을까요?';

  @override
  String get marketUploadDiscardBusy => '올리는 중이에요. 닫아도 게시될 수 있어요. 닫을까요?';

  @override
  String get marketUploadKeep => '계속 입력';

  @override
  String marketUploadPhotoError(Object message) {
    return '홍보 사진: $message';
  }

  @override
  String get marketErrorTooLarge =>
      '파일이 너무 커요. 브러시는 5MB, 속지·표지는 2MB, 다이어리는 20MB까지예요.';

  @override
  String get marketErrorBadIcon => '브러시 아이콘을 쓸 수 없어요.';

  @override
  String get marketErrorUnsupported => 'PNG 또는 JPEG 이미지만 올릴 수 있어요.';

  @override
  String get marketErrorTooSmall => '이미지가 너무 작아요. 가로와 세로가 64픽셀 이상이어야 해요.';

  @override
  String get marketErrorTooManyPixels => '이미지가 너무 커요. 가로와 세로가 4096픽셀 이하여야 해요.';

  @override
  String get marketErrorNotOnDevice => '이 기기에 필요한 이미지가 없어서 올릴 수 없어요.';

  @override
  String get marketErrorBadPhoto => '읽을 수 없거나 너무 작은 사진이에요.';

  @override
  String get marketErrorBadPhotoCount => '사진은 1~5장이에요.';

  @override
  String get marketErrorBadTitle => '제목은 줄바꿈 없이 1~60자예요.';

  @override
  String get marketErrorBadDescription => '설명은 1000자까지 쓸 수 있어요.';

  @override
  String get marketErrorRightsRequired => '권리 확인에 체크해 주세요.';

  @override
  String get marketErrorBlocked => '차단되어 업로드할 수 없어요.';

  @override
  String get marketErrorServiceFull => '지금은 업로드할 수 없어요';

  @override
  String get marketErrorUserQuotaExceeded => '업로드 용량 200MB를 모두 썼어요';

  @override
  String get marketErrorUploadRateLimited => '업로드를 너무 자주 했어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get marketErrorTermsRequired => '약관이 바뀌었어요. 팝업을 닫고 다시 동의해 주세요.';

  @override
  String get marketErrorNicknameRequired => '닉네임이 필요해요. 팝업을 닫고 다시 열어 주세요.';

  @override
  String get marketErrorProductIdTaken => '게시하지 못했어요. 다시 시도해 주세요.';

  @override
  String get marketFailed => '처리하지 못했어요. 다시 시도해 주세요.';

  @override
  String get marketSignInAgain => '다시 로그인해 주세요.';

  @override
  String get marketDraftSave => '임시저장';

  @override
  String get marketDraftSaved => '임시저장했어요. 이 기기에만 남아요.';

  @override
  String get marketDraftRestored => '임시저장한 내용을 불러왔어요.';

  @override
  String get marketDraftClear => '비우기';

  @override
  String get marketDraftFailed => '임시저장하지 못했어요.';

  @override
  String get marketMine => '내 에셋';

  @override
  String get marketMineEmpty => '아직 올린 상품이 없어요.';

  @override
  String marketMineUsage(Object used, Object quota) {
    return '${used}MB / ${quota}MB 사용 중';
  }

  @override
  String marketMineDownloads(Object n) {
    return '다운로드 $n';
  }

  @override
  String marketMineLikes(Object n) {
    return '좋아요 $n';
  }

  @override
  String get marketMineHidden => '숨김';

  @override
  String get marketMineMore => '더 보기';

  @override
  String get marketMinePhotoFailed => '사진을 불러오지 못했어요.';

  @override
  String marketMineShowPhoto(Object n) {
    return '사진 $n 보기';
  }

  @override
  String get marketMineEdit => '수정';

  @override
  String get marketMineDelete => '삭제';

  @override
  String get marketMineDeleteBody => '이 상품을 삭제할까요? 이미 받은 파일은 남아요.';

  @override
  String get marketMineDeleted => '삭제했어요';

  @override
  String get marketMineSaved => '저장했어요';

  @override
  String get marketMineSaving => '저장하는 중이에요';

  @override
  String get marketMineDiscardBusy => '저장하는 중이에요. 닫아도 저장될 수 있어요. 닫을까요?';

  @override
  String get marketMineBlocked => '차단되어 수정할 수 없어요. 삭제는 할 수 있어요.';

  @override
  String get marketErrorNotFound => '더 이상 볼 수 없는 상품이에요';

  @override
  String get marketLoading => '불러오는 중이에요';

  @override
  String get marketReport => '신고';

  @override
  String get marketReportTitle => '신고하기';

  @override
  String get marketReportCopyright => '저작권 침해';

  @override
  String get marketReportInappropriate => '부적절한 내용';

  @override
  String get marketReportSpam => '스팸';

  @override
  String get marketReportOther => '기타';

  @override
  String get marketReportDescription => '설명 (선택)';

  @override
  String get marketReportSend => '보내기';

  @override
  String get marketReportSent => '신고를 접수했어요';

  @override
  String get marketUploadKindDiary => '다이어리';

  @override
  String get marketRowDiaries => '최신 다이어리';

  @override
  String get marketReceivedDiary => '받은 상품에 추가했어요';

  @override
  String get marketUploadPages => '페이지 표시';

  @override
  String get marketUploadPagesHint =>
      '표지는 한 페이지, 속지는 여러 페이지를 고를 수 있어요. 안 골라도 돼요.';

  @override
  String marketUploadPageN(int n) {
    return '$n페이지';
  }

  @override
  String get marketUploadMarkCover => '표지';

  @override
  String get marketUploadMarkPaper => '속지';

  @override
  String get marketDiaryNewNote => '새 노트';

  @override
  String get marketDiaryCreating => '만드는 중';

  @override
  String get marketDiaryCreated => '새 노트를 만들었어요';

  @override
  String get marketDiaryNoFile => 'PDF 파일을 가져오지 못해 노트를 만들지 않았어요.';

  @override
  String marketDiaryPaperPage(String name, int n) {
    return '$name $n페이지';
  }

  @override
  String get marketErrorNotPdf => 'PDF 파일만 올릴 수 있어요.';

  @override
  String get marketErrorEncrypted => '암호가 걸린 PDF는 올릴 수 없어요.';

  @override
  String get marketErrorCorrupt => '이 PDF를 읽을 수 없어요.';

  @override
  String get marketErrorTooManyPages => '500페이지보다 긴 PDF는 올릴 수 없어요.';

  @override
  String get marketErrorPageOutOfRange => 'PDF에 없는 페이지를 표시했어요.';

  @override
  String get marketErrorPageDuplicate => '같은 속지 페이지를 두 번 표시했어요.';

  @override
  String get marketErrorPageOrder => '속지 페이지 순서가 올바르지 않아요.';

  @override
  String get iconTitle => '도구 아이콘';

  @override
  String get iconAdd => 'SVG 아이콘 추가';

  @override
  String get iconBuiltIn => '기본';

  @override
  String iconUnnamed(int n) {
    return '아이콘 $n';
  }

  @override
  String iconRemove(String name) {
    return '$name 삭제';
  }

  @override
  String get iconRemoveBody => '이 아이콘을 삭제할까요? 이 아이콘을 쓰던 도구는 기본 아이콘으로 보입니다.';

  @override
  String get iconSaveFailed => '아이콘을 저장하지 못했습니다.';

  @override
  String get iconToolEraser => '지우개';

  @override
  String get iconToolEraserPartial => '부분 지우개';

  @override
  String get iconToolShapes => '도형';

  @override
  String get iconToolTriangle => '삼각형';

  @override
  String get iconToolRect => '사각형';

  @override
  String get iconToolCircle => '원';

  @override
  String get iconToolRuler => '자';

  @override
  String get marketUploadKindIconpack => '아이콘팩';

  @override
  String get marketRowIconpacks => '최신 아이콘팩';

  @override
  String get marketReceivedIconpack => '받은 아이콘에 추가했습니다';

  @override
  String get marketErrorPackTooLarge => '아이콘팩이 너무 큽니다(최대 1MB).';

  @override
  String get marketErrorPackNotJson => '아이콘팩 파일을 읽을 수 없습니다.';

  @override
  String get marketErrorPackWrongFormat => '아이콘팩 파일이 아닙니다.';

  @override
  String get marketErrorPackUnsupportedVersion => '지원하지 않는 아이콘팩 버전입니다.';

  @override
  String get marketErrorPackBadIconCount => '아이콘팩에는 아이콘이 1~100개 있어야 합니다.';

  @override
  String marketErrorPackBadName(int n) {
    return '$n번째 아이콘의 이름이 올바르지 않습니다.';
  }

  @override
  String marketErrorPackBadIcon(int n) {
    return '$n번째 아이콘을 쓸 수 없습니다.';
  }

  @override
  String get iconErrorTooBig => '파일이 너무 큽니다(최대 20KB).';

  @override
  String get iconErrorForbiddenDoctype => 'DOCTYPE 선언은 쓸 수 없습니다.';

  @override
  String get iconErrorNotXml => '올바른 SVG(XML) 파일이 아닙니다.';

  @override
  String get iconErrorNotSvgRoot => 'SVG 파일이 아닙니다.';

  @override
  String get iconErrorForbiddenElement => '허용되지 않는 요소가 있습니다.';

  @override
  String get iconErrorForbiddenAttribute => '허용되지 않는 속성이 있습니다.';

  @override
  String get iconErrorForbiddenValue => '허용되지 않는 값이 있습니다.';

  @override
  String get iconErrorBadNumber => '숫자가 올바르지 않습니다.';

  @override
  String get iconErrorBadPath => 'path 데이터가 올바르지 않습니다.';

  @override
  String get iconErrorBadId => 'id가 올바르지 않거나 겹칩니다.';

  @override
  String get iconErrorBadRole => '역할 id를 쓸 수 없는 요소가 있습니다.';

  @override
  String get iconErrorTooDeep => '요소가 너무 깊게 겹쳐 있습니다.';

  @override
  String get iconErrorTooMany => '요소나 좌표가 너무 많습니다.';

  @override
  String get iconErrorBadViewBox => 'viewBox가 지원되는 크기가 아닙니다.';

  @override
  String get iconErrorBadMeta => '이름이나 설명이 너무 길거나 올바르지 않습니다.';

  @override
  String get iconErrorEmpty => '그릴 도형이 없습니다.';

  @override
  String get iconErrorNotString => 'SVG 내용이 없습니다.';

  @override
  String get marketReplaceFile => '파일 바꾸기';

  @override
  String get marketReplaceDone => '파일을 바꿨어요';

  @override
  String get marketReplaceUnapplied => '이전에 보낸 파일이 이미 올라갔어요. 바꾼 파일은 반영되지 않았어요.';

  @override
  String get marketNewVersion => '새 버전';

  @override
  String get marketUpdate => '업데이트';

  @override
  String get marketUpdating => '업데이트하는 중이에요';

  @override
  String get marketUpdated => '업데이트했어요';

  @override
  String get marketUpdateFailed => '업데이트하지 못했어요. 다시 시도해 주세요.';

  @override
  String get marketComments => '댓글';

  @override
  String get marketCommentEmpty => '아직 댓글이 없어요.';

  @override
  String get marketCommentLoadFailed => '댓글을 불러오지 못했어요.';

  @override
  String get marketCommentHint => '댓글 쓰기';

  @override
  String get marketCommentReplyHint => '답글 쓰기';

  @override
  String get marketCommentReply => '답글';

  @override
  String get marketCommentUploader => '올린 사람';

  @override
  String get marketCommentDeleteBody => '이 댓글을 삭제할까요?';

  @override
  String get marketCommentDeleted => '삭제된 댓글이에요';

  @override
  String get marketCommentBlocked => '차단되어 댓글을 쓸 수 없어요.';

  @override
  String get marketCommentBad => '댓글은 1~500자예요.';

  @override
  String get marketCommentRateLimited => '댓글을 너무 자주 썼어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get marketCommentNotReceived => '받은 상품에만 댓글을 쓸 수 있어요.';

  @override
  String get marketCommentNotOwner => '올린 사람만 답글을 쓸 수 있어요.';
}
