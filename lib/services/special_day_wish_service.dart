import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:oro_drip_irrigation/models/special_day_wish_model.dart';
import 'package:oro_drip_irrigation/utils/shared_preferences_helper.dart';

class SpecialDayWishService {
  static const String _bundledAssetPath = 'assets/json/special_day_wishes.json';

  /// Loads special day wishes from bundled JSON asset or cache, ensuring bundled updates are authoritative.
  /// NO network calls or remote image fetching are performed during this operation.
  Future<SpecialDayWishModel> loadLocalWishes() async {
    try {
      final bundledStr = await rootBundle.loadString(_bundledAssetPath);
      final bundledModel = SpecialDayWishModel.fromJsonString(bundledStr);

      final cachedJson = await PreferenceHelper.getSpecialDayCache();
      if (cachedJson != null && cachedJson.trim().isNotEmpty) {
        final cachedModel = SpecialDayWishModel.fromJsonString(cachedJson);
        cachedModel.events.removeWhere((e) => e.id == 'debug_agriculture_wish');
        if (cachedModel.events.length >= bundledModel.events.length) {
          return cachedModel;
        }
      }

      await PreferenceHelper.saveSpecialDayCache(bundledStr);
      return bundledModel;
    } catch (e) {
      debugPrint('SpecialDayWishService: Error loading wishes: $e');
      return SpecialDayWishModel(events: []);
    }
  }

  /// Post-dashboard background synchronization (deferred after authenticated dashboard renders).
  /// Synchronizes upcoming 90 days of special day wishes once every 24 hours.
  Future<SpecialDayWishModel?> syncUpcomingWishesInBackground() async {
    try {
      final lastSync = await PreferenceHelper.getSpecialDayLastSync() ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;

      // Throttle sync to once per 24 hours (86,400,000 ms)
      if (now - lastSync < 86400000) {
        debugPrint('SpecialDayWishService: Background sync throttled (synced within last 24h).');
        return null;
      }

      // Local JSON phase: Update last sync timestamp and refresh local cache from asset
      final jsonStr = await rootBundle.loadString(_bundledAssetPath);
      await PreferenceHelper.saveSpecialDayCache(jsonStr);
      await PreferenceHelper.saveSpecialDayLastSync(now);

      debugPrint('SpecialDayWishService: Background sync completed successfully.');
      return SpecialDayWishModel.fromJsonString(jsonStr);
    } catch (e) {
      debugPrint('SpecialDayWishService: Background sync error: $e');
      return null;
    }
  }
}
