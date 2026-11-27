import 'dart:ui' show PlatformDispatcher;
import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/lang.dart';

class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    required this.title,
    required this.isDark,
    required this.onLanguage,
    required this.onTheme,
    this.automaticallyImplyLeading = true,
  });

  final String title;
  final bool isDark;
  final VoidCallback onLanguage;
  final VoidCallback onTheme;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AppBar(
      automaticallyImplyLeading: automaticallyImplyLeading,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsetsDirectional.only(end: 10),
            decoration: BoxDecoration(
              color: colors.primary,
              shape: BoxShape.circle,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: t('language'),
          onPressed: onLanguage,
          icon: Icon(Icons.language_outlined, color: colors.onSurfaceVariant),
        ),
        IconButton(
          tooltip: t(isDark ? 'light' : 'dark'),
          onPressed: onTheme,
          icon: Icon(
            isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outlineVariant, width: 1)),
      ),
      child: NavigationBar(
        height: 64,
        selectedIndex: selectedIndex,
        onDestinationSelected: onDestinationSelected,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.chat_outlined),
            selectedIcon: const Icon(Icons.chat),
            label: t('home'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.build_outlined),
            selectedIcon: const Icon(Icons.build),
            label: t('tools'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: t('settings'),
          ),
        ],
      ),
    );
  }
}

String normalize(String raw) =>
    String.fromCharCodes(
      raw.runes.map((r) {
        for (final zero in [0x660, 0x6f0, 0xff10]) {
          if (r >= zero && r <= zero + 9) return 48 + r - zero;
        }
        return r;
      }),
    ).replaceAll(
      RegExp(
        r'[\s\u0085\u00a0\u1680\u2000-\u200b\u2028\u2029\u202f\u205f\u3000.\-\u2010-\u2015\u2212\ufe58\ufe63\uff0d]',
      ),
      '',
    );

String? phoneError(String raw) {
  final n = normalize(raw);
  if (n.isEmpty || n == '+' || n == '00') return 'errEmpty';
  int depth = 0;
  for (final r in n.runes) {
    if (r == 40 && ++depth > 1) return 'errParens';
    if (r == 41 && --depth < 0) return 'errParens';
  }
  if (depth != 0) return 'errParens';
  if (RegExp(r'[^0-9+()]').hasMatch(n)) return 'errChars';
  if ('+'.allMatches(n).length > 1 || (n.contains('+') && !n.startsWith('+'))) {
    return 'errAmbiguous';
  }
  return null;
}

String? parse(String raw, String iso) {
  if (phoneError(raw) != null) return null;
  var n = normalize(raw).replaceAll(RegExp(r'[()]'), '');
  if (n.startsWith('00')) n = '+${n.substring(2)}';
  try {
    final p = PhoneNumber.parse(
      n,
      destinationCountry: n.startsWith('+') ? null : IsoCode.values.byName(iso),
    );
    final digits = p.international.substring(1);
    return p.isValid() && digits.length <= 15 ? digits : null;
  } catch (_) {
    return null;
  }
}

const _primaryForCallingCode = <String, String>{
  '1': 'US',
  '7': 'RU',
  '39': 'IT',
  '44': 'GB',
  '61': 'AU',
  '212': 'MA',
  '262': 'RE',
  '599': 'CW',
};

/// Returns the device's locale country, falling back to India when unavailable.
Country defaultCountry() {
  final code = PlatformDispatcher.instance.locale.countryCode;
  if (code != null && code.isNotEmpty) {
    final detected = Country.tryParse(code);
    if (detected != null) return detected;
  }
  return Country.parse('IN');
}

/// Detects a [Country] from an international phone input starting with `+` or `00`.
Country? detectCountryFromInput(String raw, {Country? current}) {
  var n = normalize(raw).replaceAll(RegExp(r'[()]'), '');
  if (n.startsWith('00')) n = '+${n.substring(2)}';
  if (!n.startsWith('+')) return null;
  final digits = n.substring(1).replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;

  try {
    final parsed = PhoneNumber.parse('+$digits');
    final iso = parsed.isoCode.name;
    final candidate = Country.tryParse(iso);
    if (candidate != null && digits.startsWith(candidate.phoneCode)) {
      if (current != null &&
          current.phoneCode == candidate.phoneCode &&
          digits.length <= candidate.phoneCode.length + 1) {
        return current;
      }
      return candidate;
    }
  } catch (_) {
    // Fall back to calling-code prefix matching for partial inputs.
  }

  final countries = CountryService().getAll()
    ..sort((a, b) => b.phoneCode.length.compareTo(a.phoneCode.length));
  final matches = countries
      .where((c) => c.phoneCode.isNotEmpty && digits.startsWith(c.phoneCode))
      .toList();
  if (matches.isEmpty) return null;

  final longest = matches.first.phoneCode.length;
  final best = matches.where((c) => c.phoneCode.length == longest).toList();
  if (current != null &&
      best.any((c) => c.countryCode == current.countryCode)) {
    return current;
  }
  final preferredIso = _primaryForCallingCode[best.first.phoneCode];
  if (preferredIso != null) {
    final preferred = best.where((c) => c.countryCode == preferredIso);
    if (preferred.isNotEmpty) return preferred.first;
  }
  return best.first;
}

Future<bool> openChat(String digits, [String message = '']) async {
  try {
    return await launchUrl(
      Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(message)}'),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    return false;
  }
}
