import 'package:flutter/material.dart';
import '../main.dart';
import '../utils/app_utils.dart';
import '../utils/workspace_store.dart';
import 'bulk_messaging.dart';
import 'reminder_manager.dart';
import 'schedule_reminder.dart';
import 'settings.dart';
import 'template_manager.dart';

class ToolScreen extends StatelessWidget {
  const ToolScreen({super.key});

  void navigate(BuildContext context, int index) {
    if (index == 0) {
      Navigator.of(context).pop();
    } else if (index == 2) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppTopBar(
        title: 'Message Direct',
        isDark: theme.value == ThemeMode.dark,
        onLanguage: () => chooseLanguage(context),
        onTheme: () => chooseTheme(context, theme.value != ThemeMode.dark),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ValueListenableBuilder<int>(
              valueListenable: workspaceTick,
              builder: (context, _, _) {
                final activity = WorkspaceStore.getActivity();
                final templates = WorkspaceStore.getTemplates();
                final remindersList = WorkspaceStore.getReminders();
                final activeReminders = remindersList
                    .where((r) => !r.completed)
                    .length;
                final dueReminders = remindersList
                    .where((r) => r.isDue)
                    .length;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: [
                    _DashboardCard(
                      totalSent: activity.totalSent,
                      uniqueContacts: activity.uniqueContacts,
                      activeReminders: activeReminders,
                      dueReminders: dueReminders,
                      templatesCount: templates.length,
                      dailyCounts: activity.dailyCounts,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Workspace',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Manage your messaging and follow-ups.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ToolCard(
                      icon: Icons.send_outlined,
                      title: 'Bulk Messaging',
                      description:
                          'Send personalized messages to multiple contacts.',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const BulkMessagingScreen(),
                        ),
                      ),
                    ),
                    _ToolCard(
                      icon: Icons.calendar_month_outlined,
                      title: 'Schedule Reminder',
                      description:
                          'Set follow-ups so you never miss a message.',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ScheduleReminderScreen(),
                        ),
                      ),
                    ),
                    _ToolCard(
                      icon: Icons.access_time,
                      title: 'Reminder Manager',
                      description: 'View, filter, and manage all reminders.',
                      badge: activeReminders > 0 ? '$activeReminders' : null,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ReminderManagerScreen(),
                        ),
                      ),
                    ),
                    _ToolCard(
                      icon: Icons.edit_outlined,
                      title: 'Template Manager',
                      description:
                          'Create and organize reusable message templates.',
                      badge: '${templates.length}',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const TemplateManagerScreen(),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavBar(
        selectedIndex: 1,
        onDestinationSelected: (index) => navigate(context, index),
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.totalSent,
    required this.uniqueContacts,
    required this.activeReminders,
    required this.dueReminders,
    required this.templatesCount,
    required this.dailyCounts,
  });

  final int totalSent;
  final int uniqueContacts;
  final int activeReminders;
  final int dueReminders;
  final int templatesCount;
  final Map<String, int> dailyCounts;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final days = List.generate(7, (i) {
      final dt = now.subtract(Duration(days: 6 - i));
      final key =
          '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return (labels[dt.weekday - 1], dailyCounts[key] ?? 0);
    });
    final maxCount = days.fold<int>(1, (m, d) => d.$2 > m ? d.$2 : m);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Activity Overview',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'LOCAL ONLY',
                    style: TextStyle(
                      color: colors.onPrimaryContainer,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    icon: Icons.send_rounded,
                    label: 'Messages Sent',
                    value: '$totalSent',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricTile(
                    icon: Icons.people_outline_rounded,
                    label: 'Unique Contacts',
                    value: '$uniqueContacts',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    icon: Icons.alarm_rounded,
                    label: dueReminders > 0
                        ? 'Reminders ($dueReminders due)'
                        : 'Active Reminders',
                    value: '$activeReminders',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricTile(
                    icon: Icons.description_outlined,
                    label: 'Saved Templates',
                    value: '$templatesCount',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Last 7 Days',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 56,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in days)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                width: 14,
                                height: day.$2 == 0
                                    ? 4
                                    : (34 * (day.$2 / maxCount)).clamp(
                                        6.0,
                                        34.0,
                                      ),
                                decoration: BoxDecoration(
                                  color: day.$2 == 0
                                      ? colors.outlineVariant
                                      : colors.primary,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            day.$1,
                            style: TextStyle(
                              fontSize: 10,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: colors.onPrimaryContainer, size: 20),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge!,
                  style: TextStyle(
                    color: colors.onPrimaryContainer,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          description,
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        trailing: Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
        onTap: onTap,
      ),
    );
  }
}
