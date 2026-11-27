import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';
import '../main.dart';
import '../utils/app_utils.dart';
import '../utils/workspace_store.dart';
import 'template_manager.dart';

class BulkMessagingScreen extends StatefulWidget {
  const BulkMessagingScreen({super.key});

  @override
  State<BulkMessagingScreen> createState() => _BulkMessagingScreenState();
}

class _BulkMessagingScreenState extends State<BulkMessagingScreen> {
  final _phoneCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  late Country _country = _initialCountry();
  late List<BulkContact> _contacts = WorkspaceStore.getBulkContacts();
  String? _phoneError;

  Country _initialCountry() {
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

  List<BulkContact> get _selectedContacts =>
      _contacts.where((c) => c.selected).toList();

  void _onPhoneChanged(String value) {
    final detected = detectCountryFromInput(value, current: _country);
    if (detected != null && detected.countryCode != _country.countryCode) {
      setState(() => _country = detected);
    }
    if (_phoneError != null) setState(() => _phoneError = null);
  }

  Future<void> _addContact() async {
    final digits = parse(_phoneCtrl.text, _country.countryCode);
    if (digits == null) {
      setState(() => _phoneError = 'Enter a valid phone number');
      return;
    }
    final iso = PhoneNumber.parse('+$digits').isoCode.name;
    final existingIdx = _contacts.indexWhere((c) => c.digits == digits);
    final next = [..._contacts];
    if (existingIdx >= 0) {
      next[existingIdx] = next[existingIdx].copyWith(
        selected: true,
        name: _nameCtrl.text.trim().isNotEmpty
            ? _nameCtrl.text.trim()
            : next[existingIdx].name,
      );
    } else {
      next.insert(
        0,
        BulkContact(
          id: 'bc_${DateTime.now().millisecondsSinceEpoch}',
          name: _nameCtrl.text.trim(),
          digits: digits,
          isoCode: iso,
          selected: true,
        ),
      );
    }
    await WorkspaceStore.saveBulkContacts(next);
    if (!mounted) return;
    _phoneCtrl.clear();
    _nameCtrl.clear();
    setState(() {
      _contacts = next;
      _phoneError = null;
    });
  }

  Future<void> _importFromRecent() async {
    final rows = prefs.getStringList('recent') ?? [];
    if (rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No recent chats found to import')),
      );
      return;
    }
    final existingDigits = _contacts.map((e) => e.digits).toSet();
    final added = <BulkContact>[];
    for (final row in rows.take(15)) {
      final parts = row.split('|');
      if (parts.length < 2) continue;
      final iso = parts[0];
      final digits = parts[1];
      if (digits.isEmpty || existingDigits.contains(digits)) continue;
      existingDigits.add(digits);
      added.add(
        BulkContact(
          id: 'bc_${digits}_${added.length}',
          digits: digits,
          isoCode: iso,
          selected: true,
        ),
      );
    }
    if (added.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All recent numbers are already added')),
      );
      return;
    }
    final next = [...added, ..._contacts];
    await WorkspaceStore.saveBulkContacts(next);
    if (mounted) setState(() => _contacts = next);
  }

  Future<void> _toggleContact(int index) async {
    final next = [..._contacts];
    next[index] = next[index].copyWith(selected: !next[index].selected);
    await WorkspaceStore.saveBulkContacts(next);
    if (mounted) setState(() => _contacts = next);
  }

  Future<void> _removeContact(int index) async {
    final next = [..._contacts]..removeAt(index);
    await WorkspaceStore.saveBulkContacts(next);
    if (mounted) setState(() => _contacts = next);
  }

  Future<void> _clearAll() async {
    final next = _contacts.map((c) => c.copyWith(selected: false)).toList();
    await WorkspaceStore.saveBulkContacts(next);
    if (mounted) setState(() => _contacts = next);
  }

  Future<void> _pickTemplate() async {
    final tpl = await Navigator.of(context).push<MessageTemplate>(
      MaterialPageRoute(
        builder: (_) => const TemplateManagerScreen(pickMode: true),
      ),
    );
    if (tpl != null && mounted) {
      setState(() => _msgCtrl.text = tpl.body);
    }
  }

  void _insertPersonalization() {
    const tag = '{name}';
    final text = _msgCtrl.text;
    final sel = _msgCtrl.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final updated = text.replaceRange(start, end, tag);
    _msgCtrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + tag.length),
    );
  }

  Future<void> _startBulkSend() async {
    final targets = _selectedContacts;
    if (targets.isEmpty) return;
    final rawMsg = _msgCtrl.text.trim();
    int current = 0;

    await showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          final colors = Theme.of(context).colorScheme;
          final contact = targets[current];
          final resolvedMessage = MessageTemplate(
            id: 'bulk',
            title: 'Bulk',
            body: rawMsg,
          ).apply(name: contact.name);

          Future<void> sendCurrent() async {
            final opened = await openChat(contact.digits, resolvedMessage);
            if (opened) {
              await WorkspaceStore.recordSend(contact.digits, isBulk: true);
            }
            if (!context.mounted) return;
            if (current + 1 < targets.length) {
              setSheetState(() => current++);
            } else {
              Navigator.pop(context);
            }
          }

          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'Sending ${current + 1} of ${targets.length}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (current + 1) / targets.length,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.onPrimaryContainer,
                      child: Text(contact.initials),
                    ),
                    title: Text(
                      contact.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('+${contact.digits}'),
                  ),
                ),
                if (resolvedMessage.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      resolvedMessage,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          if (current + 1 < targets.length) {
                            setSheetState(() => current++);
                          } else {
                            Navigator.pop(context);
                          }
                        },
                        child: Text(
                          current + 1 < targets.length ? 'Skip' : 'Finish',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: sendCurrent,
                        icon: const Icon(Icons.send_rounded, size: 18),
                        label: const Text('Open Chat'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selectedCount = _selectedContacts.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Bulk Messaging',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_contacts.isNotEmpty)
            TextButton(
              onPressed: _clearAll,
              child: const Text('Clear All'),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Row(
                  children: [
                    Text(
                      'Select Contacts',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$selectedCount selected',
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _importFromRecent,
                      icon: const Icon(Icons.history_rounded, size: 18),
                      label: const Text('From Recent'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => showCountryPicker(
                                context: context,
                                showPhoneCode: true,
                                onSelect: (c) => setState(() => _country = c),
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${_country.flagEmoji} +${_country.phoneCode}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _phoneCtrl,
                                keyboardType: TextInputType.phone,
                                onChanged: _onPhoneChanged,
                                decoration: InputDecoration(
                                  hintText: 'Phone number',
                                  errorText: _phoneError,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _nameCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  hintText: 'Name (optional, for {name})',
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: _addContact,
                              icon: const Icon(Icons.person_add_alt_1_rounded),
                              label: const Text('Add'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_contacts.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.group_add_outlined,
                            size: 36,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Add contacts above or import from recent chats',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < _contacts.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            leading: Checkbox(
                              value: _contacts[i].selected,
                              onChanged: (_) => _toggleContact(i),
                            ),
                            title: Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: colors.primaryContainer,
                                  foregroundColor: colors.onPrimaryContainer,
                                  child: Text(
                                    _contacts[i].initials,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _contacts[i].displayName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        '+${_contacts[i].digits}',
                                        style: TextStyle(
                                          color: colors.onSurfaceVariant,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            trailing: IconButton(
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: colors.onSurfaceVariant,
                              ),
                              onPressed: () => _removeContact(i),
                            ),
                            onTap: () => _toggleContact(i),
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text(
                      'Message',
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
                  minLines: 4,
                  maxLines: 6,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    hintText:
                        'Hi {name},\nJust a quick message to share an update...',
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.person_outline_rounded,
                      color: colors.primary,
                    ),
                    title: const Text(
                      'Add Personalization ({name})',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    trailing: const Icon(Icons.add_rounded),
                    onTap: _insertPersonalization,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: selectedCount == 0 ? null : _startBulkSend,
                  icon: const Icon(Icons.send_rounded),
                  label: Text(
                    selectedCount == 0
                        ? 'Select Contacts to Send'
                        : 'Send to $selectedCount Contact${selectedCount == 1 ? '' : 's'}',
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
