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
    const pages = [StartPage(), EditorPage(), HtmlPage(), TtsPage(), SettingsPage()];
    final navItems = [
      ['nav-start', t('nav.start')],
      ['nav-editor', t('nav.editor')],
      ['nav-html', t('nav.html')],
      ['nav-tts', t('nav.tts')],
      ['nav-settings', t('nav.settings')],
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.text, width: 1.2),
              ),
              alignment: Alignment.center,
              child: Container(
                width: 6,
                height: 6,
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
                fontSize: 20,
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
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.line),
                    color: AppColors.panel,
                  ),
                  child: Text(
                    ctrl.lang == 'en' ? 'EN' : 'မြ',
                    style: TextStyle(
                      fontFamily: ctrl.lang == 'en' ? 'PlexMono' : 'NotoSansMyanmar',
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
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(46),
          child: SizedBox(
            height: 46,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Row(
                children: [
                  for (var i = 0; i < navItems.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        key: Key(navItems[i][0]),
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => ctrl.setTab(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: ctrl.tab == i ? AppColors.text : AppColors.panel,
                            border: Border.all(
                              color: ctrl.tab == i ? AppColors.text : AppColors.line,
                            ),
                          ),
                          child: Text(
                            navItems[i][1],
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: ctrl.tab == i ? AppColors.ink : AppColors.textDim,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: IndexedStack(index: ctrl.tab, children: pages),
    );
  }
}
