/// Every text the app shows, one member each. `StringsVi` and `StringsEn`
/// implement it, so the compiler checks that both languages are complete.
/// How to add one: docs/guide/23-languages.md.
abstract class Strings {
  // Common
  String get close;
  String get cancel;
  String get nevermind;
  String get delete;
  String get save;
  String get done;
  String get cantConnect;
  String get lostConnection;

  // Time words (core/time/format.dart)
  String get justNow;
  String minAgo(int n);
  String hoursAgo(int n);
  String daysAgo(int n);
  String minutes(int n);
  String hours(int n);
  String hoursMinutes(int h, int m);
  String get expired;
  String minLeft(int n);
  String hoursLeft(int n);
  String hoursMinutesLeft(int h, int m);
  String daysLeft(int n);
  String decimal(String number);

  // Sign-in and sign-up (auth)
  String get authWrongLogin;
  String get authNotConfirmed;
  String get authResetNeeded;
  String get authNewPassword;
  String get authTooMany;
  String get authBadPassword;
  String get authBadName;
  String get authBadEmail;
  String get authEmailTaken;
  String get authTooManyEmails;
  String get authMailFailed;
  String get authBadCode;
  String authFailed(String code);
  String get noAccount;
  String get starting;
  String get tagline;
  String get signOut;
  String get privacyPolicy;
  String get codeSent;
  String get codeResent;
  String get yourName;
  String get email;
  String get password;
  String get codeHint;
  String get waitABit;
  String get signInButton;
  String get createAccountButton;
  String get confirmButton;
  String get resendCode;
  String get noAccountYet;
  String get backToSignIn;
  String get forgotPassword;
  String get resetSent;
  String get googleButton;
  String get googleUnfinished;
  String socialButton(String name);
  String get proveWhy;
  String get sendCode;
  String get authAgain;
  String get authDisabled;
  String get authProveEmail;

  // Setting or changing the password (Account page)
  String get passwordNone;
  String get passwordHave;
  String passwordWhy(String email);
  String get passwordGoogleAsks;
  String get passwordGoogleUnfinished;
  String get passwordSocial;
  String get currentPassword;
  String get newPassword;
  String get savePassword;
  String get showPassword;
  String get hidePassword;
  String get passwordSaved;
  String get passwordSavedElsewhere;
  String get wrongCurrentPassword;
  String get passwordLink;
  String passwordLinkSent(String email);
  String get otherGoogle;
  String get passwordTooOld;
  String get passwordUnsure;

  // One phone per account
  String get phoneSwitch;
  String phoneSwitchSend(String email);
  String get phoneSwitchConfirm;
  String get phoneSwitchRetry;
  String get movedAway;

  // Account sheet
  String get deleteAccountWarning;
  String typeNameToDelete(String name);
  String get nameMismatch;
  String get ownerCantDelete;
  String get deleteUnfinished;
  String get account;
  String get myBagAndAvatar;
  String get signOutButton;
  String get deleting;
  String get deleteAccountButton;
  String get deleteAccountNote;
  String get language;
  String get followPhone;
  String get langVi;
  String get langEn;

  // Date filter and trips
  String get today;
  String get yesterday;
  String get last7Days;
  String get pickDates;
  String tripAutoName(String when);
  String get preset15m;
  String get preset1h;
  String get presetTonight;
  String get presetOpen;

  // Background location notification (tracker)
  String get locNotifTitle;
  String get locNotifText;
  String get locNotifChannel;

  // Bag (túi đồ)
  String get bagPhone;
  String get bagLink;
  String get bagQr;
  String get bagPhoto;
  String get bagNote;
  String get photoNotSaved;
  String get photoUnusable;
  String get photoTooSlow;
  String get photoTooBig;
  String get bagZaloHint;
  String get bagEmailHint;
  String get bagNoteHint;
  String get bagTwice;
  String get bagReceipt;
  String get bagLabelTooLong;
  String get bagBadPhone;
  String get bagBadEmail;
  String get bagBadNote;
  String bagBadLink(String type);
  String get bagSomethingWrong;
  String get bagCantOpenMine;
  String uploadingPercent(int percent);
  String get processingPhoto;
  String get packingBag;
  String get bagSaved;
  String get notSavedTryAgain;
  String get bagUnsavedClose;
  String get changeAvatar;
  String get myBag;
  String get myBagSub;
  String get openingBag;
  String get saveBag;
  String get addToBag;
  String get pickPhoto;
  String get pickOtherPhoto;
  String get itemNameHint;
  String get moveLeft;
  String get moveRight;
  String get removeFromBag;

  // Profile picture (avatar_crop.dart)
  String get photoCantOpen;
  String get pickAPhotoFirst;
  String get uploadingPhoto;
  String get photoCantProcess;
  String get almostDone;
  String get removingPhoto;
  String get avatarTitle;
  String get zoom;
  String get dragToPosition;
  String get backToFurr;
  String get savePhoto;

  // Bag sheet (someone's bag)
  String bagCount(int n);
  String get bagEmpty;
  String get bagCantOpen;
  String get photoHiding;
  String get tapToClose;
  String bagOf(String name);
  String get emptyPocket;

  // Friends (bạn bè)
  String friendsNow(String name);
  String get requestSent;
  String get friendCodeNotFound;
  String get friendCodeSelf;
  String get friendAlready;
  String get friendPending;
  String get friendLimit;
  String get friendGone;
  String shareWith(String name);
  String get liveLocation;
  String get tripsTheySee;
  String tripsShared(int shared, int all);
  String get noTripsYet;
  String get sharedPhotos;
  String get bagItems;
  String get cantDoTryAgain;
  String get friendsTitle;
  String get yourCodeLabel;
  String get copy;
  String get codeCopied;
  String get enterTheirCode;
  String get sendRequest;
  String get incomingRequests;
  String get wantsToBeFriends;
  String get accept;
  String get decline;
  String get declined;
  String friendsCount(int n);
  String tripCount(int n);
  String seenAgo(String when);
  String get showOnMap;
  String get bagButton;
  String openBagOf(String name);
  String get share;
  String get removeFriend;
  String removeFriendConfirm(String name);
  String friendRemoved(String name);
  String get noFriendsYet;
  String get waiting;
  String get notAnswered;
  String get requestCancelled;
  String version(String v);

  // Photo pins (ghim ảnh)
  String get fileTooBig;
  String get photoQuotaUsed;
  String get serverFull;
  String get fileTypeUnsupported;
  String get uploadFailed;
  String get locationNeededForPin;
  String locationFailed(String reason);
  String get viewPhoto;
  String get viewVideo;
  String get notDoneTryAgain;
  String get deletePinConfirm;
  String photosBy(String name);
  String mediaCount(int n);
  String get takeMorePhotos;
  String get uploading;
  String get sharedPhotoNote;
  String get deleteButton;
  String get cantOpenTryAgain;
  String get photoNotKept;
  String get photoSending;
  String get photoWaiting;
  String get photoPinGone;
  String get dropPhoto;
  String get dropPhotoConfirm;
  String get takePhotoHere;
  String get findingYou;
  String get tryAgain;
  String get findingPlaceName;
  String get placeNameHint;
  String get noteHint;
  String get takePhoto;

  // Replay (phát lại)
  String get pause;
  String get play;
  String speedLabel(String speed);
  String get closeReplay;
  String get replayPosition;

  // Trips sheet (các chuyến đi)
  String get tripRunning;
  String get tripBadName;
  String get tripBadWindow;
  String get tripLinksGone;
  String get rename;
  String get alsoDeletesAlbum;
  String deleteTripConfirm(String name);
  String get onTrip;
  String onTripLeft(String left);
  String get tripsTitle;
  String get endTrip;
  String get makeAlbum;
  String get tripName;
  String get makeFromJourney;
  String get makeTrip;
  String get pastTrips;
  String get tripMore;
  String get newTripsToo;
  String newTripsOnFor(String name);
  String newTripsOffFor(String name);
  String tripSeenBy(String names);
  String get tripSeenByNobody;

  // Trip albums (album Look Back)
  String get styleWall;
  String get wholeTrip;
  String get albumNoPhotos;
  String get albumBadWindow;
  String get albumNoLookBack;
  String get albumNeedsTitle;
  String get makingAlbum;
  String get uploadingMaps;
  String get deleteAlbumConfirm;
  String get albumTitle;
  String get albumStyle;
  String albumPhotos(int kept, int all);
  String get albumPhotosHelp;
  String get albumCaptions;
  String get albumMaps;
  String get albumMapsSub;
  String get albumJourney;
  String get createAlbum;
  String get updateAlbum;
  String get viewAlbum;
  String get deleteAlbum;
  String get photoLeftOut;
  String get photoInAlbum;
  String get albumCantOpen;
  String mapNofM(int n, int total);
  String get takingMaps;
  String get skipMaps;

  // Share links (link chia sẻ)
  String get oneDay;
  String get linkBadLabel;
  String get linkBadExpiry;
  String get linkLimit;
  String get invalidInfo;
  String listNotLoaded(Object e);
  String get linkNotCreated;
  String get linkCreated;
  String linkCopied(String label);

  /// The line that goes under the link when copied or sent, and on the link's card.
  String linkPin(String pin);
  String get linkLocked;
  String get linkFullDay;
  String myLocation(String label);
  String get notChanged;
  String bagClosedFor(String label);
  String bagOpenFor(String label);
  String photosOffFor(String label);
  String photosOnFor(String label);
  String get bagLinkConfirm;
  String get photosLinkConfirm;
  String get turnOn;
  String deleteLinkConfirm(String label);
  String revokeLinkConfirm(String label);
  String get revoke;
  String notRevoked(Object e);
  String get expiresAt;
  String get shareLocation;
  String get newLink;
  String get linkLabelHint;
  String get expiresIn;
  String get pickDate;
  String get alsoShow;
  String get bagCheck;
  String get photosCheck;
  String get notesCheck;
  String notesOnFor(String label);
  String notesOffFor(String label);
  String get createLink;
  String get sharedLinks;
  String get noLinksYet;
  String get pickTrips;
  String tripsPicked(int n);
  String linkTimes(String left, String made);
  String get send;
  String get edit;
  String linkRenewed(String label, String more);
  String linkTripsChanged(String label);
  String get searchTrips;
  String get unpickAll;
  String get noTripsMatch;

  // Location tracker (vị trí, ghi hành trình)
  String get disclosure;
  String get backgroundLocation;
  String get no;
  String get agree;
  String get needAlwaysLocation;
  String get needLocation;
  String get liveStopsAtRestart;
  String get locationSwitchedOff;
  String get gpsWontStart;
  String get openLocationSettings;
  String get badToken;
  String get noToken;
  String get accountCantRecord;
  String get batterySaverSkews;
  String get sharingAndRecording;
  String get sharingLocation;
  String get recording;
  String get locationOff;
  String get notYet;
  String get locationTitle;
  String get batterySaverOn;
  String get recordJourney;
  String get startTrip;
  String get showIndicator;
  String get preciseLocation;
  String get preciseHint;
  String get preciseRefused;
  String get preciseNoAir;
  String get openSettings;
  String pointsWaiting(int n);
  String lastSent(String when);
  String lastPoint(String when);
  String pointsRefused(int n);
  String get sendNow;
  String get batteryOptimization;
  String get endTripLong;
  String get recordLocation;
  String get stopRecording;
  String get liveOff;
  String get liveOn;

  // Map, trail panel and top bar
  String get hereNow;
  String get lastSeenHere;
  String get replay;
  String get lovelySpot;
  String get newNotification;

  // Notes from share link viewers, and live replies (features/notes)
  String get notesTitle;
  String noteFrom(String? name, String label);
  String get notesEmpty;
  String get replyHint;
  String get reply;
  String get replyOnlyLive;
  String get replySending;
  String get replySent;
  String get replyFailed;
  String replyTooLong(int max);
  String get noReplyHere;
  String get notesYou;
  String get onTheMap;
  String get spotSentWithNote;
  String get toYourLocation;
  String get toYourLastPoint;
  String get noPawPrints;
  String get topStops;
  String get noLongStops;
  String get dayDiary;
  String get stopReplay;
  String get replayButton;
  String movingKm(String km);
  String yourLocationSeen(String seen);
  String yourLastPointSeen(String seen);
  String friendsWithRequests(int n);
  String get friends;
  String get trip;
  String get trips;
  String get followingPawPrints;
  String get max31Days;
  String get pawPrintsNotLoaded;
  String get view;

  // Plans (plan pins: features/plans)
  String get plansTitle;
  String get noPlansYet;
  String get planHowToAdd;
  String get planTapToMove;
  String get newPlan;
  String get newPlanName;
  String get newPlanOption;
  String get planName;
  String get addToPlan;
  String get planStopNameHint;
  String get planStopDefaultName;
  String planStopNumber(int n);
  String planStopLabel(int n, String name);
  String planDay(int n);
  String get planDayEarlier;
  String get planDayLater;
  String get planAddTime;
  String get planClearTime;
  String get planMoveEarlier;
  String get planMoveLater;
  String get planRemoveStop;
  String get planOverview;
  String get planHide;
  String get planOff;
  String planSummary(int stops, int days);
  String get planNotSynced;
  String deletePlanConfirm(String name);
  String get planLimit;
  String get planStopsFull;

  // Check-ins and streaks (travel-heatmap chapter 30)
  String get checkIn;
  String get checkInHere;
  String checkedInToday(int days);
  String checkinCounted(int days);
  String get checkinAlready;
  String get locationNeededForCheckin;
  String get checkinOtherAccount;
  String get checkinNotSent;
  String get checkinReminder;
  String streakSummary(int streak, int best, int total);
  String get reminderLabel;
  String get reminderOff;
  String get reminderNotSaved;

  // Offline map (trail/presentation/offline_map_setting.dart)
  String get offlineMapNone;
  String get offlineMapHave;
  String get offlineMapTitle;
  String get offlineMapNote;
  String offlineMapDownload(String size);
  String offlineMapUpdate(String size);
  String offlineMapSaved(String date, String size);
  String offlineMapDownloading(int percent);
  String get offlineMapStop;
  String get offlineMapFailed;

  // Map style (trail/presentation/map_style_setting.dart)
  String get mapStyleTitle;
  String get mapStyleNote;
  String get mapStyleDefault;
  String get mapStyleImport;
  String mapStyleError(String reason);
  String get mapStyleNotAPack;
  String get mapStyleTooBig;
  String get mapStyleOutside;
  String get mapStyleNotOurMap;
  String get mapStyleTooHeavy;
  String get mapStyleBadImage;
  String get mapStyleGallery;
  String get mapStyleGalleryTitle;
  String get menuOnMap;
  String get menuApp;
  String get menuPhone;
  String mapStyleInstalled(String name);
  String get mapStyleGalleryFailed;

  // Ferr's outfit and the trail's style (looks/presentation/looks_setting.dart)
  String get outfitTitle;
  String get outfitNote;
  String get outfitPhotoNote;
  String get outfitPlain;
  String get outfitNonLa;
  String get outfitRaincoat;
  String get outfitRider;
  String get outfitKing;
  String get outfitTet;
  String get trailStyleTitle;
  String get trailStyleNote;
  String get trailPaws;
  String get trailShoes;
  String get trailArrows;
  String get trailStars;
  String get trailFlowers;
  String get trailLine;

  // The pictures on the map (looks/presentation/map_pictures_setting.dart)
  String get picturesTitle;
  String get picturesNote;
  String get picturesHiddenNote;
  String get picturesBadges;
  String get picturesTown;
  String get picturesOld;
  String get picturesCats;
  String get picturesNotASet;
  String get picturesOutside;
  String picturesMissing(String names);
  String get picturesBadImage;

  // What people import of their own, and the whole look (features/looks)
  String get characterTitle;
  String get characterNote;
  String get characterPhotoNote;
  String get characterBuffalo;
  String get characterDuckling;
  String get characterFox;
  String get importPicture;
  String get importSound;
  String get importBusy;
  String importTooBig(int mb);
  String get importNotAPicture;
  String get importHugePicture;
  String get importEmptyPicture;
  String get importUnreadable;
  String get trailOwnNote;
  String get markersTitle;
  String get markersNote;
  String get markerStop;
  String get markerPin;
  String get markerNote;
  String markersOwn(int n);
  String get coloursTitle;
  String get coloursNote;
  String get coloursNotColours;
  String coloursHardToRead(String words, String contrast);
  String get wordsText;
  String get wordsSmall;
  String get wordsPicked;
  String get wordsButton;
  String get wordsProblem;
  String get soundsTitle;
  String get soundsNote;
  String get soundNearby;
  String get soundCall;
  String get soundDefault;
  String soundsOwn(int n);
  String get soundNotASound;
  String get lookTitle;
  String get lookNote;
  String get lookImport;
  String get lookShare;
  String get lookMine;
  String lookUsed(String name);
  String get lookShareFailed;
  String get lookNotALook;
  String get lookBadMap;
  String get lookReset;
  String get lookResetAsk;
  String get lookResetYes;

  // Nearby buzz and together moments (features/nearby, features/together; guide 27)
  String nearbyTitle(String name);
  String nearbyBody(String name, int metres);
  String get nearbyToggle;
  String get nearbyNeedsLive;
  String get togetherButton;
  String togetherLabel(String name);
  String togetherAsked(String name);
  String togetherKept(String name);
  String togetherCount(int n, String when);
  String togetherAskFrom(String name);

  // App updates from Google Play (features/update; guide 28)
  String get updateReady;
  String get updateRestart;

  // A trip's numbers (tracker/domain/trip_meter.dart; guide 19)
  String get tripSpeed;
  String get tripDistance;
  String get tripTime;
  String get tripAverage;
  String get tripTop;
  String get tripNoPoints;
  String tripDone(String km, String time, String average);

  // Voice calls (features/calls)
  String get callButton;
  String callFriend(String name);
  String get callSomeone;
  String callAnyone(String label);
  String get callVoice;
  String get callIncoming;
  String get callByLink;
  String get callAnswer;
  String get callDecline;
  String get callHangUp;
  String get callMute;
  String get callUnmute;
  String get callSpeaker;
  String get callAsking;
  String get callCalling;
  String get callRinging;
  String get callConnecting;
  String get callMending;
  String get callHungUp;
  String get callDeclined;
  String get callBusy;
  String get callNoAnswer;
  String get callMissed;
  String get callElsewhere;
  String get callNoPhone;
  String get callSlow;
  String get callOff;
  String get callGone;
  String get callOffline;
  String get callNoMic;
  String get callFailed;
  String get callLost;
  String get callLimit;
  String get callBack;
  String get callMinimise;
  String get callLinkStop;
  String get callLinkStopped;
  String get callsCheck;
  String callsOnFor(String label);
  String callsOffFor(String label);

  // Stores on the map.
  String storeLabel(String name);
  String get storeOpen;
  String get storeCantOpen;
  String get openInBrowser;
  String get storeBack;
}
