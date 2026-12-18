import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'pages/editor_page.dart';
import 'pages/html_page.dart';
import 'pages/settings_page.dart';
import 'pages/start_page.dart';
import 'pages/tts_page.dart';
import 'state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController();
  await controller.init();
  runApp(ZeroRecapApp(controller: controller));
}

class ZeroRecapApp extends StatelessWidget {
  final AppController controller;
  const ZeroRecapApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: Builder(builder: (context) {
        final ctrl = AppScope.of(context);
        return MaterialApp(
          title: 'Zero Recap — Movie Recap Studio',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          locale: Locale(ctrl.lang),
          supportedLocales: const [Locale('en'), Locale('my')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const RootShell(),
        );
      }),
    );
  }
}

class RootShell extends StatelessWidget {
  const RootShell({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = AppScope.of(context);
    final t = ctrl.t;
    const pages = [
      StartPage(),
      EditorPage(),
      HtmlPage(),
      TtsPage(),
      SettingsPage()
    ];
    final navItems = [
      (const Key('nav-start'), Icons.home_outlined, Icons.home, t('nav.start')),
      (
        const Key('nav-editor'),
        Icons.movie_creation_outlined,
        Icons.movie_creation,
        t('nav.editor')
      ),
      (const Key('nav-html'), Icons.code_outlined, Icons.code, t('nav.html')),
      (
        const Key('nav-tts'),
        Icons.record_voice_over_outlined,
        Icons.record_voice_over,
        t('nav.tts')
      ),
      (
        const Key('nav-settings'),
        Icons.settings_outlined,
        Icons.settings,
        t('nav.settings')
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.text, width: 1.2),
              ),
              alignment: Alignment.center,
              child: Container(
                width: 5.5,
                height: 5.5,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Zero Recap',
              style: TextStyle(
                fontFamily: 'Fraunces',
                fontStyle: FontStyle.italic,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: InkWell(
                key: const Key('lang-toggle'),
                borderRadius: BorderRadius.circular(999),
                onTap: () => ctrl.setLang(ctrl.lang == 'en' ? 'my' : 'en'),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.line),
                    color: AppColors.panel,
                  ),
                  child: Text(
                    ctrl.lang == 'en' ? 'EN' : 'မြ',
                    style: TextStyle(
                      fontFamily:
                          ctrl.lang == 'en' ? 'PlexMono' : 'NotoSansMyanmar',
                      fontFamilyFallback: const ['NotoSansMyanmar', 'PlexMono'],
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: ctrl.tab, children: pages),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.lineSoft)),
        ),
        child: NavigationBar(
          selectedIndex: ctrl.tab,
          onDestinationSelected: ctrl.setTab,
          destinations: [
            for (final item in navItems)
              NavigationDestination(
                key: item.$1,
                icon: Icon(item.$2),
                selectedIcon: Icon(item.$3),
                label: item.$4,
              ),
          ],
        ),
      ),
    );
  }
}
