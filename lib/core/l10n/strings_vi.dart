import 'package:findme/core/l10n/strings.dart';

/// The Vietnamese UI, copied verbatim from the web.
class StringsVi implements Strings {
  const StringsVi();

  // Common
  @override
  String get close => 'Đóng';
  @override
  String get cancel => 'Huỷ';
  @override
  String get nevermind => 'Thôi';
  @override
  String get delete => 'Xoá';
  @override
  String get save => 'Lưu';
  @override
  String get done => 'Xong';
  @override
  String get cantConnect => 'Không kết nối được, thử lại sau chút nhé.';
  @override
  String get lostConnection => 'Mất kết nối rồi, thử lại nhé.';

  // Time words (core/time/format.dart)
  @override
  String get justNow => 'vừa xong';
  @override
  String minAgo(int n) => '$n phút trước';
  @override
  String hoursAgo(int n) => '$n giờ trước';
  @override
  String daysAgo(int n) => '$n ngày trước';
  @override
  String minutes(int n) => '$n phút';
  @override
  String hours(int n) => '$n giờ';
  @override
  String hoursMinutes(int h, int m) => '$h giờ $m phút';
  @override
  String get expired => 'đã hết hạn';
  @override
  String minLeft(int n) => 'còn $n phút';
  @override
  String hoursLeft(int n) => 'còn $n giờ';
  @override
  String hoursMinutesLeft(int h, int m) => 'còn $h giờ $m phút';
  @override
  String daysLeft(int n) => 'còn $n ngày';
  @override
  String decimal(String number) => number.replaceAll('.', ',');

  // Sign-in and sign-up (auth)
  @override
  String get authWrongLogin => 'Sai email hoặc mật khẩu.';
  @override
  String get authNotConfirmed =>
      'Email này chưa xác nhận: đăng ký lại để nhận mã mới nhé.';
  @override
  String get authResetNeeded => 'Cần đặt lại mật khẩu: nhờ admin giúp nhé.';
  @override
  String get authNewPassword =>
      'Tài khoản cần mật khẩu mới: nhờ admin đặt lại giúp nhé.';
  @override
  String get authTooMany => 'Thử nhiều quá rồi, đợi vài phút nhé.';
  @override
  String get authBadPassword =>
      'Mật khẩu cần ít nhất 8 ký tự, có chữ hoa, chữ thường, số và ký tự đặc biệt.';
  @override
  String get authBadName => 'Tên cần từ 1 đến 40 ký tự.';
  @override
  String get authBadEmail => 'Email chưa đúng, xem lại nhé.';
  @override
  String get authEmailTaken => 'Email này đã có tài khoản.';
  @override
  String get authTooManyEmails =>
      'Đã gửi quá nhiều email tới địa chỉ này hôm nay. Thử lại ngày mai.';
  @override
  String get authMailFailed => 'Chưa gửi được email, thử lại sau.';
  @override
  String get authBadCode => 'Mã không đúng hoặc đã hết hạn.';
  @override
  String authFailed(String code) => 'Chưa được ($code).';
  @override
  String get noAccount =>
      'Tài khoản này chưa dùng được bản đồ. Đây có thể là tài khoản admin: hãy quản trị trên trang web /admin.';
  @override
  String get starting => 'Đang khởi động…';
  @override
  String get tagline =>
      'Mọi nơi bạn đã đi qua, gói gọn trong một tấm bản đồ xinh xắn.';
  @override
  String get signOut => 'Đăng xuất';
  @override
  String get privacyPolicy => 'Chính sách quyền riêng tư';
  @override
  String get codeSent => 'Đã gửi mã 6 số tới email của bạn.';
  @override
  String get codeResent => 'Đã gửi lại mã.';
  @override
  String get yourName => 'Tên của bạn';
  @override
  String get email => 'Email';
  @override
  String get password => 'Mật khẩu';
  @override
  String get codeHint => 'Mã 6 số trong email';
  @override
  String get waitABit => 'Đợi chút…';
  @override
  String get signInButton => 'Đăng nhập';
  @override
  String get createAccountButton => 'Tạo tài khoản';
  @override
  String get confirmButton => 'Xác nhận';
  @override
  String get resendCode => 'Gửi lại mã';
  @override
  String get noAccountYet => 'Chưa có tài khoản? Đăng ký';
  @override
  String get backToSignIn => 'Quay lại đăng nhập';
  @override
  String get forgotPassword => 'Quên mật khẩu?';
  @override
  String get resetSent =>
      'Nếu email này có tài khoản, thư đặt lại mật khẩu đang tới. Xem cả mục thư rác nhé.';
  @override
  String get googleButton => 'Tiếp tục với Google';
  @override
  String get googleUnfinished =>
      'Chưa đăng nhập xong với Google. Thử lại, hoặc dùng email nhé.';
  @override
  String socialButton(String name) => 'Tiếp tục với $name';
  @override
  String get proveWhy =>
      'Lần đầu đăng nhập cách này, bạn cần xác nhận email bằng mã 6 số. Email đã có tài khoản thì sẽ mở đúng tài khoản đó.';
  @override
  String get sendCode => 'Gửi mã';
  @override
  String get authAgain => 'Chưa xong, đăng nhập lại một lần nữa nhé.';
  @override
  String get authDisabled =>
      'Tài khoản này không dùng được. Nhờ admin giúp nhé.';
  @override
  String get authProveEmail =>
      'Email này chưa được xác nhận. Hãy đăng ký bằng email để nhận mã nhé.';

  // Setting or changing the password (Account page)
  @override
  String get passwordNone => 'Chưa đặt';
  @override
  String get passwordHave => 'Đã đặt';
  @override
  String passwordWhy(String email) =>
      'Đặt mật khẩu để đăng nhập được bằng $email, không cần Google.';
  @override
  String get passwordGoogleAsks =>
      'Google có thể hỏi lại bạn chọn tài khoản, để chắc là bạn.';
  @override
  String get passwordGoogleUnfinished =>
      'Google chưa xác nhận được là bạn nên mật khẩu chưa được lưu. Thử lại nhé.';
  @override
  String get passwordSocial =>
      'Nếu bạn vào bằng GitHub, Facebook hoặc Discord và chưa từng đặt mật khẩu, bấm gửi link bên dưới.';
  @override
  String get currentPassword => 'Mật khẩu hiện tại';
  @override
  String get newPassword => 'Mật khẩu mới';
  @override
  String get savePassword => 'Lưu mật khẩu';
  @override
  String get showPassword => 'Hiện mật khẩu';
  @override
  String get hidePassword => 'Ẩn mật khẩu';
  @override
  String get passwordSaved => 'Đã lưu mật khẩu mới.';
  @override
  String get passwordSavedElsewhere =>
      'Đã lưu mật khẩu mới. Những nơi khác đang đăng nhập sẽ bị đăng xuất trong khoảng một giờ.';
  @override
  String get wrongCurrentPassword => 'Mật khẩu hiện tại chưa đúng.';
  @override
  String get passwordLink => 'Gửi link đặt mật khẩu qua email';
  @override
  String passwordLinkSent(String email) =>
      'Đã gửi link tới $email, xem cả mục thư rác nhé. Đặt mật khẩu mới ở đó, rồi đăng nhập lại ở đây nếu app hỏi.';
  @override
  String get otherGoogle =>
      'Đó là một tài khoản Google khác. Chọn đúng tài khoản bạn dùng cho Find Me nhé.';
  @override
  String get passwordTooOld =>
      'Bạn đăng nhập đã lâu. Đăng xuất, đăng nhập lại rồi đặt mật khẩu ngay nhé.';
  @override
  String get passwordUnsure =>
      'Mất mạng giữa chừng nên chưa rõ đã lưu chưa. Có mạng thì thử lại; nếu mật khẩu cũ không đúng nữa thì mật khẩu mới đã được lưu.';

  // One phone per account
  @override
  String get phoneSwitch =>
      'Tài khoản này đang dùng trên một điện thoại khác. Chuyển sang máy này thì máy kia sẽ bị đăng xuất và ngừng ghi vị trí.';
  @override
  String phoneSwitchSend(String email) => 'Gửi mã tới $email';
  @override
  String get phoneSwitchConfirm => 'Chuyển sang máy này';
  @override
  String get phoneSwitchRetry => 'Tài khoản vừa thay đổi, thử lại nhé.';
  @override
  String get movedAway =>
      'Tài khoản này đang dùng trên một điện thoại khác, nên máy này đã đăng xuất và ngừng ghi vị trí.';

  // Account sheet
  @override
  String get deleteAccountWarning =>
      'Xoá tài khoản sẽ xoá hết dấu chân, ảnh, túi đồ, bạn bè và link chia sẻ của bạn. Không lấy lại được.';
  @override
  String typeNameToDelete(String name) => 'Gõ đúng tên "$name" để xoá:';
  @override
  String get nameMismatch => 'Tên chưa khớp, tài khoản vẫn còn nguyên.';
  @override
  String get ownerCantDelete => 'Tài khoản chủ không xoá được.';
  @override
  String get deleteUnfinished =>
      'Chưa xoá xong (nhiều dữ liệu quá), bấm xoá lại lần nữa nhé.';
  @override
  String get account => 'Tài khoản';
  @override
  String get myBagAndAvatar => 'Túi của tôi & ảnh đại diện';
  @override
  String get signOutButton => 'Đăng xuất';
  @override
  String get deleting => 'Đang xoá…';
  @override
  String get deleteAccountButton => 'Xoá tài khoản';
  @override
  String get deleteAccountNote =>
      'Xoá hết dấu chân, ảnh, bạn bè, link. Không hoàn tác được.';
  @override
  String get language => 'Ngôn ngữ';
  @override
  String get followPhone => 'Theo điện thoại';
  @override
  String get langVi => 'Tiếng Việt';
  @override
  String get langEn => 'English';

  // Date filter and trips
  @override
  String get today => 'Hôm nay';
  @override
  String get yesterday => 'Hôm qua';
  @override
  String get last7Days => '7 ngày';
  @override
  String get pickDates => 'Chọn ngày';
  @override
  String tripAutoName(String when) => 'Chuyến đi $when';
  @override
  String get preset15m => '15 phút';
  @override
  String get preset1h => '1 giờ';
  @override
  String get presetTonight => 'đến tối nay';
  @override
  String get presetOpen => 'đến khi tắt';

  // Background location notification (tracker)
  @override
  String get locNotifTitle => 'Find Me đang dùng vị trí';
  @override
  String get locNotifText => 'Chạm để mở';
  @override
  String get locNotifChannel => 'Vị trí';

  // Bag (túi đồ)
  @override
  String get bagPhone => 'Số điện thoại';
  @override
  String get bagLink => 'Đường link';
  @override
  String get bagQr => 'Mã QR';
  @override
  String get bagPhoto => 'Ảnh';
  @override
  String get bagNote => 'Thư bí mật';
  @override
  String get photoNotSaved => 'Chưa lưu được ảnh, thử lại nhé.';
  @override
  String get photoUnusable => 'Ảnh này không dùng được, thử ảnh khác nhé.';
  @override
  String get photoTooSlow => 'Ảnh xử lý lâu quá, thử lại sau chút nhé.';
  @override
  String get photoTooBig => 'Ảnh này lớn quá, tối đa 20 MB nhé.';
  @override
  String get bagZaloHint => 'Số điện thoại hoặc link zalo.me';
  @override
  String get bagEmailHint => 'ban@email.com';
  @override
  String get bagNoteHint => 'Viết gì đó cho bạn bè nhé';
  @override
  String get bagTwice => 'Mỗi loại này chỉ bỏ vào túi một lần thôi.';
  @override
  String get bagReceipt => 'Có ảnh chưa sẵn sàng, chọn lại ảnh đó nhé.';
  @override
  String get bagLabelTooLong => 'Tên món dài quá (tối đa 20 chữ).';
  @override
  String get bagBadPhone => 'Số điện thoại chưa đúng.';
  @override
  String get bagBadEmail => 'Email chưa đúng.';
  @override
  String get bagBadNote => 'Thư trống hoặc dài quá (tối đa 500 chữ).';
  @override
  String bagBadLink(String type) =>
      '$type: link chưa đúng (phải bắt đầu bằng https:// và đúng trang).';
  @override
  String get bagSomethingWrong => 'Có món chưa đúng, kiểm tra lại nhé.';
  @override
  String get bagCantOpenMine => 'Chưa mở được túi, thử lại sau nhé.';
  @override
  String uploadingPercent(int percent) => 'Đang tải ảnh lên… $percent%';
  @override
  String get processingPhoto => 'Đang xử lý ảnh…';
  @override
  String get packingBag => 'Đang cất vào túi…';
  @override
  String get bagSaved => 'Đã cất vào túi.';
  @override
  String get notSavedTryAgain => 'Chưa lưu được, thử lại nhé.';
  @override
  String get bagUnsavedClose => 'Túi chưa được lưu. Đóng luôn nhé?';
  @override
  String get changeAvatar => 'Đổi ảnh đại diện';
  @override
  String get myBag => 'Túi của tôi';
  @override
  String get myBagSub => 'Bạn bè chạm vào bạn trên bản đồ sẽ thấy';
  @override
  String get openingBag => 'Đang mở túi…';
  @override
  String get saveBag => 'Lưu túi';
  @override
  String get addToBag => 'Thêm vào túi';
  @override
  String get pickPhoto => 'Chọn ảnh';
  @override
  String get pickOtherPhoto => 'Chọn ảnh khác';
  @override
  String get itemNameHint => 'Tên món (không bắt buộc)';
  @override
  String get moveLeft => 'Dời sang trái';
  @override
  String get moveRight => 'Dời sang phải';
  @override
  String get removeFromBag => 'Bỏ khỏi túi';

  // Profile picture (avatar_crop.dart)
  @override
  String get photoCantOpen => 'Không mở được ảnh này, thử ảnh khác nhé.';
  @override
  String get pickAPhotoFirst => 'Chọn một tấm ảnh trước nhé.';
  @override
  String get uploadingPhoto => 'Đang tải ảnh lên…';
  @override
  String get photoCantProcess => 'Không xử lý được ảnh này.';
  @override
  String get almostDone => 'Sắp xong…';
  @override
  String get removingPhoto => 'Đang bỏ ảnh…';
  @override
  String get avatarTitle => 'Ảnh đại diện trên bản đồ';
  @override
  String get zoom => 'Phóng to';
  @override
  String get dragToPosition => 'Kéo ảnh để chỉnh vị trí trong vòng tròn';
  @override
  String get backToFurr => 'Bỏ ảnh, dùng lại Ferr';
  @override
  String get savePhoto => 'Lưu ảnh';

  // Bag sheet (someone's bag)
  @override
  String bagCount(int n) => '$n món nhỏ xinh';
  @override
  String get bagEmpty => 'Túi còn trống trơn.';
  @override
  String get bagCantOpen => 'Chưa mở được túi này, thử lại sau nhé.';
  @override
  String get photoHiding => 'Ảnh này đang trốn mất rồi. Thử lại sau nhé.';
  @override
  String get tapToClose => 'Chạm để đóng';
  @override
  String bagOf(String name) => 'Túi của $name';
  @override
  String get emptyPocket => 'Ô trống';

  // Friends (bạn bè)
  @override
  String friendsNow(String name) => 'Bạn và $name đã là bạn bè.';
  @override
  String get requestSent => 'Đã gửi lời mời.';
  @override
  String get friendCodeNotFound => 'Không tìm thấy mã này.';
  @override
  String get friendCodeSelf => 'Đây là mã của bạn mà.';
  @override
  String get friendAlready => 'Hai bạn đã là bạn bè rồi.';
  @override
  String get friendPending => 'Đã gửi lời mời rồi, chờ bạn ấy nhé.';
  @override
  String get friendLimit =>
      'Bạn đã đủ số bạn tối đa (tính cả lời mời đang chờ).';
  @override
  String get friendGone => 'Có người không còn là bạn bè, chọn lại nhé.';
  @override
  String shareWith(String name) => 'Chia sẻ với $name';
  @override
  String get liveLocation => 'Vị trí trực tiếp';
  @override
  String get tripsTheySee => 'Chuyến đi được xem';
  @override
  String tripsShared(int shared, int all) =>
      'Đang chia sẻ $shared/$all chuyến đi';
  @override
  String get noTripsYet => 'Chưa có chuyến đi nào.';
  @override
  String get sharedPhotos => 'Ảnh chia sẻ';
  @override
  String get bagItems => 'Túi đồ';
  @override
  String get cantDoTryAgain => 'Không làm được, thử lại nhé.';
  @override
  String get friendsTitle => 'Bạn bè';
  @override
  String get yourCodeLabel => 'Mã của bạn  ';
  @override
  String get copy => 'Sao chép';
  @override
  String get codeCopied => 'Đã sao chép mã của bạn.';
  @override
  String get enterTheirCode => 'Nhập mã của bạn ấy (vd: K7QM-3XPA)';
  @override
  String get sendRequest => 'Gửi lời mời';
  @override
  String get incomingRequests => 'Lời mời đến';
  @override
  String get wantsToBeFriends => 'muốn làm bạn với bạn';
  @override
  String get accept => 'Đồng ý';
  @override
  String get decline => 'Từ chối';
  @override
  String get declined => 'Đã từ chối.';
  @override
  String friendsCount(int n) => 'Bạn bè ($n)';
  @override
  String tripCount(int n) => '$n chuyến đi';
  @override
  String seenAgo(String when) => 'thấy $when';
  @override
  String get showOnMap => 'Hiện trên bản đồ';
  @override
  String get bagButton => 'Túi';
  @override
  String openBagOf(String name) => 'Mở túi của $name';
  @override
  String get share => 'Chia sẻ';
  @override
  String get removeFriend => 'Xoá bạn';
  @override
  String removeFriendConfirm(String name) =>
      'Xoá $name khỏi bạn bè? Hai bạn sẽ không thấy nhau nữa.';
  @override
  String friendRemoved(String name) => 'Đã xoá $name.';
  @override
  String get noFriendsYet =>
      'Chưa có bạn nào. Gửi mã của bạn cho người thân nhé.';
  @override
  String get waiting => 'Đang chờ';
  @override
  String get notAnswered => 'chưa trả lời';
  @override
  String get requestCancelled => 'Đã huỷ lời mời.';
  @override
  String version(String v) => 'Phiên bản $v';

  // Photo pins (ghim ảnh)
  @override
  String get fileTooBig => 'File này lớn quá, tối đa 500 MB nhé.';
  @override
  String get photoQuotaUsed => 'Bạn đã dùng hết dung lượng ảnh rồi.';
  @override
  String get serverFull => 'Find Me đang đầy chỗ, thử lại sau nhé.';
  @override
  String get fileTypeUnsupported => 'Không hỗ trợ loại file này.';
  @override
  String get uploadFailed => 'Chưa tải lên được, thử lại sau chút nhé.';
  @override
  String get locationNeededForPin =>
      'Cần quyền vị trí để ghim ảnh ở đây. Bật quyền Vị trí cho Find Me trong Cài đặt của máy nhé.';
  @override
  String locationFailed(String reason) =>
      'Chưa lấy được vị trí, thử lại nhé ($reason)';
  @override
  String get viewPhoto => 'Xem ảnh';
  @override
  String get viewVideo => 'Xem video';
  @override
  String get notDoneTryAgain => 'Chưa làm được, thử lại sau chút nhé.';
  @override
  String get deletePinConfirm =>
      'Xoá hết ảnh và video của nơi này? Không lấy lại được đâu.';
  @override
  String photosBy(String name) => 'Ảnh của $name';
  @override
  String mediaCount(int n) => '$n ảnh/video';
  @override
  String get takeMorePhotos => 'Chụp thêm ảnh';
  @override
  String get uploading => 'Đang tải lên';
  @override
  String get sharedPhotoNote =>
      'Ảnh bật Chia sẻ: bạn bè và link có “Ảnh” đều thấy.';
  @override
  String get deleteButton => 'Xoá';
  @override
  String get cantOpenTryAgain => 'Chưa mở được — thử lại sau chút nhé.';
  @override
  String get photoNotKept =>
      'Máy chưa giữ được ảnh này, có thể đã hết chỗ trống.';
  @override
  String get photoSending => 'Đang gửi ảnh, bạn cứ đóng lại nhé.';
  @override
  String get photoWaiting => 'Ảnh đang chờ mạng, có mạng là tự gửi tiếp.';
  @override
  String get photoPinGone =>
      'Ghim này đã bị xoá. Bấm Thử lại để ghim ảnh ở chỗ cũ.';
  @override
  String get dropPhoto => 'Bỏ ảnh này';
  @override
  String get dropPhotoConfirm =>
      'Bỏ ảnh này? Ảnh chưa gửi lên nên không lấy lại được đâu.';
  @override
  String get takePhotoHere => 'Chụp ảnh ở đây';
  @override
  String get findingYou => 'Đang tìm vị trí của bạn…';
  @override
  String get tryAgain => 'Thử lại';
  @override
  String get findingPlaceName => 'Đang tìm tên nơi này…';
  @override
  String get placeNameHint => 'Tên nơi này (không bắt buộc)';
  @override
  String get noteHint => 'Ghi chú (không bắt buộc)';
  @override
  String get takePhoto => 'Chụp ảnh';

  // Replay (phát lại)
  @override
  String get pause => 'Tạm dừng';
  @override
  String get play => 'Phát';
  @override
  String speedLabel(String speed) => 'Tốc độ $speed×, bấm để đổi';
  @override
  String get closeReplay => 'Đóng phát lại';
  @override
  String get replayPosition => 'Thời điểm phát lại';

  // Trips sheet (các chuyến đi)
  @override
  String get tripRunning => 'Đang có một chuyến đi rồi.';
  @override
  String get tripBadName => 'Tên chuyến đi cần từ 1 đến 60 ký tự.';
  @override
  String get tripBadWindow =>
      'Khoảng thời gian chưa hợp lệ (không ở tương lai, tối đa 31 ngày).';
  @override
  String get tripLinksGone => 'Có chuyến đi không còn nữa, chọn lại nhé.';
  @override
  String get rename => 'Đổi tên';
  @override
  String get alsoDeletesAlbum =>
      ' Album Look Back của chuyến đi cũng bị xoá, ảnh thì vẫn còn.';
  @override
  String deleteTripConfirm(String name) =>
      'Xoá chuyến đi "$name"? Đường đi vẫn còn trong hành trình của bạn.';
  @override
  String get onTrip => 'Đang đi';
  @override
  String onTripLeft(String left) => 'Đang đi · $left';
  @override
  String get tripsTitle => 'Các chuyến đi';
  @override
  String get endTrip => 'Kết thúc';
  @override
  String get makeAlbum => 'Làm album';
  @override
  String get tripName => 'Tên chuyến đi';
  @override
  String get makeFromJourney => 'Tạo từ hành trình đang xem';
  @override
  String get makeTrip => 'Tạo chuyến đi';
  @override
  String get pastTrips => 'Đã đi';
  @override
  String get tripMore => 'Xem thêm';
  @override
  String get newTripsToo => 'Cả chuyến đi mới';
  @override
  String newTripsOnFor(String name) =>
      '$name sẽ xem được mọi chuyến đi bạn bắt đầu từ giờ.';
  @override
  String newTripsOffFor(String name) =>
      '$name sẽ không tự xem được chuyến đi mới nữa.';
  @override
  String tripSeenBy(String names) =>
      'Sẽ xem được: $names. Đổi trong Chia sẻ hoặc Bạn bè, mục "Cả chuyến đi mới".';
  @override
  String get tripSeenByNobody =>
      'Chỉ bạn xem được chuyến đi này, cho đến khi bạn chọn nó trong Chia sẻ hoặc Bạn bè.';

  // Trip albums (album Look Back)
  @override
  String get styleWall => 'Bức tường';
  @override
  String get wholeTrip => 'Cả chuyến đi';
  @override
  String get albumNoPhotos =>
      'Chưa còn ảnh nào để làm album, chọn lại ảnh nhé.';
  @override
  String get albumBadWindow =>
      'Chuyến đi này dài quá hoặc chưa bắt đầu, chưa làm album được.';
  @override
  String get albumNoLookBack =>
      'Không kết nối được Look Back, thử lại sau chút nhé.';
  @override
  String get albumNeedsTitle => 'Đặt tên cho album nhé.';
  @override
  String get makingAlbum => 'Đang làm album…';
  @override
  String get uploadingMaps => 'Đang tải bản đồ lên…';
  @override
  String get deleteAlbumConfirm =>
      'Xoá album này? Ảnh và ghim của bạn vẫn còn nguyên.';
  @override
  String get albumTitle => 'Tên album';
  @override
  String get albumStyle => 'Kiểu';
  @override
  String albumPhotos(int kept, int all) => 'Ảnh ($kept/$all)';
  @override
  String get albumPhotosHelp => 'Chạm để bỏ ảnh, giữ để chọn ảnh bìa ⭐';
  @override
  String get albumCaptions => 'Chú thích (tên và ghi chú của ghim)';
  @override
  String get albumMaps => 'Bản đồ từng nơi và cả chuyến đi';
  @override
  String get albumMapsSub =>
      'Chụp từ bản đồ; trang có bản đồ ghi nguồn © OpenStreetMap';
  @override
  String get albumJourney => 'Trang hành trình (các nơi đã đến)';
  @override
  String get createAlbum => 'Tạo album';
  @override
  String get updateAlbum => 'Cập nhật album';
  @override
  String get viewAlbum => 'Xem album';
  @override
  String get deleteAlbum => 'Xoá album';
  @override
  String get photoLeftOut => 'Ảnh đã bỏ';
  @override
  String get photoInAlbum => 'Ảnh trong album';
  @override
  String get albumCantOpen => 'Chưa mở được album, thử lại sau chút nhé.';
  @override
  String mapNofM(int n, int total) => 'Bản đồ $n/$total';
  @override
  String get takingMaps => 'Find Me đang chụp bản đồ cho album…';
  @override
  String get skipMaps => 'Bỏ qua bản đồ';

  // Share links (link chia sẻ)
  @override
  String get oneDay => '1 ngày';
  @override
  String get linkBadLabel => 'Tên cần từ 1 đến 40 ký tự nhé.';
  @override
  String get linkBadExpiry => 'Hạn dùng phải ở tương lai và tối đa 24 giờ.';
  @override
  String get linkLimit =>
      'Bạn đã có đủ số link tối đa. Thu hồi một link cũ để tạo link mới.';
  @override
  String get invalidInfo => 'Thông tin chưa hợp lệ.';
  @override
  String listNotLoaded(Object e) => 'Chưa tải được danh sách: $e';
  @override
  String get linkNotCreated => 'Chưa tạo được link';
  @override
  String get linkCreated => 'Đã tạo link. Bấm Sao chép để gửi.';
  @override
  String linkCopied(String label) => 'Đã sao chép link và mã PIN cho "$label".';
  @override
  String linkPin(String pin) => 'Mã PIN: $pin';
  @override
  String get linkLocked =>
      'Đã khoá: có người nhập sai mã PIN quá nhiều lần. Thu hồi link này rồi tạo link mới nhé.';
  @override
  String get linkFullDay =>
      'Link này đã dùng hết 24 giờ, không gia hạn thêm được.';
  @override
  String myLocation(String label) => 'Vị trí của mình ($label)';
  @override
  String get notChanged => 'Chưa sửa được';
  @override
  String bagClosedFor(String label) => 'Đã đóng túi với "$label".';
  @override
  String bagOpenFor(String label) => '"$label" mở được túi đồ.';
  @override
  String photosOffFor(String label) => 'Đã tắt ảnh với "$label".';
  @override
  String photosOnFor(String label) => '"$label" xem được ảnh đã chia sẻ.';
  @override
  String get bagLinkConfirm =>
      'Ai có link này đều thấy số điện thoại, mã QR và mọi thứ trong túi của bạn, và link có thể bị chuyển tiếp cho người khác. Bật nhé?';
  @override
  String get photosLinkConfirm =>
      'Ai có link này đều thấy mọi ảnh bạn đã bật Chia sẻ. Bật nhé?';
  @override
  String get turnOn => 'Bật';
  @override
  String deleteLinkConfirm(String label) =>
      'Xoá hẳn link của "$label"? Sẽ không gia hạn lại được nữa.';
  @override
  String revokeLinkConfirm(String label) =>
      'Thu hồi link của "$label"? Người đó sẽ không xem được nữa.';
  @override
  String get revoke => 'Thu hồi';
  @override
  String notRevoked(Object e) => 'Chưa thu hồi được: $e';
  @override
  String get expiresAt => 'Hết hạn lúc';
  @override
  String get shareLocation => 'Chia sẻ vị trí';
  @override
  String get newLink => 'Link mới';
  @override
  String get linkLabelHint => 'Gửi cho ai? (vd: Mẹ)';
  @override
  String get expiresIn => 'Hết hạn sau';
  @override
  String get pickDate => 'Chọn ngày';
  @override
  String get alsoShow => 'Cho xem thêm';
  @override
  String get bagCheck => 'Túi đồ';
  @override
  String get photosCheck => 'Ảnh chia sẻ';
  @override
  String get notesCheck => 'Nhận lời nhắn';
  @override
  String notesOnFor(String label) => '"$label" nhắn được cho bạn.';
  @override
  String notesOffFor(String label) => 'Đã tắt lời nhắn từ "$label".';
  @override
  String get createLink => 'Tạo link';
  @override
  String get sharedLinks => 'Link đang chia sẻ';
  @override
  String get noLinksYet => 'Chưa có link nào.';
  @override
  String get pickTrips => 'Chọn chuyến đi';
  @override
  String tripsPicked(int n) => 'Đã chọn $n chuyến';
  @override
  String linkTimes(String left, String made) => '$left · tạo $made';
  @override
  String get send => 'Gửi';
  @override
  String get edit => 'Sửa';
  @override
  String linkRenewed(String label, String more) =>
      'Đã gia hạn "$label" thêm $more.';
  @override
  String linkTripsChanged(String label) => 'Đã đổi chuyến đi của "$label".';
  @override
  String get searchTrips => 'Tìm chuyến đi';
  @override
  String get unpickAll => 'Bỏ chọn hết';
  @override
  String get noTripsMatch => 'Không có chuyến đi nào khớp.';

  // Location tracker (vị trí, ghi hành trình)
  @override
  String get disclosure =>
      'Find Me sẽ dùng vị trí của bạn ở chế độ nền, kể cả khi bạn đóng ứng dụng, chỉ cho những gì bạn bật: Vị trí trực tiếp (bạn bè bạn chọn thấy bạn đang ở đâu), Ghi hành trình (hành trình chỉ bạn xem) và Chuyến đi (bạn bè và link bạn chọn xem đường đi của chuyến đó). Khi đang dùng luôn có thông báo, và bạn tắt được bất cứ lúc nào.';
  @override
  String get backgroundLocation => 'Vị trí ở chế độ nền';
  @override
  String get no => 'Không';
  @override
  String get agree => 'Đồng ý';
  @override
  String get needAlwaysLocation => 'Thiếu quyền vị trí "Luôn luôn"';
  @override
  String get needLocation => 'Thiếu quyền vị trí';
  @override
  String get liveStopsAtRestart =>
      'Sẽ dừng nếu điện thoại khởi động lại, cho đến khi bạn mở Find Me. Muốn tránh, hãy cho phép vị trí "Luôn luôn".';
  @override
  String get locationSwitchedOff => 'Điện thoại đang tắt vị trí';
  @override
  String get gpsWontStart => 'GPS chưa chạy được, đang thử lại';
  @override
  String get openLocationSettings => 'Mở cài đặt vị trí';
  @override
  String get badToken => 'Token sai hoặc đã đổi';
  @override
  String get noToken => 'Chưa có token';
  @override
  String get accountCantRecord => 'Tài khoản này không ghi được hành trình';
  @override
  String get batterySaverSkews => 'Tiết kiệm pin: vị trí sẽ lệch';
  @override
  String get sharingAndRecording => 'Đang chia sẻ vị trí · đang ghi';
  @override
  String get sharingLocation => 'Đang chia sẻ vị trí';
  @override
  String get recording => 'Đang ghi';
  @override
  String get locationOff => 'Vị trí: tắt';
  @override
  String get notYet => 'chưa';
  @override
  String get locationTitle => 'Vị trí';
  @override
  String get batterySaverOn =>
      'Chế độ tiết kiệm pin đang bật: khi tắt màn hình, máy ngừng GPS nên vị trí thưa và lệch. Hãy tắt tiết kiệm pin khi cần ghi đúng.';
  @override
  String get recordJourney => 'Ghi hành trình';
  @override
  String get startTrip => 'Bắt đầu chuyến đi';
  @override
  String get showIndicator => 'Hiện chỉ báo vị trí';
  @override
  String get preciseLocation => 'Vị trí chính xác hơn';
  @override
  String get preciseHint =>
      'Dùng cảm biến của điện thoại để giữ yên vị trí khi bạn đứng một chỗ hoặc lên xuống tầng. Dữ liệu này không rời khỏi máy.';
  @override
  String get preciseRefused =>
      'Cần quyền "Hoạt động thể chất" để bật. Nếu máy không hỏi nữa, hãy cho phép trong cài đặt.';
  @override
  String get preciseNoAir =>
      'Máy này không có cảm biến áp suất, nên không biết bạn lên hay xuống tầng.';
  @override
  String get openSettings => 'Mở cài đặt';
  @override
  String pointsWaiting(int n) => 'Điểm chờ gửi: $n';
  @override
  String lastSent(String when) => 'Gửi lần cuối: $when';
  @override
  String lastPoint(String when) => 'Điểm cuối: $when';
  @override
  String pointsRefused(int n) => 'Điểm bị từ chối: $n';
  @override
  String get sendNow => 'Gửi ngay';
  @override
  String get batteryOptimization =>
      'Nếu máy hay tắt ứng dụng, hãy tắt tối ưu pin cho Find Me.';
  @override
  String get endTripLong => 'Kết thúc chuyến đi';
  @override
  String get recordLocation => 'Ghi lại vị trí';
  @override
  String get stopRecording => 'Dừng ghi hành trình';
  @override
  String get liveOff => 'Tắt vị trí trực tiếp';
  @override
  String get liveOn => 'Bật vị trí trực tiếp';

  // Map, trail panel and top bar
  @override
  String get hereNow => 'Đang ở đây';
  @override
  String get lastSeenHere => 'Lần cuối thấy ở đây';
  @override
  String get replay => 'Phát lại';
  @override
  String get lovelySpot => 'Một nơi xinh xinh';
  @override
  String get newNotification => 'Có thông báo mới';
  @override
  String get notesTitle => 'Lời nhắn';
  @override
  String noteFrom(String? name, String label) =>
      name == null ? 'Người có link “$label”' : '$name · “$label”';
  @override
  String get notesEmpty =>
      'Chưa có lời nhắn nào. Lời nhắn chỉ ở đây khi app còn mở, không lưu ở đâu cả.';
  @override
  String get replyHint => 'Trả lời…';
  @override
  String get reply => 'Trả lời';
  @override
  String get replyOnlyLive =>
      'Câu trả lời chỉ tới được khi trang của họ còn mở.';
  @override
  String get replySending => 'Đang gửi…';
  @override
  String get replySent => 'Đã gửi';
  @override
  String get replyFailed => 'Chưa gửi được, bấm để gửi lại';
  @override
  String replyTooLong(int max) => 'Câu trả lời tối đa $max ký tự.';
  @override
  String get noReplyHere => 'Lời nhắn này không trả lời được.';
  @override
  String get notesYou => 'Bạn';
  @override
  String get onTheMap => 'Xem trên bản đồ';
  @override
  String get spotSentWithNote => 'Đã gửi kèm vị trí';
  @override
  String get toYourLocation => 'Về vị trí của bạn';
  @override
  String get toYourLastPoint => 'Về điểm cuối của bạn';
  @override
  String get noPawPrints => 'Chưa có dấu chân nào trong khoảng này.';
  @override
  String get topStops => 'Chỗ dừng nhiều nhất';
  @override
  String get noLongStops => 'Chưa dừng chỗ nào lâu hơn 5 phút';
  @override
  String get dayDiary => 'Nhật ký ngày';
  @override
  String get stopReplay => '⏹ Dừng';
  @override
  String get replayButton => '▶️ Phát lại';
  @override
  String movingKm(String km) => 'di chuyển · $km km';
  @override
  String yourLocationSeen(String seen) => 'Vị trí của bạn, $seen';
  @override
  String yourLastPointSeen(String seen) => 'Điểm cuối của bạn, $seen';
  @override
  String friendsWithRequests(int n) => 'Bạn bè, $n lời mời';
  @override
  String get friends => 'Bạn bè';
  @override
  String get trip => 'Chuyến đi';
  @override
  String get trips => 'Các chuyến đi';
  @override
  String get followingPawPrints => 'Đang lần theo dấu chân…';
  @override
  String get max31Days => 'Chọn tối đa 31 ngày một lần nhé.';
  @override
  String get pawPrintsNotLoaded =>
      'Chưa tải được dấu chân — thử lại sau chút nhé.';
  @override
  String get view => 'Xem';

  // Plans (plan pins)
  @override
  String get plansTitle => 'Kế hoạch';
  @override
  String get noPlansYet => 'Chưa có kế hoạch nào.';
  @override
  String get planHowToAdd => 'Bấm ⚑ trên bản đồ để thêm một điểm vào kế hoạch.';
  @override
  String get planTapToMove => 'Chạm vào bản đồ để dời 📍.';
  @override
  String get newPlan => 'Tạo kế hoạch';
  @override
  String get newPlanName => 'Kế hoạch mới';
  @override
  String get newPlanOption => 'Kế hoạch mới';
  @override
  String get planName => 'Tên kế hoạch';
  @override
  String get addToPlan => 'Thêm vào kế hoạch';
  @override
  String get planStopNameHint => 'Tên nơi này';
  @override
  String get planStopDefaultName => 'Điểm dừng';
  @override
  String planStopNumber(int n) => 'Điểm $n';
  @override
  String planStopLabel(int n, String name) => 'Điểm $n: $name';
  @override
  String planDay(int n) => 'Ngày $n';
  @override
  String get planDayEarlier => 'Ngày trước';
  @override
  String get planDayLater => 'Ngày sau';
  @override
  String get planAddTime => 'Giờ';
  @override
  String get planClearTime => 'Bỏ giờ';
  @override
  String get planMoveEarlier => '↑ Lên trước';
  @override
  String get planMoveLater => '↓ Xuống sau';
  @override
  String get planRemoveStop => 'Xoá điểm này';
  @override
  String get planOverview => 'Xem tất cả điểm trên bản đồ';
  @override
  String get planHide => 'Đang hiện';
  @override
  String get planOff => 'Ẩn khỏi bản đồ';
  @override
  String planSummary(int stops, int days) => '$stops điểm · $days ngày';
  @override
  String get planNotSynced => 'chưa lưu lên máy chủ';
  @override
  String deletePlanConfirm(String name) => 'Xoá kế hoạch "$name"?';
  @override
  String get planLimit =>
      'Bạn đã có số kế hoạch tối đa. Xoá bớt một cái để tạo mới.';
  @override
  String get planStopsFull => 'Kế hoạch này đã đủ 40 điểm.';

  @override
  String get checkIn => 'Check-in';
  @override
  String get checkInHere => 'Check-in ở đây';
  @override
  String checkedInToday(int days) => 'Hôm nay đã check-in, chuỗi $days ngày';
  @override
  String checkinCounted(int days) => days > 1
      ? 'Đã check-in! Chuỗi $days ngày liền.'
      : 'Đã check-in! Ngày đầu tiên của chuỗi.';
  @override
  String get checkinAlready =>
      'Đã lưu vị trí. Hôm nay bạn đã check-in rồi, mai quay lại nhé.';
  @override
  String get locationNeededForCheckin =>
      'Cần quyền vị trí để check-in. Bật quyền Vị trí cho Find Me trong Cài đặt của máy nhé.';
  @override
  String get checkinOtherAccount =>
      'Máy này đang ghi hành trình cho tài khoản khác, nên chưa check-in được.';
  @override
  String get checkinNotSent => 'Chưa check-in được, thử lại sau chút nhé.';
  @override
  String get checkinReminder => 'Nhắc check-in';
  @override
  String streakSummary(int streak, int best, int total) =>
      'Đang có $streak ngày liền · dài nhất $best · tổng $total ngày';
  @override
  String get reminderLabel => 'Nhắc buổi tối khi chưa check-in';
  @override
  String get reminderOff => 'Tắt';
  @override
  String get reminderNotSaved => 'Chưa lưu được, thử lại nhé.';

  // Offline map
  @override
  String get offlineMapNone => 'Chưa tải';
  @override
  String get offlineMapHave => 'Đã lưu';
  @override
  String get offlineMapTitle => 'Bản đồ ngoại tuyến';
  @override
  String get offlineMapNote =>
      'Lưu bản đồ Việt Nam vào máy để xem khi không có mạng. Nên dùng Wi‑Fi và để app mở đến khi tải xong.';
  @override
  String offlineMapDownload(String size) => 'Tải về ($size)';
  @override
  String offlineMapUpdate(String size) => 'Cập nhật ($size)';
  @override
  String offlineMapSaved(String date, String size) =>
      'Đã lưu bản ngày $date ($size)';
  @override
  String offlineMapDownloading(int percent) => 'Đang tải… $percent%';
  @override
  String get offlineMapStop => 'Dừng';
  @override
  String get offlineMapFailed =>
      'Tải chưa xong. Bấm tải để tải tiếp phần còn lại.';

  @override
  String get mapStyleTitle => 'Kiểu bản đồ';
  @override
  String get mapStyleNote =>
      'Nhập một tệp kiểu bản đồ làm cho Find Me. Kiểu chỉ đổi màu và hình, không gửi gì ra ngoài.';
  @override
  String get mapStyleDefault => 'Mặc định';
  @override
  String get mapStyleImport => 'Nhập từ tệp';
  @override
  String mapStyleError(String reason) => 'Không nhập được: $reason';
  @override
  String get mapStyleNotAPack => 'tệp này không phải kiểu bản đồ của Find Me.';
  @override
  String get mapStyleTooBig => 'tệp lớn hơn 3 MB.';
  @override
  String get mapStyleOutside =>
      'kiểu này gọi tới một địa chỉ bên ngoài, nên không dùng được.';
  @override
  String get mapStyleNotOurMap =>
      'kiểu này làm cho bản đồ khác, không khớp bản đồ Find Me.';
  @override
  String get mapStyleTooHeavy => 'kiểu này quá nặng (3D hoặc quá nhiều lớp).';
  @override
  String get mapStyleBadImage => 'hình biểu tượng trong tệp bị lỗi.';
  @override
  String get mapStyleGallery => 'Kho kiểu';
  @override
  String get mapStyleGalleryTitle => 'Kho kiểu';
  @override
  String get menuOnMap => 'Trên bản đồ';
  @override
  String get menuApp => 'Ứng dụng';
  @override
  String get menuPhone => 'Điện thoại';
  @override
  String mapStyleInstalled(String name) => 'Đã cài và chọn kiểu $name.';
  @override
  String get mapStyleGalleryFailed =>
      'Không tải được kiểu này. Kiểm tra mạng rồi thử lại.';

  @override
  String get outfitTitle => 'Trang phục của Ferr';
  @override
  String get outfitNote => 'Chỉ mình bạn thấy, trên điện thoại này.';
  @override
  String get outfitPhotoNote =>
      'Trên bản đồ là ảnh đại diện của bạn thay cho Ferr. Trang phục vẫn hiện ở thanh trên cùng và tiện ích màn hình chính.';
  @override
  String get outfitPlain => 'Mặc định';
  @override
  String get outfitNonLa => 'Nón lá';
  @override
  String get outfitRaincoat => 'Áo mưa';
  @override
  String get outfitRider => 'Phượt thủ';
  @override
  String get outfitKing => 'Nhà vua';
  @override
  String get outfitTet => 'Áo dài Tết';
  @override
  String get trailStyleTitle => 'Kiểu đường đi';
  @override
  String get trailStyleNote =>
      'Màu vẫn theo giờ trong ngày. Chỉ mình bạn thấy; bạn bè và link chia sẻ vẫn là dấu chân mèo.';
  @override
  String get trailPaws => 'Chân mèo';
  @override
  String get trailShoes => 'Dấu giày';
  @override
  String get trailArrows => 'Mũi tên';
  @override
  String get trailStars => 'Ngôi sao';
  @override
  String get trailFlowers => 'Bông hoa';
  @override
  String get trailLine => 'Đường liền';

  @override
  String get picturesTitle => 'Hình trên bản đồ';
  @override
  String get picturesNote =>
      'Nhà, bệnh viện và các địa điểm trên bản đồ. Phóng to để thấy nhà. Chỉ mình bạn thấy, trên điện thoại này.';
  @override
  String get picturesHiddenNote =>
      'Kiểu bản đồ bạn đang dùng có hình riêng, nên bộ hình chọn ở đây chưa hiện.';
  @override
  String get picturesBadges => 'Mặc định';
  @override
  String get picturesTown => 'Phố nhỏ';
  @override
  String get picturesOld => 'Phố cổ';
  @override
  String get picturesCats => 'Làng mèo';
  @override
  String get picturesNotASet =>
      'tệp này không phải bộ hình bản đồ của Find Me.';
  @override
  String get picturesOutside =>
      'bộ hình này gọi tới một địa chỉ bên ngoài, nên không dùng được.';
  @override
  String picturesMissing(String names) => 'bộ hình thiếu: $names.';
  @override
  String get picturesBadImage => 'hình trong tệp bị lỗi hoặc quá lớn.';

  @override
  String get characterTitle => 'Nhân vật';
  @override
  String get characterNote =>
      'Ai đứng trên bản đồ, thanh trên cùng và tiện ích màn hình chính. Chỉ mình bạn thấy, trên điện thoại này.';
  @override
  String get characterPhotoNote =>
      'Trên bản đồ là ảnh đại diện của bạn. Nhân vật vẫn hiện ở thanh trên cùng và tiện ích màn hình chính.';
  @override
  String get characterBuffalo => 'Nghé';
  @override
  String get characterDuckling => 'Vịt con';
  @override
  String get characterFox => 'Cáo';
  @override
  String get importPicture => 'Nhập hình';
  @override
  String get importSound => 'Nhập âm thanh';
  @override
  String get importBusy => 'Đang nhập…';
  @override
  String importTooBig(int mb) => 'tệp lớn hơn $mb MB.';
  @override
  String get importNotAPicture => 'tệp này không phải hình, hoặc hình bị lỗi.';
  @override
  String get importHugePicture =>
      'hình quá lớn. Thu nhỏ còn dưới 4000 điểm ảnh mỗi cạnh rồi thử lại.';
  @override
  String get importEmptyPicture => 'hình này trong suốt, không có gì để vẽ.';
  @override
  String get importUnreadable => 'không đọc được tệp này.';
  @override
  String get trailOwnNote =>
      'Hoặc dùng một hình nhỏ của bạn thay cho dấu chân. Viền của hình vẫn theo giờ trong ngày.';
  @override
  String get markersTitle => 'Hình đánh dấu';
  @override
  String get markersNote =>
      'Hình cho nơi bạn dừng lại, ghim mới và lời nhắn từ link. Chỉ mình bạn thấy, trên điện thoại này.';
  @override
  String get markerStop => 'Nơi dừng';
  @override
  String get markerPin => 'Ghim mới';
  @override
  String get markerNote => 'Lời nhắn';
  @override
  String markersOwn(int n) => '$n hình riêng';
  @override
  String get coloursTitle => 'Màu ứng dụng';
  @override
  String get coloursNote =>
      'Nhập một tệp màu. Màu làm chữ khó đọc sẽ không dùng được. Màu bản đồ nằm ở Kiểu bản đồ.';
  @override
  String get coloursNotColours =>
      'tệp này không phải màu ứng dụng của Find Me.';
  @override
  String coloursHardToRead(String words, String contrast) =>
      '$words sẽ khó đọc (tương phản $contrast, cần ít nhất 4.5).';
  @override
  String get wordsText => 'chữ';
  @override
  String get wordsSmall => 'chữ phụ';
  @override
  String get wordsPicked => 'chữ của mục đang chọn';
  @override
  String get wordsButton => 'chữ trên nút';
  @override
  String get wordsProblem => 'chữ báo lỗi';
  @override
  String get soundsTitle => 'Âm thanh';
  @override
  String get soundsNote =>
      'Khi bạn bè ở gần và khi có cuộc gọi. Chạm để nghe thử. Chế độ im lặng của điện thoại vẫn được giữ.';
  @override
  String get soundNearby => 'Bạn bè ở gần';
  @override
  String get soundCall => 'Cuộc gọi';
  @override
  String get soundDefault => 'Của điện thoại';
  @override
  String soundsOwn(int n) => '$n âm thanh riêng';
  @override
  String get soundNotASound => 'điện thoại này không phát được tệp này.';
  @override
  String get lookTitle => 'Toàn bộ giao diện';
  @override
  String get lookNote =>
      'Gói mọi thứ bạn đã chọn ở trên vào một tệp để chia sẻ, hoặc nhập tệp của người khác. Tệp có cả hình và âm thanh bạn đã nhập.';
  @override
  String get lookImport => 'Nhập giao diện';
  @override
  String get lookShare => 'Chia sẻ giao diện';
  @override
  String get lookMine => 'Giao diện của tôi';
  @override
  String lookUsed(String name) => 'Đang dùng $name.';
  @override
  String get lookShareFailed => 'Không tạo được tệp. Thử lại nhé.';
  @override
  String get lookNotALook =>
      'tệp này không phải giao diện Find Me, hoặc bị lỗi.';
  @override
  String get lookBadMap => 'phần bản đồ trong tệp này không dùng được.';
  @override
  String get lookReset => 'Đưa giao diện về mặc định';
  @override
  String get lookResetAsk =>
      'Đưa nhân vật, bản đồ, màu và âm thanh về mặc định? Những gì bạn đã nhập vẫn còn trong danh sách.';
  @override
  String get lookResetYes => 'Về mặc định';

  @override
  String nearbyTitle(String name) => '🐾 $name đang ở gần';
  @override
  String nearbyBody(String name, int metres) =>
      '$name cách bạn khoảng $metres m. Ra chào một câu nhé?';
  @override
  String get nearbyToggle => 'Báo khi ở gần';
  @override
  String get nearbyNeedsLive => 'Chỉ báo khi cả hai đang bật vị trí trực tiếp.';
  @override
  String get togetherButton => 'Đi cùng';
  @override
  String togetherLabel(String name) => 'Đánh dấu đang đi cùng $name';
  @override
  String togetherAsked(String name) =>
      'Đã báo $name. Nếu bạn ấy cũng bấm "Đi cùng" trong 30 phút, khoảnh khắc này sẽ được lưu.';
  @override
  String togetherKept(String name) => 'Thêm một lần đi chơi cùng $name! 🐾';
  @override
  String togetherCount(int n, String when) =>
      '🐾 $n lần đi cùng · gần nhất $when';
  @override
  String togetherAskFrom(String name) =>
      '$name nói hai bạn đang đi cùng. Bấm "Đi cùng" để lưu.';

  @override
  String get updateReady => 'Đã tải xong bản mới của Find Me.';
  @override
  String get updateRestart => 'Khởi động lại';

  // A trip's numbers
  @override
  String get tripSpeed => 'Tốc độ';
  @override
  String get tripDistance => 'Quãng đường';
  @override
  String get tripTime => 'Thời gian';
  @override
  String get tripAverage => 'Trung bình';
  @override
  String get tripTop => 'Cao nhất';
  @override
  String get tripNoPoints => 'Chuyến đi này chưa có điểm nào.';
  @override
  String tripDone(String km, String time, String average) =>
      'Xong chuyến đi: $km trong $time, trung bình $average';

  // Voice calls (features/calls)
  @override
  String get callButton => 'Gọi';
  @override
  String get callSomeone => 'Ai đó';
  @override
  String get callVoice => 'Cuộc gọi thoại';
  @override
  String get callIncoming => 'đang gọi cho bạn';
  @override
  String get callByLink =>
      'Gọi từ link chia sẻ. Họ không thấy địa chỉ mạng của bạn.';
  @override
  String get callAnswer => 'Nghe máy';
  @override
  String get callDecline => 'Từ chối';
  @override
  String get callHangUp => 'Kết thúc';
  @override
  String get callMute => 'Tắt micro';
  @override
  String get callUnmute => 'Bật micro';
  @override
  String get callSpeaker => 'Loa ngoài';
  @override
  String get callAsking => 'Đang chuẩn bị…';
  @override
  String get callCalling => 'Đang gọi…';
  @override
  String get callRinging => 'Đang đổ chuông…';
  @override
  String get callConnecting => 'Đang kết nối…';
  @override
  String get callMending => 'Mạng yếu, đang nối lại…';
  @override
  String get callHungUp => 'Cuộc gọi đã kết thúc';
  @override
  String get callDeclined => 'Họ chưa nghe máy được lúc này';
  @override
  String get callBusy => 'Họ đang có cuộc gọi khác';
  @override
  String get callNoAnswer => 'Không có ai nghe máy';
  @override
  String get callMissed => 'Cuộc gọi nhỡ';
  @override
  String get callElsewhere => 'Đã nghe trên máy khác của bạn';
  @override
  String get callNoPhone => 'Điện thoại của họ chưa nhận được cuộc gọi';
  @override
  String get callSlow => 'Gọi nhiều quá, thử lại sau năm phút nhé.';
  @override
  String get callOff => 'Hiện chưa gọi được';
  @override
  String get callGone => 'Cuộc gọi này đã kết thúc rồi';
  @override
  String get callOffline => 'Không có mạng';
  @override
  String get callNoMic =>
      'Find Me cần dùng micro để gọi. Hãy cho phép trong cài đặt của điện thoại rồi gọi lại nhé.';
  @override
  String get callFailed => 'Không kết nối được cuộc gọi';
  @override
  String get callLost => 'Mất kết nối';
  @override
  String get callLimit => 'Mỗi cuộc gọi dài tối đa 2 giờ';
  @override
  String get callBack => 'Về cuộc gọi';
  @override
  String get callMinimise => 'Thu nhỏ';
  @override
  String get callLinkStop => 'Tắt cuộc gọi từ link này';
  @override
  String get callLinkStopped => 'Link này không gọi được cho bạn nữa.';
  @override
  String get callsCheck => 'Gọi được cho tôi';
  @override
  String callFriend(String name) => 'Gọi $name';
  @override
  String callAnyone(String label) => 'Ai đó · “$label”';
  @override
  String callsOnFor(String label) => '"$label" gọi được cho bạn.';
  @override
  String callsOffFor(String label) => '"$label" không gọi được cho bạn nữa.';
  @override
  String storeLabel(String name) => 'Cửa hàng: $name';
  @override
  String get storeOpen => 'Mở';
  @override
  String get storeCantOpen => 'Chưa mở được trang này, thử lại sau chút nhé.';
  @override
  String get openInBrowser => 'Mở bằng trình duyệt';
  @override
  String get storeBack => 'Quay lại';
}
