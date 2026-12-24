import 'dart:math';

const double kSkyMinCardWidth = 220;

/// SKY: the width of a computer's card or tile in a list [available] wide: as many columns of at least
/// [kSkyMinCardWidth] as fit, sharing the whole width (upstream: always 220, the rest stays empty).
/// Every card is followed by [space], the last one on a row too: DynamicGridView counts it when it wraps,
/// and the scrollbar is there (the list view leaves the same margin).
double skyCardWidth(double available, double space) {
  final columns = max(1, (available / (kSkyMinCardWidth + space)).floor());
  return max(
      kSkyMinCardWidth, (available / columns).floorToDouble() - space);
}
