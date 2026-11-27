import 'package:flutter/material.dart';
import '../main.dart';
import '../utils/app_utils.dart';
import '../utils/workspace_store.dart';
import 'schedule_reminder.dart';

class ReminderManagerScreen extends StatefulWidget {
  const ReminderManagerScreen({super.key});

  @override
  State<ReminderManagerScreen> createState() => _ReminderManagerScreenState();
}

class _ReminderManagerScreenState extends State<ReminderManagerScreen> {
  late List<FollowUpReminder> _reminders = WorkspaceStore.getReminders();
  int _filter = 0; // 0 = All, 1 = Upcoming, 2 = Due, 3 = Completed

  void _reload() {
    setState(() => _reminders = WorkspaceStore.getReminders());
  }

  List<FollowUpReminder> get _filtered {
    return switch (_filter) {
      1 => _reminders.where((r) => r.isUpcoming).toList(),
      2 => _reminders.where((r) => r.isDue).toList(),
      3 => _reminders.where((r) => r.completed).toList(),
      _ => _reminders,
    };
  }

  Future<void> _sendNow(FollowUpReminder reminder) async {
    final opened = await openChat(reminder.digits, reminder.message);
    if (!opened) {
      if (mounted) notice(context, 'errLaunch');
      return;
    }
    await WorkspaceStore.recordSend(reminder.digits);
    await localNotification.cancelFollowUp(reminder.notificationId);
    final next = _reminders
        .map((r) => r.id == reminder.id ? r.copyWith(completed: true) : r)
        .toList();
    await WorkspaceStore.saveReminders(next);
    if (mounted) setState(() => _reminders = next);
  }

  Future<void> _toggleCompleted(FollowUpReminder reminder) async {
    if (!reminder.completed) {
      await localNotification.cancelFollowUp(reminder.notificationId);
    }
    final next = _reminders
        .map(
          (r) => r.id == reminder.id ? r.copyWith(completed: !r.completed) : r,
        )
        .toList();
    await WorkspaceStore.saveReminders(next);
    if (mounted) setState(() => _reminders = next);
  }

  Future<void> _deleteReminder(FollowUpReminder reminder) async {
    await localNotification.cancelFollowUp(reminder.notificationId);
    final next = _reminders.where((r) => r.id != reminder.id).toList();
    await WorkspaceStore.saveReminders(next);
    if (mounted) setState(() => _reminders = next);
  }

  String _formatDateTime(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${months[dt.month - 1]} ${dt.day} · $hour:$min $period';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final items = _filtered;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Reminder Manager',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Row(
                    children: [
                      for (final entry in const [
                        (0, 'All'),
                        (1, 'Upcoming'),
                        (2, 'Due'),
                        (3, 'Completed'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(entry.$2),
                            selected: _filter == entry.$1,
                            onSelected: (_) =>
                                setState(() => _filter = entry.$1),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  size: 44,
                                  color: colors.onSurfaceVariant,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No reminders here',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Schedule follow-ups so you never miss an important message.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          itemCount: items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final r = items[index];
                            final statusLabel = r.completed
                                ? 'Completed'
                                : (r.isDue ? 'Due' : 'Upcoming');
                            final statusBg = r.completed
                                ? colors.surfaceContainerHighest
                                : (r.isDue
                                      ? colors.error.withValues(alpha: 0.12)
                                      : colors.primaryContainer);
                            final statusFg = r.completed
                                ? colors.onSurfaceVariant
                                : (r.isDue
                                      ? colors.error
                                      : colors.onPrimaryContainer);

                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                r.name.isNotEmpty
                                                    ? r.name
                                                    : '+${r.digits}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              if (r.name.isNotEmpty)
                                                Text(
                                                  '+${r.digits}',
                                                  style: TextStyle(
                                                    color:
                                                        colors.onSurfaceVariant,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: statusBg,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            statusLabel,
                                            style: TextStyle(
                                              color: statusFg,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        PopupMenuButton<String>(
                                          icon: Icon(
                                            Icons.more_vert_rounded,
                                            size: 20,
                                            color: colors.onSurfaceVariant,
                                          ),
                                          onSelected: (action) async {
                                            if (action == 'edit') {
                                              final updated =
                                                  await Navigator.of(
                                                    context,
                                                  ).push<bool>(
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          ScheduleReminderScreen(
                                                            existing: r,
                                                          ),
                                                    ),
                                                  );
                                              if (updated == true) _reload();
                                            } else if (action == 'toggle') {
                                              await _toggleCompleted(r);
                                            } else if (action == 'delete') {
                                              await _deleteReminder(r);
                                            }
                                          },
                                          itemBuilder: (_) => [
                                            const PopupMenuItem(
                                              value: 'edit',
                                              child: Text('Reschedule'),
                                            ),
                                            PopupMenuItem(
                                              value: 'toggle',
                                              child: Text(
                                                r.completed
                                                    ? 'Mark Pending'
                                                    : 'Mark Done',
                                              ),
                                            ),
                                            const PopupMenuItem(
                                              value: 'delete',
                                              child: Text('Delete'),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (r.message.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        r.message,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: colors.onSurfaceVariant,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.schedule_rounded,
                                          size: 15,
                                          color: colors.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          _formatDateTime(r.scheduledAt),
                                          style: TextStyle(
                                            color: colors.onSurfaceVariant,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const Spacer(),
                                        FilledButton.tonalIcon(
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 34),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          onPressed: () => _sendNow(r),
                                          icon: const Icon(
                                            Icons.send_rounded,
                                            size: 15,
                                          ),
                                          label: const Text(
                                            'Send Now',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: FilledButton.icon(
                    onPressed: () async {
                      final added = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => const ScheduleReminderScreen(),
                        ),
                      );
                      if (added == true) _reload();
                    },
                    icon: const Icon(Icons.add_alarm_rounded),
                    label: const Text('Schedule Reminder'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
