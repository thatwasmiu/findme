/// What Furr wears. Each one is a finished picture, drawn over his own by `tool/furr/outfits.py`.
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

typedef Looks = ({FurrOutfit outfit, TrailStyle trail});

const Looks plainLooks = (outfit: FurrOutfit.plain, trail: TrailStyle.paws);
