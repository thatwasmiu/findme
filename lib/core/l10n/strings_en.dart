import 'package:findme/core/l10n/strings.dart';

/// The English UI (the same words as the web's English).
class StringsEn implements Strings {
  const StringsEn();

  // Common
  @override
  String get close => 'Close';
  @override
  String get cancel => 'Cancel';
  @override
  String get nevermind => 'Never mind';
  @override
  String get delete => 'Delete';
  @override
  String get save => 'Save';
  @override
  String get done => 'Done';
  @override
  String get cantConnect => "Couldn't connect, try again in a bit.";
  @override
  String get lostConnection => 'Lost the connection, try again.';

  // Time words (core/time/format.dart)
  @override
  String get justNow => 'just now';
  @override
  String minAgo(int n) => '$n min ago';
  @override
  String hoursAgo(int n) => '$n h ago';
  @override
  String daysAgo(int n) => n == 1 ? '1 day ago' : '$n days ago';
  @override
  String minutes(int n) => '$n min';
  @override
  String hours(int n) => '$n h';
  @override
  String hoursMinutes(int h, int m) => '$h h $m min';
  @override
  String get expired => 'expired';
  @override
  String minLeft(int n) => '$n min left';
  @override
  String hoursLeft(int n) => '$n h left';
  @override
  String hoursMinutesLeft(int h, int m) => '$h h $m min left';
  @override
  String daysLeft(int n) => n == 1 ? '1 day left' : '$n days left';
  @override
  String decimal(String number) => number;

  // Sign-in and sign-up (auth)
  @override
  String get authWrongLogin => 'Wrong email or password.';
  @override
  String get authNotConfirmed =>
      "This email isn't confirmed yet: sign up again to get a new code.";
  @override
  String get authResetNeeded =>
      'Your password needs a reset: ask the admin for help.';
  @override
  String get authNewPassword =>
      'This account needs a new password: ask the admin to reset it.';
  @override
  String get authTooMany => 'Too many tries, wait a few minutes.';
  @override
  String get authBadPassword =>
      'Your password needs at least 8 characters, with an uppercase letter, a lowercase letter, a number and a special character.';
  @override
  String get authBadName => 'Your name needs 1 to 40 characters.';
  @override
  String get authBadEmail => "That email doesn't look right, check it again.";
  @override
  String get authEmailTaken => 'This email already has an account.';
  @override
  String get authTooManyEmails =>
      'Too many emails sent to this address today. Try again tomorrow.';
  @override
  String get authMailFailed => "Couldn't send the email, try again later.";
  @override
  String get authBadCode => 'Wrong or expired code.';
  @override
  String authFailed(String code) => "That didn't work ($code).";
  @override
  String get noAccount =>
      "This account can't use the map yet. It may be an admin account: manage it on the website's /admin page.";
  @override
  String get starting => 'Starting…';
  @override
  String get tagline => "Everywhere you've been, wrapped up in one lovely map.";
  @override
  String get signOut => 'Sign out';
  @override
  String get privacyPolicy => 'Privacy policy';
  @override
  String get codeSent => 'We sent a 6-digit code to your email.';
  @override
  String get codeResent => 'Sent a new code.';
  @override
  String get yourName => 'Your name';
  @override
  String get email => 'Email';
  @override
  String get password => 'Password';
  @override
  String get codeHint => '6-digit code from the email';
  @override
  String get waitABit => 'One moment…';
  @override
  String get signInButton => 'Sign in';
  @override
  String get createAccountButton => 'Create account';
  @override
  String get confirmButton => 'Confirm';
  @override
  String get resendCode => 'Send a new code';
  @override
  String get noAccountYet => 'No account yet? Sign up';
  @override
  String get backToSignIn => 'Back to sign in';
  @override
  String get forgotPassword => 'Forgot password?';
  @override
  String get resetSent =>
      'If this email has an account, a reset email is on its way. Check spam too.';
  @override
  String get googleButton => 'Continue with Google';
  @override
  String get googleUnfinished =>
      "Google sign-in didn't finish. Try again, or use your email instead.";
  @override
  String socialButton(String name) => 'Continue with $name';
  @override
  String get proveWhy =>
      'The first time you sign in this way, confirm your email with a 6-digit code. If the email already has an account, that account opens.';
  @override
  String get sendCode => 'Send the code';
  @override
  String get authAgain => 'Not done yet: sign in once more.';
  @override
  String get authDisabled =>
      "This account can't be used. Ask the admin for help.";
  @override
  String get authProveEmail =>
      'This email is not confirmed yet. Register with email to get a code.';

  // Setting or changing the password (Account page)
  @override
  String get passwordNone => 'Not set';
  @override
  String get passwordHave => 'Already set';
  @override
  String passwordWhy(String email) =>
      'Set a password to also sign in with $email, without Google.';
  @override
  String get passwordGoogleAsks =>
      "Google may ask you to pick your account again, to make sure it's you.";
  @override
  String get passwordGoogleUnfinished =>
      "Google didn't confirm it's you, so the password isn't saved yet. Try again.";
  @override
  String get passwordSocial =>
      'If you joined with GitHub, Facebook or Discord and never chose a password, use the email link below.';
  @override
  String get currentPassword => 'Current password';
  @override
  String get newPassword => 'New password';
  @override
  String get savePassword => 'Save password';
  @override
  String get showPassword => 'Show password';
  @override
  String get hidePassword => 'Hide password';
  @override
  String get passwordSaved => 'Your new password is saved.';
  @override
  String get passwordSavedElsewhere =>
      "Your new password is saved. Anywhere else you're signed in gets signed out within about an hour.";
  @override
  String get wrongCurrentPassword => 'The current password is wrong.';
  @override
  String get passwordLink => 'Email me a link instead';
  @override
  String passwordLinkSent(String email) =>
      'We sent a link to $email. Check spam too. Choose a new password there, then sign in here again if the app asks.';
  @override
  String get otherGoogle =>
      "That's a different Google account. Pick the one you use for Find Me.";
  @override
  String get passwordTooOld =>
      'You signed in a while ago. Sign out, sign in again and set the password right after.';
  @override
  String get passwordUnsure =>
      "The connection dropped, so it may or may not be saved. Try again once you're online: if the old password is refused, the new one is in place.";

  // One phone per account
  @override
  String get phoneSwitch =>
      'This account is in use on another phone. If you move it here, the other phone will be signed out and stop recording.';
  @override
  String phoneSwitchSend(String email) => 'Send a code to $email';
  @override
  String get phoneSwitchConfirm => 'Move to this phone';
  @override
  String get phoneSwitchRetry => 'The account just changed, try again.';
  @override
  String get movedAway =>
      'This account is in use on another phone, so this one was signed out and stopped recording.';

  // Account sheet
  @override
  String get deleteAccountWarning =>
      "Deleting your account deletes all your paw prints, photos, bag, friends and share links. They can't be brought back.";
  @override
  String typeNameToDelete(String name) => 'Type the name "$name" to delete:';
  @override
  String get nameMismatch =>
      "The name doesn't match, your account is still here.";
  @override
  String get ownerCantDelete => "The owner account can't be deleted.";
  @override
  String get deleteUnfinished =>
      'Not fully deleted yet (lots of data), tap delete once more.';
  @override
  String get account => 'Account';
  @override
  String get myBagAndAvatar => 'My bag & profile picture';
  @override
  String get signOutButton => 'Sign out';
  @override
  String get deleting => 'Deleting…';
  @override
  String get deleteAccountButton => 'Delete account';
  @override
  String get deleteAccountNote =>
      "Deletes all paw prints, photos, friends and links. Can't be undone.";
  @override
  String get language => 'Language';
  @override
  String get followPhone => 'Follow phone';
  @override
  String get langVi => 'Tiếng Việt';
  @override
  String get langEn => 'English';

  // Date filter and trips
  @override
  String get today => 'Today';
  @override
  String get yesterday => 'Yesterday';
  @override
  String get last7Days => '7 days';
  @override
  String get pickDates => 'Pick dates';
  @override
  String tripAutoName(String when) => 'Trip $when';
  @override
  String get preset15m => '15 min';
  @override
  String get preset1h => '1 hour';
  @override
  String get presetTonight => 'tonight';
  @override
  String get presetOpen => 'until I stop';

  // Background location notification (tracker)
  @override
  String get locNotifTitle => 'Find Me is using your location';
  @override
  String get locNotifText => 'Tap to open';
  @override
  String get locNotifChannel => 'Location';

  // Bag (túi đồ)
  @override
  String get bagPhone => 'Phone number';
  @override
  String get bagLink => 'Link';
  @override
  String get bagQr => 'QR code';
  @override
  String get bagPhoto => 'Photo';
  @override
  String get bagNote => 'Secret note';
  @override
  String get photoNotSaved => "Couldn't save the photo, try again.";
  @override
  String get photoUnusable => "This photo can't be used, try another one.";
  @override
  String get photoTooSlow =>
      'This photo is taking too long, try again in a bit.';
  @override
  String get photoTooBig => 'This photo is too big, 20 MB at most.';
  @override
  String get bagZaloHint => 'Phone number or zalo.me link';
  @override
  String get bagEmailHint => 'you@email.com';
  @override
  String get bagNoteHint => 'Write something for your friends';
  @override
  String get bagTwice => 'Each of these goes in the bag only once.';
  @override
  String get bagReceipt => "A photo isn't ready yet, pick that photo again.";
  @override
  String get bagLabelTooLong =>
      'Item name is too long (20 characters at most).';
  @override
  String get bagBadPhone => "That phone number isn't right.";
  @override
  String get bagBadEmail => "That email isn't right.";
  @override
  String get bagBadNote =>
      'The note is empty or too long (500 characters at most).';
  @override
  String bagBadLink(String type) =>
      "$type: the link isn't right (it must start with https:// and be the right site).";
  @override
  String get bagSomethingWrong =>
      "Something in the bag isn't right, check it again.";
  @override
  String get bagCantOpenMine => "Couldn't open the bag, try again later.";
  @override
  String uploadingPercent(int percent) => 'Uploading the photo… $percent%';
  @override
  String get processingPhoto => 'Processing the photo…';
  @override
  String get packingBag => 'Packing the bag…';
  @override
  String get bagSaved => 'Packed in the bag.';
  @override
  String get notSavedTryAgain => "Couldn't save, try again.";
  @override
  String get bagUnsavedClose => "Your bag isn't saved. Close anyway?";
  @override
  String get changeAvatar => 'Change profile picture';
  @override
  String get myBag => 'My bag';
  @override
  String get myBagSub => 'Friends see it when they tap you on the map';
  @override
  String get openingBag => 'Opening the bag…';
  @override
  String get saveBag => 'Save bag';
  @override
  String get addToBag => 'Add to bag';
  @override
  String get pickPhoto => 'Pick a photo';
  @override
  String get pickOtherPhoto => 'Pick another photo';
  @override
  String get itemNameHint => 'Item name (optional)';
  @override
  String get moveLeft => 'Move left';
  @override
  String get moveRight => 'Move right';
  @override
  String get removeFromBag => 'Take out of the bag';

  // Profile picture (avatar_crop.dart)
  @override
  String get photoCantOpen => "Couldn't open this photo, try another one.";
  @override
  String get pickAPhotoFirst => 'Pick a photo first.';
  @override
  String get uploadingPhoto => 'Uploading the photo…';
  @override
  String get photoCantProcess => "Couldn't process this photo.";
  @override
  String get almostDone => 'Almost done…';
  @override
  String get removingPhoto => 'Removing the photo…';
  @override
  String get avatarTitle => 'Profile picture on the map';
  @override
  String get zoom => 'Zoom';
  @override
  String get dragToPosition => 'Drag the photo to place it in the circle';
  @override
  String get backToFurr => 'Remove photo, use Ferr again';
  @override
  String get savePhoto => 'Save photo';

  // Bag sheet (someone's bag)
  @override
  String bagCount(int n) => n == 1 ? '1 lovely item' : '$n lovely items';
  @override
  String get bagEmpty => 'The bag is still empty.';
  @override
  String get bagCantOpen => "Couldn't open this bag, try again later.";
  @override
  String get photoHiding => 'This photo is hiding. Try again later.';
  @override
  String get tapToClose => 'Tap to close';
  @override
  String bagOf(String name) => "$name's bag";
  @override
  String get emptyPocket => 'Empty pocket';

  // Friends (bạn bè)
  @override
  String friendsNow(String name) => 'You and $name are friends now.';
  @override
  String get requestSent => 'Request sent.';
  @override
  String get friendCodeNotFound => "Couldn't find this code.";
  @override
  String get friendCodeSelf => "That's your own code.";
  @override
  String get friendAlready => "You're already friends.";
  @override
  String get friendPending => 'Request already sent, wait for them to answer.';
  @override
  String get friendLimit =>
      'You have the most friends allowed (waiting requests count too).';
  @override
  String get friendGone => "Someone isn't a friend any more, pick again.";
  @override
  String shareWith(String name) => 'Share with $name';
  @override
  String get liveLocation => 'Live location';
  @override
  String get tripsTheySee => 'Trips they can see';
  @override
  String tripsShared(int shared, int all) => 'Sharing $shared of $all trips';
  @override
  String get noTripsYet => 'No trips yet.';
  @override
  String get sharedPhotos => 'Shared photos';
  @override
  String get bagItems => 'Bag';
  @override
  String get cantDoTryAgain => "Couldn't do that, try again.";
  @override
  String get friendsTitle => 'Friends';
  @override
  String get yourCodeLabel => 'Your code  ';
  @override
  String get copy => 'Copy';
  @override
  String get codeCopied => 'Copied your code.';
  @override
  String get enterTheirCode => 'Enter their friend code (e.g. K7QM-3XPA)';
  @override
  String get sendRequest => 'Send request';
  @override
  String get incomingRequests => 'Requests';
  @override
  String get wantsToBeFriends => 'wants to be your friend';
  @override
  String get accept => 'Accept';
  @override
  String get decline => 'Decline';
  @override
  String get declined => 'Declined.';
  @override
  String friendsCount(int n) => 'Friends ($n)';
  @override
  String tripCount(int n) => n == 1 ? '1 trip' : '$n trips';
  @override
  String seenAgo(String when) => 'seen $when';
  @override
  String get showOnMap => 'Show on map';
  @override
  String get bagButton => 'Bag';
  @override
  String openBagOf(String name) => "Open $name's bag";
  @override
  String get share => 'Share';
  @override
  String get removeFriend => 'Remove friend';
  @override
  String removeFriendConfirm(String name) =>
      "Remove $name from your friends? You won't see each other any more.";
  @override
  String friendRemoved(String name) => 'Removed $name.';
  @override
  String get noFriendsYet => 'No friends yet. Send your code to someone close.';
  @override
  String get waiting => 'Waiting';
  @override
  String get notAnswered => "hasn't answered";
  @override
  String get requestCancelled => 'Request cancelled.';
  @override
  String version(String v) => 'Version $v';

  // Photo pins (ghim ảnh)
  @override
  String get fileTooBig => 'This file is too big, 500 MB at most.';
  @override
  String get photoQuotaUsed => "You've used up all your photo space.";
  @override
  String get serverFull => 'Find Me is out of space, try again later.';
  @override
  String get fileTypeUnsupported => "This file type isn't supported.";
  @override
  String get uploadFailed => "Couldn't upload, try again in a bit.";
  @override
  String get locationNeededForPin =>
      "Find Me needs location access to pin photos here. Turn on Location for Find Me in your phone's Settings.";
  @override
  String locationFailed(String reason) =>
      "Couldn't get your location, try again ($reason)";
  @override
  String get viewPhoto => 'View photo';
  @override
  String get viewVideo => 'View video';
  @override
  String get notDoneTryAgain => "Couldn't do that, try again in a bit.";
  @override
  String get deletePinConfirm =>
      "Delete all photos and videos of this place? They can't be brought back.";
  @override
  String photosBy(String name) => "$name's photos";
  @override
  String mediaCount(int n) => n == 1 ? '1 photo/video' : '$n photos/videos';
  @override
  String get takeMorePhotos => 'Take more photos';
  @override
  String get uploading => 'Uploading';
  @override
  String get sharedPhotoNote =>
      'Photos with Share on: friends and links with “Photos” can see them.';
  @override
  String get deleteButton => 'Delete';
  @override
  String get cantOpenTryAgain => "Couldn't open it, try again in a bit.";
  @override
  String get photoNotKept =>
      "Your phone couldn't keep this photo, it may be out of space.";
  @override
  String get photoSending => 'Sending the photo. You can close this.';
  @override
  String get photoWaiting =>
      'Waiting for a connection, then the photo goes on by itself.';
  @override
  String get photoPinGone =>
      'This pin was deleted. Tap Try again to pin the photo in the same place.';
  @override
  String get dropPhoto => 'Discard this photo';
  @override
  String get dropPhotoConfirm =>
      "Discard this photo? It hasn't been sent, so it can't be brought back.";
  @override
  String get takePhotoHere => 'Take a photo here';
  @override
  String get findingYou => 'Finding where you are…';
  @override
  String get tryAgain => 'Try again';
  @override
  String get findingPlaceName => 'Finding the name of this place…';
  @override
  String get placeNameHint => 'Name of this place (optional)';
  @override
  String get noteHint => 'Note (optional)';
  @override
  String get takePhoto => 'Take a photo';

  // Replay (phát lại)
  @override
  String get pause => 'Pause';
  @override
  String get play => 'Play';
  @override
  String speedLabel(String speed) => 'Speed $speed×, tap to change';
  @override
  String get closeReplay => 'Close replay';
  @override
  String get replayPosition => 'Replay position';

  // Trips sheet (các chuyến đi)
  @override
  String get tripRunning => "There's already a trip going.";
  @override
  String get tripBadName => 'A trip name needs 1 to 60 characters.';
  @override
  String get tripBadWindow =>
      "That time range doesn't work (not in the future, 31 days at most).";
  @override
  String get tripLinksGone => 'A trip is gone, pick again.';
  @override
  String get rename => 'Rename';
  @override
  String get alsoDeletesAlbum =>
      " The trip's Look Back album is deleted too, the photos stay.";
  @override
  String deleteTripConfirm(String name) =>
      'Delete the trip "$name"? The route stays in your journey.';
  @override
  String get onTrip => 'On a trip';
  @override
  String onTripLeft(String left) => 'On a trip · $left';
  @override
  String get tripsTitle => 'Trips';
  @override
  String get endTrip => 'End';
  @override
  String get makeAlbum => 'Make album';
  @override
  String get tripName => 'Trip name';
  @override
  String get makeFromJourney => 'Make a trip from this journey';
  @override
  String get makeTrip => 'Make the trip';
  @override
  String get pastTrips => 'Past trips';
  @override
  String get tripMore => 'More';
  @override
  String get newTripsToo => 'New trips too';
  @override
  String newTripsOnFor(String name) =>
      '$name will see every trip you start from now on.';
  @override
  String newTripsOffFor(String name) =>
      '$name will not see new trips by itself.';
  @override
  String tripSeenBy(String names) =>
      'Will be seen by: $names. Change this in Share or Friends, "New trips too".';
  @override
  String get tripSeenByNobody =>
      'Only you see this trip, until you pick it in Share or Friends.';

  // Trip albums (album Look Back)
  @override
  String get styleWall => 'Wall';
  @override
  String get wholeTrip => 'The whole trip';
  @override
  String get albumNoPhotos => 'No photos left for an album, pick photos again.';
  @override
  String get albumBadWindow =>
      "This trip is too long or hasn't started, so no album yet.";
  @override
  String get albumNoLookBack =>
      "Couldn't connect to Look Back, try again in a bit.";
  @override
  String get albumNeedsTitle => 'Give the album a name.';
  @override
  String get makingAlbum => 'Making the album…';
  @override
  String get uploadingMaps => 'Uploading the maps…';
  @override
  String get deleteAlbumConfirm =>
      'Delete this album? Your photos and pins stay as they are.';
  @override
  String get albumTitle => 'Album name';
  @override
  String get albumStyle => 'Style';
  @override
  String albumPhotos(int kept, int all) => 'Photos ($kept/$all)';
  @override
  String get albumPhotosHelp =>
      'Tap to leave a photo out, hold to pick the cover ⭐';
  @override
  String get albumCaptions => "Captions (the pins' names and notes)";
  @override
  String get albumMaps => 'Maps of each place and the whole trip';
  @override
  String get albumMapsSub =>
      'Taken from the map; pages with a map credit © OpenStreetMap';
  @override
  String get albumJourney => 'Journey page (the places you went)';
  @override
  String get createAlbum => 'Create album';
  @override
  String get updateAlbum => 'Update album';
  @override
  String get viewAlbum => 'View album';
  @override
  String get deleteAlbum => 'Delete album';
  @override
  String get photoLeftOut => 'Photo left out';
  @override
  String get photoInAlbum => 'Photo in the album';
  @override
  String get albumCantOpen => "Couldn't open the album, try again in a bit.";
  @override
  String mapNofM(int n, int total) => 'Map $n/$total';
  @override
  String get takingMaps => 'Find Me is taking the maps for the album…';
  @override
  String get skipMaps => 'Skip the maps';

  // Share links (link chia sẻ)
  @override
  String get oneDay => '1 day';
  @override
  String get linkBadLabel => 'The name needs 1 to 40 characters.';
  @override
  String get linkBadExpiry =>
      'The expiry must be in the future and 24 hours at most.';
  @override
  String get linkLimit =>
      'You have the most links allowed. Revoke an old link to make a new one.';
  @override
  String get invalidInfo => "That info isn't valid.";
  @override
  String listNotLoaded(Object e) => "Couldn't load the list: $e";
  @override
  String get linkNotCreated => "Couldn't create the link";
  @override
  String get linkCreated => 'Link made. Tap Copy to send it.';
  @override
  String linkCopied(String label) => 'Copied the link and PIN for "$label".';
  @override
  String linkPin(String pin) => 'PIN: $pin';
  @override
  String get linkLocked =>
      'Locked: someone typed a wrong PIN too many times. Revoke this link and make a new one.';
  @override
  String get linkFullDay =>
      "This link already lasts its full 24 hours, so it can't be extended.";
  @override
  String myLocation(String label) => 'My location ($label)';
  @override
  String get notChanged => "Couldn't change it";
  @override
  String bagClosedFor(String label) => 'Closed the bag for "$label".';
  @override
  String bagOpenFor(String label) => '"$label" can open your bag.';
  @override
  String photosOffFor(String label) => 'Turned photos off for "$label".';
  @override
  String photosOnFor(String label) => '"$label" can see your shared photos.';
  @override
  String get bagLinkConfirm =>
      'Anyone with this link sees your phone number, QR codes and everything in your bag, and links can be passed on to others. Turn it on?';
  @override
  String get photosLinkConfirm =>
      'Anyone with this link sees every photo you turned Share on for. Turn it on?';
  @override
  String get turnOn => 'Turn on';
  @override
  String deleteLinkConfirm(String label) =>
      'Delete the link for "$label" for good? It can\'t be renewed again.';
  @override
  String revokeLinkConfirm(String label) =>
      'Revoke the link for "$label"? They won\'t be able to see it any more.';
  @override
  String get revoke => 'Revoke';
  @override
  String notRevoked(Object e) => "Couldn't revoke: $e";
  @override
  String get expiresAt => 'Expires at';
  @override
  String get shareLocation => 'Share location';
  @override
  String get newLink => 'New link';
  @override
  String get linkLabelHint => 'Who is it for? (e.g. Mom)';
  @override
  String get expiresIn => 'Expires in';
  @override
  String get pickDate => 'Pick a date';
  @override
  String get alsoShow => 'Also show';
  @override
  String get bagCheck => 'Bag';
  @override
  String get photosCheck => 'Shared photos';
  @override
  String get notesCheck => 'Get notes';
  @override
  String notesOnFor(String label) => '"$label" can send you notes.';
  @override
  String notesOffFor(String label) => 'Notes from "$label" are off.';
  @override
  String get createLink => 'Create link';
  @override
  String get sharedLinks => 'Shared links';
  @override
  String get noLinksYet => 'No links yet.';
  @override
  String get pickTrips => 'Pick trips';
  @override
  String tripsPicked(int n) => n == 1 ? '1 trip picked' : '$n trips picked';
  @override
  String linkTimes(String left, String made) => '$left · made $made';
  @override
  String get send => 'Send';
  @override
  String get edit => 'Edit';
  @override
  String linkRenewed(String label, String more) =>
      'Renewed "$label" for $more more.';
  @override
  String linkTripsChanged(String label) => 'Changed the trips of "$label".';
  @override
  String get searchTrips => 'Search trips';
  @override
  String get unpickAll => 'Unpick all';
  @override
  String get noTripsMatch => 'No trips match.';

  // Location tracker (vị trí, ghi hành trình)
  @override
  String get disclosure =>
      "Find Me uses your location in the background, even when you close the app, only for what you turn on: Live location (friends you pick see where you are), Record journey (a journey only you see) and Trips (friends and links you pick see that trip's route). While it's in use there's always a notification, and you can turn it off any time.";
  @override
  String get backgroundLocation => 'Background location';
  @override
  String get no => 'No';
  @override
  String get agree => 'Agree';
  @override
  String get needAlwaysLocation => 'Missing "Always" location access';
  @override
  String get needLocation => 'Missing location access';
  @override
  String get liveStopsAtRestart =>
      'Stops if the phone restarts, until you open Find Me. To avoid that, allow location "Always".';
  @override
  String get locationSwitchedOff => "The phone's location is off";
  @override
  String get gpsWontStart => "GPS isn't starting, trying again";
  @override
  String get openLocationSettings => 'Open location settings';
  @override
  String get badToken => 'Wrong or changed token';
  @override
  String get noToken => 'No token yet';
  @override
  String get accountCantRecord => "This account can't record a journey";
  @override
  String get batterySaverSkews => 'Battery saver: locations will be off';
  @override
  String get sharingAndRecording => 'Sharing location · recording';
  @override
  String get sharingLocation => 'Sharing location';
  @override
  String get recording => 'Recording';
  @override
  String get locationOff => 'Location: off';
  @override
  String get notYet => 'not yet';
  @override
  String get locationTitle => 'Location';
  @override
  String get batterySaverOn =>
      'Battery saver is on: with the screen off, the phone stops GPS, so locations are sparse and off. Turn battery saver off when you need an accurate record.';
  @override
  String get recordJourney => 'Record journey';
  @override
  String get startTrip => 'Start a trip';
  @override
  String get showIndicator => 'Show location indicator';
  @override
  String get preciseLocation => 'More accurate location';
  @override
  String get preciseHint =>
      "Uses the phone's sensors to keep your spot steady while you stand or change floors. This data never leaves the phone.";
  @override
  String get preciseRefused =>
      'This needs the "Physical activity" permission. If the phone no longer asks, allow it in settings.';
  @override
  String get preciseNoAir =>
      "This phone has no air pressure sensor, so it can't tell when you change floors.";
  @override
  String get openSettings => 'Open settings';
  @override
  String pointsWaiting(int n) => 'Points waiting to send: $n';
  @override
  String lastSent(String when) => 'Last sent: $when';
  @override
  String lastPoint(String when) => 'Last point: $when';
  @override
  String pointsRefused(int n) => 'Points refused: $n';
  @override
  String get sendNow => 'Send now';
  @override
  String get batteryOptimization =>
      'If your phone often closes the app, turn off battery optimization for Find Me.';
  @override
  String get endTripLong => 'End the trip';
  @override
  String get recordLocation => 'Record location';
  @override
  String get stopRecording => 'Stop recording the journey';
  @override
  String get liveOff => 'Turn off live location';
  @override
  String get liveOn => 'Turn on live location';

  // Map, trail panel and top bar
  @override
  String get hereNow => 'Here now';
  @override
  String get lastSeenHere => 'Last seen here';
  @override
  String get replay => 'Replay';
  @override
  String get lovelySpot => 'A lovely spot';
  @override
  String get newNotification => 'New notification';
  @override
  String get notesTitle => 'Notes';
  @override
  String noteFrom(String? name, String label) =>
      name == null ? 'Someone with “$label”' : '$name · “$label”';
  @override
  String get notesEmpty =>
      "No notes yet. Notes stay here only while the app is open and aren't saved anywhere.";
  @override
  String get replyHint => 'Reply…';
  @override
  String get reply => 'Reply';
  @override
  String get replyOnlyLive =>
      'Your reply reaches them only while their page is open.';
  @override
  String get replySending => 'Sending…';
  @override
  String get replySent => 'Sent';
  @override
  String get replyFailed => "Didn't send, tap to try again";
  @override
  String replyTooLong(int max) => 'A reply is $max characters at most.';
  @override
  String get noReplyHere => "This note can't be answered.";
  @override
  String get notesYou => 'You';
  @override
  String get onTheMap => 'Show on map';
  @override
  String get spotSentWithNote => 'Sent their location';
  @override
  String get toYourLocation => 'Go to your location';
  @override
  String get toYourLastPoint => 'Go to your last point';
  @override
  String get noPawPrints => 'No paw prints in this range yet.';
  @override
  String get topStops => 'Top stops';
  @override
  String get noLongStops => 'No stop longer than 5 minutes yet';
  @override
  String get dayDiary => 'Day diary';
  @override
  String get stopReplay => '⏹ Stop';
  @override
  String get replayButton => '▶️ Replay';
  @override
  String movingKm(String km) => 'moving · $km km';
  @override
  String yourLocationSeen(String seen) => 'Your location, $seen';
  @override
  String yourLastPointSeen(String seen) => 'Your last point, $seen';
  @override
  String friendsWithRequests(int n) => 'Friends, $n requests';
  @override
  String get friends => 'Friends';
  @override
  String get trip => 'Trips';
  @override
  String get trips => 'Trips';
  @override
  String get followingPawPrints => 'Following the paw prints…';
  @override
  String get max31Days => 'Pick 31 days at most at a time.';
  @override
  String get pawPrintsNotLoaded =>
      "Couldn't load your paw prints, try again in a bit.";
  @override
  String get view => 'View';

  // Plans (plan pins)
  @override
  String get plansTitle => 'Plans';
  @override
  String get noPlansYet => 'No plans yet.';
  @override
  String get planHowToAdd => 'Tap ⚑ on the map to add a stop to a plan.';
  @override
  String get planTapToMove => 'Tap the map to move 📍.';
  @override
  String get newPlan => 'New plan';
  @override
  String get newPlanName => 'New plan';
  @override
  String get newPlanOption => 'New plan';
  @override
  String get planName => 'Plan name';
  @override
  String get addToPlan => 'Add to plan';
  @override
  String get planStopNameHint => 'Name of this place';
  @override
  String get planStopDefaultName => 'Stop';
  @override
  String planStopNumber(int n) => 'Stop $n';
  @override
  String planStopLabel(int n, String name) => 'Stop $n: $name';
  @override
  String planDay(int n) => 'Day $n';
  @override
  String get planDayEarlier => 'Earlier day';
  @override
  String get planDayLater => 'Later day';
  @override
  String get planAddTime => 'Time';
  @override
  String get planClearTime => 'Clear time';
  @override
  String get planMoveEarlier => '↑ Earlier';
  @override
  String get planMoveLater => '↓ Later';
  @override
  String get planRemoveStop => 'Remove stop';
  @override
  String get planOverview => 'See all stops on the map';
  @override
  String get planHide => 'On the map';
  @override
  String get planOff => 'Take off the map';
  @override
  String planSummary(int stops, int days) =>
      '$stops ${stops == 1 ? 'stop' : 'stops'} · $days ${days == 1 ? 'day' : 'days'}';
  @override
  String get planNotSynced => 'not saved online yet';
  @override
  String deletePlanConfirm(String name) => 'Delete the plan "$name"?';
  @override
  String get planLimit =>
      'You have the most plans you can keep. Delete one to make a new one.';
  @override
  String get planStopsFull => 'This plan already has 40 stops.';

  @override
  String get checkIn => 'Check in';
  @override
  String get checkInHere => 'Check in here';
  @override
  String checkedInToday(int days) => 'Checked in today, $days-day streak';
  @override
  String checkinCounted(int days) => days > 1
      ? 'Checked in! $days days in a row.'
      : 'Checked in! Day one of your streak.';
  @override
  String get checkinAlready =>
      'Location saved. You already checked in today, come back tomorrow.';
  @override
  String get locationNeededForCheckin =>
      "Find Me needs location access to check in. Turn on Location for Find Me in your phone's Settings.";
  @override
  String get checkinOtherAccount =>
      "This phone is recording a trail for another account, so it can't check in.";
  @override
  String get checkinNotSent => "Couldn't check in, try again in a bit.";
  @override
  String get checkinReminder => 'Check-in reminder';
  @override
  String streakSummary(int streak, int best, int total) =>
      '$streak days in a row · best $best · $total days in all';
  @override
  String get reminderLabel => "Evening reminder if you haven't checked in";
  @override
  String get reminderOff => 'Off';
  @override
  String get reminderNotSaved => "Couldn't save that, try again.";

  // Offline map
  @override
  String get offlineMapNone => 'Not saved';
  @override
  String get offlineMapHave => 'Saved';
  @override
  String get offlineMapTitle => 'Offline map';
  @override
  String get offlineMapNote =>
      'Save the Vietnam map on this phone to use it with no signal. Use Wi‑Fi, and keep the app open until it finishes.';
  @override
  String offlineMapDownload(String size) => 'Download ($size)';
  @override
  String offlineMapUpdate(String size) => 'Update ($size)';
  @override
  String offlineMapSaved(String date, String size) =>
      'Saved: the $date map ($size)';
  @override
  String offlineMapDownloading(int percent) => 'Downloading… $percent%';
  @override
  String get offlineMapStop => 'Pause';
  @override
  String get offlineMapFailed =>
      "The download didn't finish. Tap download to get the rest.";

  @override
  String get mapStyleTitle => 'Map style';
  @override
  String get mapStyleNote =>
      'Import a map style file made for Find Me. A style only changes colours and pictures and sends nothing out.';
  @override
  String get mapStyleDefault => 'Default';
  @override
  String get mapStyleImport => 'Import a file';
  @override
  String mapStyleError(String reason) => "Couldn't import: $reason";
  @override
  String get mapStyleNotAPack => "this file isn't a Find Me map style.";
  @override
  String get mapStyleTooBig => 'the file is bigger than 3 MB.';
  @override
  String get mapStyleOutside =>
      "this style calls an outside address, so it can't be used.";
  @override
  String get mapStyleNotOurMap =>
      "this style is made for another map and doesn't fit Find Me's.";
  @override
  String get mapStyleTooHeavy =>
      'this style is too heavy (3D or too many layers).';
  @override
  String get mapStyleBadImage => 'the icon pictures in the file are broken.';
  @override
  String get mapStyleGallery => 'Get styles';
  @override
  String get mapStyleGalleryTitle => 'Style templates';
  @override
  String get menuOnMap => 'On the map';
  @override
  String get menuApp => 'App';
  @override
  String get menuPhone => 'Phone';
  @override
  String mapStyleInstalled(String name) => 'Installed and picked $name.';
  @override
  String get mapStyleGalleryFailed =>
      "Couldn't download this style. Check the connection and try again.";

  @override
  String get outfitTitle => "Ferr's outfit";
  @override
  String get outfitNote => 'Only you see it, on this phone.';
  @override
  String get outfitPhotoNote =>
      'Your picture is on the map instead of Ferr. His outfit still shows in the top bar and on the home screen widget.';
  @override
  String get outfitPlain => 'Default';
  @override
  String get outfitNonLa => 'Leaf hat';
  @override
  String get outfitRaincoat => 'Raincoat';
  @override
  String get outfitRider => 'Rider';
  @override
  String get outfitKing => 'King';
  @override
  String get outfitTet => 'Tết áo dài';
  @override
  String get trailStyleTitle => 'Trail style';
  @override
  String get trailStyleNote =>
      'Colours still follow the time of day. Only you see it; friends and share links still get paw prints.';
  @override
  String get trailPaws => 'Paw prints';
  @override
  String get trailShoes => 'Shoe prints';
  @override
  String get trailArrows => 'Arrows';
  @override
  String get trailStars => 'Stars';
  @override
  String get trailFlowers => 'Flowers';
  @override
  String get trailLine => 'Line';

  @override
  String get picturesTitle => 'Map pictures';
  @override
  String get picturesNote =>
      'Houses, hospitals and other places on the map. Zoom in to see the houses. Only you see them, on this phone.';
  @override
  String get picturesHiddenNote =>
      "The map style you use has its own pictures, so a set picked here doesn't show.";
  @override
  String get picturesBadges => 'Default';
  @override
  String get picturesTown => 'Little town';
  @override
  String get picturesOld => 'Old quarter';
  @override
  String get picturesCats => 'Cat village';
  @override
  String get picturesNotASet =>
      "this file isn't a set of Find Me map pictures.";
  @override
  String get picturesOutside =>
      "this set calls an outside address, so it can't be used.";
  @override
  String picturesMissing(String names) => 'the set has no picture for: $names.';
  @override
  String get picturesBadImage =>
      'the pictures in the file are broken or too large.';

  @override
  String get characterTitle => 'Character';
  @override
  String get characterNote =>
      'Who stands on the map, in the top bar and on the home screen widget. Only you see it, on this phone.';
  @override
  String get characterPhotoNote =>
      'Your picture is on the map. The character still shows in the top bar and on the home screen widget.';
  @override
  String get characterBuffalo => 'Buffalo calf';
  @override
  String get characterDuckling => 'Duckling';
  @override
  String get characterFox => 'Fox';
  @override
  String get importPicture => 'Import a picture';
  @override
  String get importSound => 'Import a sound';
  @override
  String get importBusy => 'Importing…';
  @override
  String importTooBig(int mb) => 'the file is bigger than $mb MB.';
  @override
  String get importNotAPicture =>
      "this file isn't a picture, or it is damaged.";
  @override
  String get importHugePicture =>
      'the picture is too large. Make it smaller than 4000 pixels a side and try again.';
  @override
  String get importEmptyPicture =>
      'the picture is see-through, there is nothing to draw.';
  @override
  String get importUnreadable => "this file can't be read.";
  @override
  String get trailOwnNote =>
      'Or use a small picture of your own instead of the prints. Its edge still shows the time of day.';
  @override
  String get markersTitle => 'Map markers';
  @override
  String get markersNote =>
      'Pictures for the places you stayed, a new pin and notes from your link. Only you see them, on this phone.';
  @override
  String get markerStop => 'Stops';
  @override
  String get markerPin => 'New pin';
  @override
  String get markerNote => 'Notes';
  @override
  String markersOwn(int n) => '$n of your own';
  @override
  String get coloursTitle => 'App colours';
  @override
  String get coloursNote =>
      'Import a colour file. Colours that make text hard to read are refused. The map has its own colours, in Map style.';
  @override
  String get coloursNotColours =>
      "this file isn't a set of Find Me app colours.";
  @override
  String coloursHardToRead(String words, String contrast) =>
      '$words would be hard to read (contrast $contrast, at least 4.5 is needed).';
  @override
  String get wordsText => 'text';
  @override
  String get wordsSmall => 'small text';
  @override
  String get wordsPicked => 'the text of what is selected';
  @override
  String get wordsButton => 'text on buttons';
  @override
  String get wordsProblem => 'error messages';
  @override
  String get soundsTitle => 'Sounds';
  @override
  String get soundsNote =>
      "For a friend nearby and for calls. Tap one to hear it. Your phone's silent mode still counts.";
  @override
  String get soundNearby => 'Friend nearby';
  @override
  String get soundCall => 'Calls';
  @override
  String get soundDefault => "The phone's own";
  @override
  String soundsOwn(int n) => '$n of your own';
  @override
  String get soundNotASound => "this phone can't play this file.";
  @override
  String get lookTitle => 'Whole look';
  @override
  String get lookNote =>
      "Put everything picked above in one file to share, or import someone else's. The file holds the pictures and sounds you imported.";
  @override
  String get lookImport => 'Import a look';
  @override
  String get lookShare => 'Share my look';
  @override
  String get lookMine => 'My look';
  @override
  String lookUsed(String name) => 'Now using $name.';
  @override
  String get lookShareFailed => "Couldn't make the file. Try again.";
  @override
  String get lookNotALook =>
      "this file isn't a Find Me look, or it is damaged.";
  @override
  String get lookBadMap => "the map part of this file can't be used.";
  @override
  String get lookReset => 'Reset looks to default';
  @override
  String get lookResetAsk =>
      'Put the character, map, colours and sounds back to the default? What you imported stays in the lists.';
  @override
  String get lookResetYes => 'Reset';

  @override
  String nearbyTitle(String name) => '🐾 $name is nearby';
  @override
  String nearbyBody(String name, int metres) =>
      '$name is about $metres m away. Say hi?';
  @override
  String get nearbyToggle => 'Tell me when nearby';
  @override
  String get nearbyNeedsLive => 'Works while you both have live location on.';
  @override
  String get togetherButton => 'Together';
  @override
  String togetherLabel(String name) => "Mark that you're out with $name";
  @override
  String togetherAsked(String name) =>
      'Told $name. If they tap Together too within 30 minutes, the moment is kept.';
  @override
  String togetherKept(String name) => 'One more time out with $name! 🐾';
  @override
  String togetherCount(int n, String when) =>
      '🐾 Together ${n == 1 ? 'once' : '$n times'} · last $when';
  @override
  String togetherAskFrom(String name) =>
      "$name says you're out together. Tap Together to keep it.";

  @override
  String get updateReady => 'A new version of Find Me is ready.';
  @override
  String get updateRestart => 'Restart';

  // A trip's numbers
  @override
  String get tripSpeed => 'Speed';
  @override
  String get tripDistance => 'Distance';
  @override
  String get tripTime => 'Time';
  @override
  String get tripAverage => 'Average';
  @override
  String get tripTop => 'Top';
  @override
  String get tripNoPoints => 'No points in this trip yet.';
  @override
  String tripDone(String km, String time, String average) =>
      'Trip done: $km in $time, average $average';

  // Voice calls (features/calls)
  @override
  String get callButton => 'Call';
  @override
  String get callSomeone => 'Someone';
  @override
  String get callVoice => 'Voice call';
  @override
  String get callIncoming => 'is calling you';
  @override
  String get callByLink =>
      "From a share link. They can't see your network address.";
  @override
  String get callAnswer => 'Answer';
  @override
  String get callDecline => 'Decline';
  @override
  String get callHangUp => 'Hang up';
  @override
  String get callMute => 'Mute';
  @override
  String get callUnmute => 'Unmute';
  @override
  String get callSpeaker => 'Speaker';
  @override
  String get callAsking => 'Getting ready…';
  @override
  String get callCalling => 'Calling…';
  @override
  String get callRinging => 'Ringing…';
  @override
  String get callConnecting => 'Connecting…';
  @override
  String get callMending => 'Weak connection, reconnecting…';
  @override
  String get callHungUp => 'Call ended';
  @override
  String get callDeclined => "They can't talk right now";
  @override
  String get callBusy => "They're on another call";
  @override
  String get callNoAnswer => 'No answer';
  @override
  String get callMissed => 'Missed call';
  @override
  String get callElsewhere => 'Answered on another phone of yours';
  @override
  String get callNoPhone => "Their phone can't take calls yet";
  @override
  String get callSlow => 'Too many calls. Try again in five minutes.';
  @override
  String get callOff => "Calls aren't available right now";
  @override
  String get callGone => 'This call is already over';
  @override
  String get callOffline => 'No connection';
  @override
  String get callNoMic =>
      "Find Me needs the microphone for calls. Allow it in the phone's settings, then call again.";
  @override
  String get callFailed => "Couldn't connect the call";
  @override
  String get callLost => 'The connection was lost';
  @override
  String get callLimit => 'Calls end after 2 hours';
  @override
  String get callBack => 'Back to the call';
  @override
  String get callMinimise => 'Minimise';
  @override
  String get callLinkStop => 'Turn off calls from this link';
  @override
  String get callLinkStopped => "This link can't call you any more.";
  @override
  String get callsCheck => 'Can call me';
  @override
  String callFriend(String name) => 'Call $name';
  @override
  String callAnyone(String label) => 'Someone · “$label”';
  @override
  String callsOnFor(String label) => '"$label" can call you.';
  @override
  String callsOffFor(String label) => '"$label" can\'t call you any more.';
  @override
  String storeLabel(String name) => 'Store: $name';
  @override
  String get storeOpen => 'Open';
  @override
  String get storeCantOpen => "Couldn't open this page, try again in a bit.";
  @override
  String get openInBrowser => 'Open in browser';
  @override
  String get storeBack => 'Back';
}
