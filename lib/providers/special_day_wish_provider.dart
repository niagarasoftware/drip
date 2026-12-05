import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:oro_drip_irrigation/flavors.dart';
import 'package:oro_drip_irrigation/models/special_day_wish_model.dart';
import 'package:oro_drip_irrigation/services/special_day_wish_service.dart';
import 'package:oro_drip_irrigation/utils/shared_preferences_helper.dart';

class SpecialDayWishProvider extends ChangeNotifier {
  final SpecialDayWishService _service = SpecialDayWishService();

  SpecialDayWishModel? _wishModel;
  SpecialDayEvent? _currentSplashEvent;
  SpecialDayEvent? _currentDashboardEvent;

  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;
  SpecialDayEvent? get currentSplashEvent => _currentSplashEvent;
  SpecialDayEvent? get currentDashboardEvent => _currentDashboardEvent;
  List<SpecialDayEvent> get allEvents => _wishModel?.events ?? [];

  /// Evaluates special day events for Today using local cache/asset only (Strict 0ms network latency).
  Future<void> initializeForToday({
    int userId = 0,
    String? userRole,
    String? languageCode,
  }) async {
    try {
      _wishModel = await _service.loadLocalWishes();
      await _evaluateTodayEvents(userId: userId, userRole: userRole);
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('SpecialDayWishProvider: Evaluation error: $e');
      _isInitialized = true;
      notifyListeners();
    }
  }

  /// Evaluates today's date against event date ranges, role, flavor, and dismissal preferences.
  Future<void> _evaluateTodayEvents({
    required int userId,
    String? userRole,
  }) async {
    if (_wishModel == null || _wishModel!.events.isEmpty) {
      _currentSplashEvent = null;
      _currentDashboardEvent = null;
      return;
    }

    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final todayMMdd = DateFormat('MM-dd').format(now);
    final currentFlavor = F.appFlavor?.name ?? 'oroProduction';

    final eligibleSplashEvents = <SpecialDayEvent>[];
    final eligibleDashboardEvents = <SpecialDayEvent>[];

    for (final event in _wishModel!.events) {
      // Flavor filtering
      if (event.targetFlavors != null && event.targetFlavors!.isNotEmpty) {
        final matchesFlavor = event.targetFlavors!.any((f) => currentFlavor.toLowerCase().contains(f.toLowerCase()));
        if (!matchesFlavor) continue;
      }

      // Role filtering
      if (userRole != null && event.targetRoles != null && event.targetRoles!.isNotEmpty) {
        final matchesRole = event.targetRoles!.any((r) => userRole.toLowerCase().contains(r.toLowerCase()));
        if (!matchesRole) continue;
      }

      // Inclusive date matching
      final start = event.startDate ?? '';
      final end = event.endDate ?? start;

      bool matchesDate = false;
      if (start.length == 5) {
        // Recurring 'MM-dd' format
        if (start == end) {
          matchesDate = (todayMMdd == start);
        } else {
          matchesDate = (todayMMdd.compareTo(start) >= 0 && todayMMdd.compareTo(end) <= 0);
        }
      } else if (start.length == 10) {
        // Specific year 'yyyy-MM-dd' format
        if (start == end) {
          matchesDate = (todayStr == start);
        } else {
          matchesDate = (todayStr.compareTo(start) >= 0 && todayStr.compareTo(end) <= 0);
        }
      }

      if (matchesDate) {
        if (event.splashVisible) {
          eligibleSplashEvents.add(event);
        }
        if (event.dashboardVisible) {
          eligibleDashboardEvents.add(event);
        }
      }
    }

    // Evaluate highest priority splash event
    if (eligibleSplashEvents.isNotEmpty) {
      eligibleSplashEvents.sort((a, b) => b.priority.compareTo(a.priority));
      _currentSplashEvent = eligibleSplashEvents.first;
    } else {
      _currentSplashEvent = null;
    }

    // Evaluate highest priority non-dismissed dashboard event
    if (eligibleDashboardEvents.isNotEmpty) {
      eligibleDashboardEvents.sort((a, b) => b.priority.compareTo(a.priority));

      SpecialDayEvent? selectedDashboardEvent;
      for (final event in eligibleDashboardEvents) {
        final isDismissed = await PreferenceHelper.isSpecialDayDismissed(
          userId,
          currentFlavor,
          event.id,
          todayStr,
        );
        if (!isDismissed) {
          selectedDashboardEvent = event;
          break;
        }
      }
      _currentDashboardEvent = selectedDashboardEvent;
    } else {
      _currentDashboardEvent = null;
    }
  }

  /// Dismisses dashboard banner for the current event and stores key in SharedPreferences.
  Future<void> dismissDashboardEvent(int userId) async {
    if (_currentDashboardEvent == null) return;
    final eventToDismiss = _currentDashboardEvent!;

    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final currentFlavor = F.appFlavor?.name ?? 'oroProduction';

    await PreferenceHelper.saveSpecialDayDismissal(
      userId,
      currentFlavor,
      eventToDismiss.id,
      todayStr,
    );

    // Re-evaluate to display next eligible event if multiple events exist today
    await _evaluateTodayEvents(userId: userId);
    notifyListeners();
  }

  /// Triggers post-dashboard 90-day background sync (non-blocking).
  Future<void> triggerBackgroundSync() async {
    try {
      final updatedModel = await _service.syncUpcomingWishesInBackground();
      if (updatedModel != null && updatedModel.events.isNotEmpty) {
        _wishModel = updatedModel;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('SpecialDayWishProvider: Background sync notification error: $e');
    }
  }
}
