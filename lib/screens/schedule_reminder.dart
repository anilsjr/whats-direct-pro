import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';
import '../main.dart';
import '../utils/app_utils.dart';
import '../utils/workspace_store.dart';
import 'template_manager.dart';

class ScheduleReminderScreen extends StatefulWidget {
  const ScheduleReminderScreen({
    super.key,
    this.existing,
    this.initialPhone,
    this.initialCountry,
    this.initialMessage,
  });

  final FollowUpReminder? existing;
  final String? initialPhone;
  final Country? initialCountry;
  final String? initialMessage;

  @override
  State<ScheduleReminderScreen> createState() => _ScheduleReminderScreenState();
}

class _ScheduleReminderScreenState extends State<ScheduleReminderScreen> {
  late final TextEditingController _phoneCtrl = TextEditingController(
    text: widget.existing != null
        ? '+${widget.existing!.digits}'
        : (widget.initialPhone ?? ''),
  );
  late final TextEditingController _nameCtrl = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _msgCtrl = TextEditingController(
    text: widget.existing?.message ?? widget.initialMessage ?? '',
  );
  late Country _country = _resolveInitialCountry();
  late DateTime _scheduledDate = widget.existing != null
      ? widget.existing!.scheduledAt
      : DateTime.now().add(const Duration(hours: 1));
  String? _phoneError;
  bool _saving = false;

  Country _resolveInitialCountry() {
    if (widget.existing != null) {
      return Country.tryParse(widget.existing!.isoCode) ?? defaultCountry();
    }
    if (widget.initialCountry != null) return widget.initialCountry!;
    final saved = prefs.getString('country');
    if (saved != null) {
      final parsed = Country.tryParse(saved);
      if (parsed != null) return parsed;
    }
    return defaultCountry();
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _nameCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  void _onPhoneChanged(String value) {
    final detected = detectCountryFromInput(value, current: _country);
    if (detected != null && detected.countryCode != _country.countryCode) {
      setState(() => _country = detected);
    }
    if (_phoneError != null) setState(() => _phoneError = null);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _scheduledDate.isBefore(now) ? now : _scheduledDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _scheduledDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _scheduledDate.hour,
        _scheduledDate.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledDate),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _scheduledDate = DateTime(
        _scheduledDate.year,
        _scheduledDate.month,
        _scheduledDate.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _pickTemplate() async {
    final tpl = await Navigator.of(context).push<MessageTemplate>(
      MaterialPageRoute(
        builder: (_) => const TemplateManagerScreen(pickMode: true),
      ),
    );
    if (tpl != null && mounted) {
      setState(() {
        _msgCtrl.text = tpl.apply(name: _nameCtrl.text.trim());
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final digits = parse(_phoneCtrl.text, _country.countryCode);
    if (digits == null) {
      setState(() => _phoneError = 'Enter a valid phone number');
      return;
    }
    if (!_scheduledDate.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose a future date and time')),
      );
      return;
    }

    setState(() => _saving = true);
    final iso = PhoneNumber.parse('+$digits').isoCode.name;
    final notificationId =
        widget.existing?.notificationId ?? WorkspaceStore.nextNotificationId();
    final reminder = FollowUpReminder(
      id: widget.existing?.id ?? 'rem_${DateTime.now().millisecondsSinceEpoch}',
      notificationId: notificationId,
      name: _nameCtrl.text.trim(),
      digits: digits,
      isoCode: iso,
      message: _msgCtrl.text.trim(),
      scheduledAtMs: _scheduledDate.millisecondsSinceEpoch,
      completed: false,
    );

    final list = WorkspaceStore.getReminders();
    final idx = list.indexWhere((e) => e.id == reminder.id);
    if (idx >= 0) {
      list[idx] = reminder;
    } else {
      list.add(reminder);
    }
    await WorkspaceStore.saveReminders(list);

    final scheduled = await localNotification.scheduleFollowUp(
      notificationId: notificationId,
      title: reminder.name.isNotEmpty
          ? 'Follow up with ${reminder.name}'
          : 'Follow up with +${reminder.digits}',
      body: reminder.message.isNotEmpty
          ? reminder.message
          : 'Tap to open WhatsApp chat',
      scheduledAt: _scheduledDate,
    );

    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          scheduled
              ? 'Reminder scheduled successfully'
              : 'Reminder saved (enable notifications for alerts)',
        ),
      ),
    );
    Navigator.pop(context, true);
  }

  String _formatDate(DateTime dt) {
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
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'Schedule Reminder' : 'Reschedule Reminder',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Card(
                  child: ListTile(
                    leading: Text(
                      _country.flagEmoji,
                      style: const TextStyle(fontSize: 26),
                    ),
                    title: Text(
                      _country.getTranslatedName(context) ?? _country.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: Text(
                      '+${_country.phoneCode}',
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () => showCountryPicker(
                      context: context,
                      showPhoneCode: true,
                      onSelect: (c) => setState(() => _country = c),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  onChanged: _onPhoneChanged,
                  decoration: InputDecoration(
                    labelText: 'Phone number',
                    hintText: 'Enter phone number',
                    errorText: _phoneError,
                    prefixIcon: const Icon(Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Contact name (optional)',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      'Follow-up Message',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _pickTemplate,
                      child: const Text('Templates'),
                    ),
                  ],
                ),
                TextField(
                  controller: _msgCtrl,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    hintText: 'Message to send when reminded (optional)',
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'When to remind',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      label: const Text('In 1 hour'),
                      onPressed: () => setState(
                        () => _scheduledDate = DateTime.now().add(
                          const Duration(hours: 1),
                        ),
                      ),
                    ),
                    ActionChip(
                      label: const Text('In 3 hours'),
                      onPressed: () => setState(
                        () => _scheduledDate = DateTime.now().add(
                          const Duration(hours: 3),
                        ),
                      ),
                    ),
                    ActionChip(
                      label: const Text('Tomorrow 10 AM'),
                      onPressed: () {
                        final tomorrow = DateTime.now().add(
                          const Duration(days: 1),
                        );
                        setState(
                          () => _scheduledDate = DateTime(
                            tomorrow.year,
                            tomorrow.month,
                            tomorrow.day,
                            10,
                            0,
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Card(
                        child: ListTile(
                          leading: Icon(
                            Icons.calendar_today_outlined,
                            color: colors.primary,
                            size: 20,
                          ),
                          title: const Text(
                            'Date',
                            style: TextStyle(fontSize: 12),
                          ),
                          subtitle: Text(
                            _formatDate(_scheduledDate),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          onTap: _pickDate,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Card(
                        child: ListTile(
                          leading: Icon(
                            Icons.access_time_rounded,
                            color: colors.primary,
                            size: 20,
                          ),
                          title: const Text(
                            'Time',
                            style: TextStyle(fontSize: 12),
                          ),
                          subtitle: Text(
                            _formatTime(_scheduledDate),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          onTap: _pickTime,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: Text(
                    widget.existing == null
                        ? 'Schedule Reminder'
                        : 'Update Reminder',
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
