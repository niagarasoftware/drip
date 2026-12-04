/// Shared geometry for the fertilizer site.
/// The booster/channel widgets AND the pipe painter use these numbers,
/// so the pipes always meet the drawings.

const double kFertShift = 30;   // fert widgets start this far below the tile top
const double kFertBodyH = 132;  // height of booster / channel widgets

const double kBoosterW = 70;
const double kChannelW = 70;
const double kRiserGap = 12;    // space after the channels for the return riser

// ---- widget-local y positions ----
const double kBoosterTop = 6;      // suction pipe enters the booster here
const double kBoosterBottom = 40;  // booster discharges here
const double kBoosterJogY = 46;    // discharge turns left here
const double kInjectFromY = 45;    // bottom of each channel's injector
const double kInjectJogY = 50;     // injection pipe turns left here
const double kFertLineY = 112;     // the fert line (mixing line)

// ---- widget-local x ----
const double kSideX = 8;           // vertical pipes run down the left edge