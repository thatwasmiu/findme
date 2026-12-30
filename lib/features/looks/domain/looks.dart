import 'package:flutter/foundation.dart';

/// Who stands on the map, in the top bar and on the home screen widget. Drawn by `tool/furr/characters.py`. People can
/// also import one of their own (looks/data/own_picture.dart).
///
/// The names are saved on the phone: never rename one, only add.
enum Character {
  /// Ferr. Saved on phones and in look files as `furr`, his old name: never rename it.
  furr('assets/images/furr_tiger.webp'),
  buffalo('assets/images/characters/buffalo.webp'),
  duckling('assets/images/characters/duckling.webp'),
  fox('assets/images/characters/fox.webp');

  Character(this.asset);

  final String asset;
}

/// What Ferr wears. Each one is a finished picture, drawn over his own by `tool/furr/outfits.py`, so they fit nobody
/// else.
///
/// The names are saved on the phone: never rename one, only add.
enum FurrOutfit {
  plain('assets/images/furr_tiger.webp'),
  nonLa('assets/images/furr/non_la.webp'),
  raincoat('assets/images/furr/raincoat.webp'),
  rider('assets/images/furr/rider.webp'),
  king('assets/images/furr/king.webp'),
  tet('assets/images/furr/tet.webp');

  FurrOutfit(this.asset);

  final String asset;
}

/// How your own trail is drawn. Friends' trails are always [paws], and the colours are the time of day in every style.
///
/// The names are saved on the phone: never rename one, only add.
enum TrailStyle { paws, shoes, arrows, stars, flowers, line }

/// The markers on the map that can have a picture of your own: where you stayed (🐾), where a new pin will go (📍) and
/// where someone who wrote on your link was (💬).
///
/// The names are saved on the phone: never rename one, only add.
enum MarkerSpot { stop, pin, note }

/// Something imported and picked: its id, and where its file is on this phone.
typedef Imported = ({String id, String path});

/// Everything picked in 👤 that is drawn from a picture. What is imported comes before the app's own pick, which stays
/// as it was for when the imported one is deleted.
@immutable
class Looks {
  const Looks({
    this.character = Character.furr,
    this.ownCharacter,
    this.outfit = FurrOutfit.plain,
    this.trail = TrailStyle.paws,
    this.ownPrint,
    this.markers = const {},
  });

  final Character character;
  final Imported? ownCharacter;
  final FurrOutfit outfit;
  final TrailStyle trail;

  /// A picture in place of the prints of [trail].
  final Imported? ownPrint;

  /// The markers with a picture of your own; the others are the app's.
  final Map<MarkerSpot, Imported> markers;

  /// Ferr is on the map, so his outfit shows.
  bool get isFurr => ownCharacter == null && character == Character.furr;

  /// The app's own picture of who is picked; also shown should [ownCharacter]'s file be gone.
  String get asset =>
      character == Character.furr ? outfit.asset : character.asset;

  Looks copyWith({
    Character? character,
    Imported? Function()? ownCharacter,
    FurrOutfit? outfit,
    TrailStyle? trail,
    Imported? Function()? ownPrint,
    Map<MarkerSpot, Imported>? markers,
  }) => Looks(
    character: character ?? this.character,
    ownCharacter: ownCharacter == null ? this.ownCharacter : ownCharacter(),
    outfit: outfit ?? this.outfit,
    trail: trail ?? this.trail,
    ownPrint: ownPrint == null ? this.ownPrint : ownPrint(),
    markers: markers ?? this.markers,
  );

  @override
  bool operator ==(Object other) =>
      other is Looks &&
      other.character == character &&
      other.ownCharacter == ownCharacter &&
      other.outfit == outfit &&
      other.trail == trail &&
      other.ownPrint == ownPrint &&
      mapEquals(other.markers, markers);

  @override
  int get hashCode => Object.hash(
    character,
    ownCharacter,
    outfit,
    trail,
    ownPrint,
    Object.hashAllUnordered(markers.values),
  );
}

const plainLooks = Looks();
