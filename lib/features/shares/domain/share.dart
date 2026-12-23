import 'package:freezed_annotation/freezed_annotation.dart';

part 'share.freezed.dart';
part 'share.g.dart';

/// A share link as the owner sees it (the id IS the secret in the URL). `trips`: the trips it shows.
@freezed
abstract class Share with _$Share {
  const factory Share({
    required String id,
    required String label,
    required String createdAt,
    required String expiresAt,
    @Default(<String>[]) List<String> trips,

    /// "Ảnh chia sẻ": anyone holding the link sees the photos switched to "Chia sẻ".
    @Default(false) bool pins,

    /// Anyone holding the link can open the bag.
    @Default(false) bool bag,

    /// "Nhận lời nhắn": anyone holding the link can send you a note (a push, never stored), and you can reply live
    /// while their page is open (travel-heatmap chapter 31).
    @Default(false) bool notes,
  }) = _Share;
  const Share._();

  factory Share.fromJson(Map<String, dynamic> json) => _$ShareFromJson(json);

  bool expiredAt(DateTime now) => !DateTime.parse(expiresAt).isAfter(now);
}
