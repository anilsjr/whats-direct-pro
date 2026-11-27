import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../main.dart';

/// Notifies Workspace and Dashboard widgets when local data changes.
final workspaceTick = ValueNotifier<int>(0);

class MessageTemplate {
  const MessageTemplate({
    required this.id,
    required this.title,
    required this.body,
    this.category = 'general',
  });

  final String id;
  final String title;
  final String body;
  final String category;

  bool get isPersonalized =>
      body.contains('{name}') ||
      body.contains('{date}') ||
      body.contains('{time}');

  /// Replaces supported placeholders with contact/time values.
  String apply({String name = '', DateTime? now}) {
    final dt = now ?? DateTime.now();
    final dateStr =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final amPm = dt.hour >= 12 ? 'PM' : 'AM';
    final timeStr = '$hour:${dt.minute.toString().padLeft(2, '0')} $amPm';
    final resolvedName = name.trim().isEmpty ? 'there' : name.trim();
    return body
        .replaceAll('{name}', resolvedName)
        .replaceAll('{date}', dateStr)
        .replaceAll('{time}', timeStr);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'category': category,
  };

  factory MessageTemplate.fromJson(Map<String, dynamic> json) =>
      MessageTemplate(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        category: json['category'] as String? ?? 'general',
      );
}

class FollowUpReminder {
  const FollowUpReminder({
    required this.id,
    required this.notificationId,
    required this.digits,
    required this.isoCode,
    required this.scheduledAtMs,
    this.name = '',
    this.message = '',
    this.completed = false,
  });

  final String id;
  final int notificationId;
  final String name;
  final String digits;
  final String isoCode;
  final String message;
  final int scheduledAtMs;
  final bool completed;

  DateTime get scheduledAt =>
      DateTime.fromMillisecondsSinceEpoch(scheduledAtMs);

  bool get isDue => !completed && scheduledAt.isBefore(DateTime.now());
  bool get isUpcoming => !completed && !isDue;

  FollowUpReminder copyWith({
    String? name,
    String? digits,
    String? isoCode,
    String? message,
    int? scheduledAtMs,
    bool? completed,
  }) => FollowUpReminder(
    id: id,
    notificationId: notificationId,
    name: name ?? this.name,
    digits: digits ?? this.digits,
    isoCode: isoCode ?? this.isoCode,
    message: message ?? this.message,
    scheduledAtMs: scheduledAtMs ?? this.scheduledAtMs,
    completed: completed ?? this.completed,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'notificationId': notificationId,
    'name': name,
    'digits': digits,
    'isoCode': isoCode,
    'message': message,
    'scheduledAtMs': scheduledAtMs,
    'completed': completed,
  };

  factory FollowUpReminder.fromJson(Map<String, dynamic> json) =>
      FollowUpReminder(
        id: json['id'] as String? ?? '',
        notificationId: json['notificationId'] as int? ?? 2000,
        name: json['name'] as String? ?? '',
        digits: json['digits'] as String? ?? '',
        isoCode: json['isoCode'] as String? ?? 'IN',
        message: json['message'] as String? ?? '',
        scheduledAtMs: json['scheduledAtMs'] as int? ?? 0,
        completed: json['completed'] as bool? ?? false,
      );
}

class BulkContact {
  const BulkContact({
    required this.id,
    required this.digits,
    required this.isoCode,
    this.name = '',
    this.selected = true,
  });

  final String id;
  final String name;
  final String digits;
  final String isoCode;
  final bool selected;

  String get displayName => name.trim().isEmpty ? '+$digits' : name.trim();

  String get initials {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '#';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  BulkContact copyWith({bool? selected, String? name}) => BulkContact(
    id: id,
    name: name ?? this.name,
    digits: digits,
    isoCode: isoCode,
    selected: selected ?? this.selected,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'digits': digits,
    'isoCode': isoCode,
    'selected': selected,
  };

  factory BulkContact.fromJson(Map<String, dynamic> json) => BulkContact(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    digits: json['digits'] as String? ?? '',
    isoCode: json['isoCode'] as String? ?? 'IN',
    selected: json['selected'] as bool? ?? true,
  );
}

class ActivitySummary {
  const ActivitySummary({
    required this.totalSent,
    required this.bulkSent,
    required this.uniqueContacts,
    required this.dailyCounts,
  });

  final int totalSent;
  final int bulkSent;
  final int uniqueContacts;
  final Map<String, int> dailyCounts;
}

class WorkspaceStore {
  static const _templatesKey = 'workspace_templates_v1';
  static const _remindersKey = 'workspace_reminders_v1';
  static const _bulkContactsKey = 'workspace_bulk_contacts_v1';
  static const _activityKey = 'workspace_activity_v1';

  static const List<MessageTemplate> _defaultTemplates = [
    MessageTemplate(
      id: 'tpl_meeting',
      title: 'Meeting Reminder',
      body:
          'Hi {name}, this is a friendly reminder about our meeting on {date} at {time}. Please let me know if you need to reschedule.',
      category: 'meeting',
    ),
    MessageTemplate(
      id: 'tpl_payment',
      title: 'Payment Reminder',
      body:
          'Hi {name}, just a quick reminder regarding the pending payment due on {date}. Please share an update when convenient.',
      category: 'payment',
    ),
    MessageTemplate(
      id: 'tpl_thanks',
      title: 'Thank You Note',
      body:
          'Hi {name}, thank you so much for your time today! It was a pleasure connecting with you.',
      category: 'thanks',
    ),
    MessageTemplate(
      id: 'tpl_offer',
      title: 'New Offer',
      body:
          'Hi {name}, we have a special update for you! Reply here if you would like more details.',
      category: 'offer',
    ),
    MessageTemplate(
      id: 'tpl_followup',
      title: 'Follow Up',
      body:
          'Hi {name}, I wanted to follow up and check if you had a chance to review my last message.',
      category: 'followup',
    ),
  ];

  // ---------------- Templates ----------------

  static List<MessageTemplate> getTemplates() {
    final raw = prefs.getString(_templatesKey);
    if (raw == null) {
      saveTemplates(_defaultTemplates, notify: false);
      return List.of(_defaultTemplates);
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => MessageTemplate.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return List.of(_defaultTemplates);
    }
  }

  static Future<bool> saveTemplates(
    List<MessageTemplate> items, {
    bool notify = true,
  }) async {
    final ok = await persist(
      prefs.setString(
        _templatesKey,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      ),
    );
    if (ok && notify) workspaceTick.value++;
    return ok;
  }

  // ---------------- Reminders ----------------

  static List<FollowUpReminder> getReminders() {
    final raw = prefs.getString(_remindersKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final items = list
          .map((e) => FollowUpReminder.fromJson(e as Map<String, dynamic>))
          .toList();
      items.sort((a, b) => a.scheduledAtMs.compareTo(b.scheduledAtMs));
      return items;
    } catch (_) {
      return [];
    }
  }

  static Future<bool> saveReminders(List<FollowUpReminder> items) async {
    final ok = await persist(
      prefs.setString(
        _remindersKey,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      ),
    );
    if (ok) workspaceTick.value++;
    return ok;
  }

  static int nextNotificationId() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return 2000 + (now % 1000000);
  }

  // ---------------- Bulk Contacts ----------------

  static List<BulkContact> getBulkContacts() {
    final raw = prefs.getString(_bulkContactsKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => BulkContact.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> saveBulkContacts(List<BulkContact> items) async {
    final ok = await persist(
      prefs.setString(
        _bulkContactsKey,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      ),
    );
    if (ok) workspaceTick.value++;
    return ok;
  }

  // ---------------- Activity / Dashboard ----------------

  static String _dayKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  static ActivitySummary getActivity() {
    final raw = prefs.getString(_activityKey);
    if (raw == null) {
      return const ActivitySummary(
        totalSent: 0,
        bulkSent: 0,
        uniqueContacts: 0,
        dailyCounts: {},
      );
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final contacts = (map['contacts'] as List<dynamic>? ?? []).cast<String>();
      final dailyRaw = map['daily'] as Map<String, dynamic>? ?? {};
      final daily = dailyRaw.map((k, v) => MapEntry(k, (v as num).toInt()));
      return ActivitySummary(
        totalSent: (map['totalSent'] as num?)?.toInt() ?? 0,
        bulkSent: (map['bulkSent'] as num?)?.toInt() ?? 0,
        uniqueContacts: contacts.length,
        dailyCounts: daily,
      );
    } catch (_) {
      return const ActivitySummary(
        totalSent: 0,
        bulkSent: 0,
        uniqueContacts: 0,
        dailyCounts: {},
      );
    }
  }

  static Future<void> recordSend(String digits, {bool isBulk = false}) async {
    Map<String, dynamic> map = {};
    final raw = prefs.getString(_activityKey);
    if (raw != null) {
      try {
        map = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    final totalSent = ((map['totalSent'] as num?)?.toInt() ?? 0) + 1;
    final bulkSent =
        ((map['bulkSent'] as num?)?.toInt() ?? 0) + (isBulk ? 1 : 0);
    final contacts = (map['contacts'] as List<dynamic>? ?? [])
        .cast<String>()
        .toSet()
      ..add(digits);
    final daily = (map['daily'] as Map<String, dynamic>? ?? {}).map(
      (k, v) => MapEntry(k, (v as num).toInt()),
    );
    final today = _dayKey(DateTime.now());
    daily[today] = (daily[today] ?? 0) + 1;

    await persist(
      prefs.setString(
        _activityKey,
        jsonEncode({
          'totalSent': totalSent,
          'bulkSent': bulkSent,
          'contacts': contacts.toList(),
          'daily': daily,
        }),
      ),
    );
    workspaceTick.value++;
  }
}
