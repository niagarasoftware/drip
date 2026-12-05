import 'dart:convert';

class SpecialDayWishModel {
  final List<SpecialDayEvent> events;

  SpecialDayWishModel({required this.events});

  factory SpecialDayWishModel.fromJson(Map<String, dynamic> json) {
    return SpecialDayWishModel(
      events: json['events'] != null && json['events'] is List
          ? (json['events'] as List)
              .map((e) => SpecialDayEvent.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : [],
    );
  }

  Map<String, dynamic> toJson() => {
        'events': events.map((e) => e.toJson()).toList(),
      };

  static SpecialDayWishModel fromJsonString(String jsonStr) {
    return SpecialDayWishModel.fromJson(json.decode(jsonStr));
  }

  String toJsonString() => json.encode(toJson());
}

class SpecialDayEvent {
  final String id;
  final String title;
  final String message;
  final String? startDate; // 'MM-dd' or 'yyyy-MM-dd'
  final String? endDate; // 'MM-dd' or 'yyyy-MM-dd'
  final int priority;
  final String artworkType;
  final String? themeColor;
  final bool splashVisible;
  final bool dashboardVisible;
  final List<String>? targetFlavors;
  final List<String>? targetRoles;
  final Map<String, String>? localizedTitles;
  final Map<String, String>? localizedMessages;

  SpecialDayEvent({
    required this.id,
    required this.title,
    required this.message,
    this.startDate,
    this.endDate,
    this.priority = 1,
    required this.artworkType,
    this.themeColor,
    this.splashVisible = true,
    this.dashboardVisible = true,
    this.targetFlavors,
    this.targetRoles,
    this.localizedTitles,
    this.localizedMessages,
  });

  factory SpecialDayEvent.fromJson(Map<String, dynamic> json) {
    return SpecialDayEvent(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      startDate: json['startDate']?.toString() ?? json['date']?.toString(),
      endDate: json['endDate']?.toString() ?? json['startDate']?.toString() ?? json['date']?.toString(),
      priority: (json['priority'] as num?)?.toInt() ?? 1,
      artworkType: json['artworkType']?.toString() ?? 'seedling_sun',
      themeColor: json['themeColor']?.toString(),
      splashVisible: json['splashVisible'] ?? true,
      dashboardVisible: json['dashboardVisible'] ?? true,
      targetFlavors: (json['targetFlavors'] as List?)?.map((e) => e.toString()).toList(),
      targetRoles: (json['targetRoles'] as List?)?.map((e) => e.toString()).toList(),
      localizedTitles: (json['localizedTitles'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())),
      localizedMessages: (json['localizedMessages'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'message': message,
        'startDate': startDate,
        'endDate': endDate,
        'priority': priority,
        'artworkType': artworkType,
        'themeColor': themeColor,
        'splashVisible': splashVisible,
        'dashboardVisible': dashboardVisible,
        'targetFlavors': targetFlavors,
        'targetRoles': targetRoles,
        'localizedTitles': localizedTitles,
        'localizedMessages': localizedMessages,
      };

  /// Retrieves localized title if available, otherwise falls back to default title
  String getTitle([String? languageCode]) {
    if (languageCode != null && localizedTitles != null && localizedTitles!.containsKey(languageCode)) {
      return localizedTitles![languageCode]!;
    }
    return title;
  }

  /// Retrieves localized message if available, otherwise falls back to default message
  String getMessage([String? languageCode]) {
    if (languageCode != null && localizedMessages != null && localizedMessages!.containsKey(languageCode)) {
      return localizedMessages![languageCode]!;
    }
    return message;
  }
}
