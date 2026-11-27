import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:country_picker/country_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/home.dart';
import 'screens/settings.dart';
import 'screens/widgets/splash.dart';
import 'config/lang.dart';
import 'config/local_notification.dart';

// Shared preferences and reactive state used across screens.
late SharedPreferences prefs;
final theme = ValueNotifier(ThemeMode.light);
final recentTick = ValueNotifier(0);
final reminders = ValueNotifier(false);

/// Resolves the device language with English as the fallback.
Locale deviceLocale() {
  final code = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  return Locale(names.containsKey(code) ? code : 'en');
}

/// Returns false when a preference write fails.
Future<bool> persist(Future<bool> operation) async {
  try {
    return await operation;
  } catch (_) {
    return false;
  }
}

void notice(BuildContext context, String key) {
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t(key))));
  }
}

/// Configures themes, localization, onboarding, and navigation.
class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _AppState();
}

class _AppState extends State<MyApp> {
  late bool onboarded = prefs.getBool('onboarded') ?? false;
  bool background = false;
  // Refresh language and enabled services when the app resumes.
  late final AppLifecycleListener lifecycle = AppLifecycleListener(
    onPause: () => background = true,
    onResume: () {
      if (prefs.getBool('systemLanguage') == true) lang.value = deviceLocale();
      if (background) {
        background = false;
        if (onboarded) {
          if (prefs.getBool('reminders') == true) {
            unawaited(updateReminders(true));
          }
        }
      }
    },
  );
  @override
  void initState() {
    super.initState();
    // Initialize the lazy listener to register lifecycle callbacks.
    lifecycle;
  }

  @override
  void dispose() {
    lifecycle.dispose();
    super.dispose();
  }

  ThemeData appearance(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final primary = isLight ? const Color(0xFF0F766E) : const Color(0xFF34D399);
    final onPrimary = isLight ? Colors.white : const Color(0xFF052E24);
    final primaryContainer = isLight
        ? const Color(0xFFE6F4F1)
        : const Color(0xFF11352E);
    final onPrimaryContainer = isLight
        ? const Color(0xFF0B4F4A)
        : const Color(0xFFA7F3D0);
    final scaffoldBg = isLight
        ? const Color(0xFFF7F8FA)
        : const Color(0xFF0B0F14);
    final surface = isLight ? Colors.white : const Color(0xFF131922);
    final surfaceVariant = isLight
        ? const Color(0xFFF1F5F9)
        : const Color(0xFF1C2430);
    final onSurface = isLight
        ? const Color(0xFF0F172A)
        : const Color(0xFFF1F5F9);
    final onSurfaceVariant = isLight
        ? const Color(0xFF64748B)
        : const Color(0xFF94A3B8);
    final outlineVariant = isLight
        ? const Color(0xFFE2E8F0)
        : const Color(0xFF1E293B);
    final errorColor = isLight
        ? const Color(0xFFDC2626)
        : const Color(0xFFF87171);

    final colors = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondary: isLight ? const Color(0xFF475569) : const Color(0xFF94A3B8),
      onSecondary: isLight ? Colors.white : const Color(0xFF0F172A),
      secondaryContainer: surfaceVariant,
      onSecondaryContainer: onSurface,
      tertiary: primary,
      onTertiary: onPrimary,
      error: errorColor,
      onError: isLight ? Colors.white : const Color(0xFF450A0A),
      surface: surface,
      onSurface: onSurface,
      surfaceContainerHighest: surfaceVariant,
      onSurfaceVariant: onSurfaceVariant,
      outline: isLight ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
      outlineVariant: outlineVariant,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: scaffoldBg,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: onSurface,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: outlineVariant, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: outlineVariant,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primaryContainer,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primary : onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? onSurface : onSurfaceVariant,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primaryContainer,
        side: BorderSide(color: outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: TextStyle(color: onSurface, fontSize: 13),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: TextStyle(color: onSurfaceVariant.withValues(alpha: 0.75)),
        labelStyle: TextStyle(color: onSurfaceVariant),
        prefixIconColor: onSurfaceVariant,
        suffixIconColor: onSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: errorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: errorColor, width: 1.5),
        ),
        contentPadding: const EdgeInsets.all(18),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          minimumSize: const Size.fromHeight(54),
          elevation: 0,
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: onSurface,
          side: BorderSide(color: outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isLight ? const Color(0xFF0F172A) : const Color(0xFF1E293B),
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: lang,
    builder: (_, locale, child) => ValueListenableBuilder(
      valueListenable: theme,
      builder: (_, mode, child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Message Direct',
        locale: locale,
        theme: appearance(Brightness.light),
        darkTheme: appearance(Brightness.dark),
        themeMode: mode,
        supportedLocales: names.keys.map(Locale.new),
        localizationsDelegates: [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          // Missing picker translations fall back to the country names.
          if (CountryLocalizations.delegate.isSupported(locale))
            CountryLocalizations.delegate,
        ],
        home: SplashScreen(
          child: onboarded
              ? const HomePage()
              : OnboardingPage(onDone: () => setState(() => onboarded = true)),
        ),
      ),
    ),
  );
}

/// Saves the selected language and refreshes localized reminders.
Future<void> chooseLanguage(BuildContext context) async {
  final code = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SizedBox(
      height: MediaQuery.sizeOf(context).height,
      child: Material(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      t('language'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: t('cancel'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  RadioGroup<String>(
                    groupValue: prefs.getBool('systemLanguage') == true
                        ? ''
                        : lang.value.languageCode,
                    onChanged: (v) => Navigator.pop(context, v),
                    child: Column(
                      children: [
                        for (final code in ['', ...names.keys])
                          RadioListTile<String>(
                            title: Text(
                              code.isEmpty ? t('systemDefault') : names[code]!,
                            ),
                            value: code,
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
    ),
  );
  if (code == null) return;
  final locale = code.isEmpty ? deviceLocale() : Locale(code);
  if (!await persist(prefs.setString('lang', locale.languageCode)) ||
      !await persist(prefs.setBool('systemLanguage', code.isEmpty))) {
    if (context.mounted) notice(context, 'errSave');
    return;
  }
  lang.value = locale;
  if (prefs.getBool('reminders') == true &&
      !await updateReminders(true) &&
      context.mounted) {
    notice(context, 'errNotify');
  }
}

/// Applies the theme after the preference is saved successfully.
Future<void> chooseTheme(BuildContext context, bool dark) async {
  if (await persist(prefs.setBool('dark', dark))) {
    theme.value = dark ? ThemeMode.dark : ThemeMode.light;
  } else if (context.mounted) {
    notice(context, 'errSave');
  }
}

