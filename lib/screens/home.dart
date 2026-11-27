import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:country_picker/country_picker.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';
import '../main.dart';
import '../config/lang.dart';
import '../utils/app_utils.dart';
import '../utils/workspace_store.dart';
import 'schedule_reminder.dart';
import 'settings.dart';
import 'template_manager.dart';
import 'tools.dart';
import 'widgets/msg_template.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final phone = TextEditingController(), message = TextEditingController();
  final focus = FocusNode();
  late Country country = _initialCountry();
  late List<String> samples = prefs.getStringList('samples') ?? [];
  String? error;
  bool sending = false;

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
    phone.dispose();
    message.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> choose(Country next) async {
    if (next.countryCode != country.countryCode) {
      setState(() => country = next);
    }
    if (!await persist(prefs.setString('country', next.countryCode)) &&
        mounted) {
      notice(context, 'errSave');
    }
  }

  void _onPhoneChanged(String value) {
    final detected = detectCountryFromInput(value, current: country);
    if (detected != null && detected.countryCode != country.countryCode) {
      choose(detected);
    }
    if (error != null || value.isEmpty || value.length == 1) {
      setState(() => error = null);
    }
  }

  Future<void> _pastePhone() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty || !mounted) return;
    phone.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _onPhoneChanged(text);
    setState(() {});
  }

  void _clearPhone() {
    phone.clear();
    setState(() => error = null);
  }

  Future<void> editSamples([String? remove]) async {
    final input = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(remove == null ? 'addSample' : 'delete')),
        content: remove == null
            ? TextField(
                controller: input,
                autofocus: true,
                maxLength: 500,
                maxLines: 3,
              )
            : Text(remove),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('cancel')),
          ),
          TextButton(
            onPressed: () {
              if (remove != null || input.text.trim().isNotEmpty) {
                Navigator.pop(context, remove ?? input.text.trim());
              }
            },
            child: Text(t(remove == null ? 'save' : 'delete')),
          ),
        ],
      ),
    );
    // ponytail: dialog owns a short-lived controller; dispose after its route animation.
    Future.delayed(const Duration(seconds: 1), input.dispose);
    if (result == null || !mounted) return;
    final next = [...samples];
    if (remove != null) {
      next.remove(remove);
    } else if (!next.contains(result)) {
      next.insert(0, result);
    }
    if (await persist(prefs.setStringList('samples', next))) {
      if (mounted) setState(() => samples = next);
    } else if (mounted) {
      notice(context, 'errSave');
    }
  }

  Future<void> send() async {
    if (sending) return;
    final digits = parse(phone.text, country.countryCode);
    if (digits == null) {
      setState(() => error = phoneError(phone.text) ?? 'errInvalid');
      focus.requestFocus();
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    final detected = PhoneNumber.parse('+$digits').isoCode.name;
    if (normalize(phone.text).startsWith('+') ||
        normalize(phone.text).startsWith('00')) {
      final detectedCountry = Country.tryParse(detected);
      if (detectedCountry != null) await choose(detectedCountry);
    }
    final opened = await openChat(digits, message.text);
    if (opened) {
      await WorkspaceStore.recordSend(digits);
      final rows = prefs.getStringList('recent') ?? [];
      rows.removeWhere((row) => row.split('|').elementAtOrNull(1) == digits);
      rows.insert(
        0,
        '$detected|$digits|${DateTime.now().millisecondsSinceEpoch}',
      );
      final saved = await persist(
        prefs.setStringList('recent', rows.take(50).toList()),
      );
      recentTick.value++;
      if (!saved && mounted) notice(context, 'errSave');
    } else if (mounted) {
      notice(context, 'errLaunch');
    }
    if (mounted) setState(() => sending = false);
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context);
    return Scaffold(
      appBar: AppTopBar(
        title: 'Message Direct',
        isDark: theme.value == ThemeMode.dark,
        onLanguage: () => chooseLanguage(context),
        onTheme: () => chooseTheme(context, theme.value != ThemeMode.dark),
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 560;
                final tight = constraints.maxHeight < 500;
                final gap = tight ? 8.0 : (compact ? 12.0 : 16.0);
                final messageLines = tight ? 2 : (compact ? 3 : 4);
                // Scroll only when the keyboard or larger text needs more room.
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: gap),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        t('country'),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Card(
                        margin: EdgeInsets.zero,
                        elevation: 0,
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          leading: Text(
                            country.flagEmoji,
                            style: const TextStyle(fontSize: 26),
                          ),
                          title: Text(
                            country.getTranslatedName(context) ?? country.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '+${country.phoneCode}',
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                          onTap: () => showCountryPicker(
                            context: context,
                            showPhoneCode: true,
                            countryListTheme: CountryListThemeData(
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.surface,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(24),
                              ),
                              bottomSheetHeight:
                                  MediaQuery.sizeOf(context).height * 0.78,
                              inputDecoration: InputDecoration(
                                hintText: t('country'),
                                prefixIcon: const Icon(Icons.search_rounded),
                              ),
                            ),
                            onSelect: choose,
                          ),
                        ),
                      ),
                      SizedBox(height: gap),
                      TextField(
                        controller: phone,
                        focusNode: focus,
                        textDirection: TextDirection.ltr,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        textInputAction: TextInputAction.next,
                        onChanged: _onPhoneChanged,
                        decoration: InputDecoration(
                          labelText: t('phone'),
                          hintText: t('phoneHint'),
                          errorText: error == null ? null : t(error!),
                          prefixIcon: const Icon(Icons.phone_outlined),
                          suffixIcon: phone.text.isEmpty
                              ? IconButton(
                                  onPressed: _pastePhone,
                                  icon: const Icon(
                                    Icons.content_paste_rounded,
                                    size: 20,
                                  ),
                                )
                              : IconButton(
                                  onPressed: _clearPhone,
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 20,
                                  ),
                                ),
                        ),
                      ),
                      SizedBox(height: gap),
                      TextField(
                        controller: message,
                        minLines: messageLines,
                        maxLines: messageLines,
                        maxLength: 4000,
                        decoration: InputDecoration(
                          labelText: t('message'),
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            t('samples'),
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const Spacer(),
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () async {
                              final tpl = await Navigator.of(context)
                                  .push<MessageTemplate>(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const TemplateManagerScreen(
                                            pickMode: true,
                                          ),
                                    ),
                                  );
                              if (tpl != null && mounted) {
                                message.text = tpl.apply();
                              }
                            },
                            child: const Text('Templates'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      MessageTemplateList(
                        samples: samples,
                        onAdd: editSamples,
                        onSelect: (value) => message.text = value,
                        onLongPress: editSamples,
                      ),
                      SizedBox(height: gap),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: sending ? null : send,
                              icon: sending
                                  ? const SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.send_rounded),
                              label: Text(t('send')),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Tooltip(
                            message: 'Schedule Reminder',
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(54, 54),
                                padding: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ScheduleReminderScreen(
                                    initialPhone: phone.text,
                                    initialCountry: country,
                                    initialMessage: message.text,
                                  ),
                                ),
                              ),
                              child: const Icon(Icons.alarm_add_outlined),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.lock_outline, size: 14),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              t('privacy'),
                              style: Theme.of(context).textTheme.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavBar(
        selectedIndex: 0,
        onDestinationSelected: (index) {
          if (index == 1) {
            FocusManager.instance.primaryFocus?.unfocus();
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ToolScreen()),
            );
          } else if (index == 2) {
            FocusManager.instance.primaryFocus?.unfocus();
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            );
          }
        },
      ),
    );
  }
}
