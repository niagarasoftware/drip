/// Maps your model status codes to on/off/fault.
/// TODO: check every code against your controller's real values.
class FlowStatus {
  // Pump: 1 = ON (same as your tank widget uses)
  static bool pumpOn(dynamic p) => p.status == 1;
  static bool pumpFault(dynamic p) => p.status == 3; // TODO: your trip/fault code

  // Filter site
  static bool filterPasses(dynamic s) => true;   // TODO: false when the site is off
  static bool filterDpFault(dynamic s) => false; // TODO: high differential pressure

  // Fertilizer channel: 1 = ON
  static bool channelOn(dynamic c) => c.status == 1;

  // Valve / main valve: 1 = open
  static bool valveOpen(dynamic v) => v.status == 1;

  // Filter: 1 = backwash (from your FilterWidget). TODO: confirm a fault code.
  static bool filterBackwash(dynamic f) => f.status == 1;
  static bool filterFault(dynamic f) => false;

  /// ΔP (in - out) above this = filters are dirty, backwash needed.
  static const double dpLimit = 0.5; // bar

}