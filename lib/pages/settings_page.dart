import 'package:flutter/material.dart';

import '../models.dart';
import '../services/nara_models.dart';
import '../state.dart';
import '../theme.dart';
import '../ui.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  TextEditingController? _keyController;
  String? _lastKey;
  bool _testing = false;
  bool? _testResult;

  @override
  void dispose() {
    _keyController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = AppScope.of(context);
    final t = ctrl.t;
    if (_keyController == null || _lastKey != ctrl.data.geminiKey) {
      _lastKey = ctrl.data.geminiKey;
      _keyController?.dispose();
      _keyController = TextEditingController(text: ctrl.data.geminiKey);
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                eyebrow: t('settings.eyebrow'),
                title1: t('settings.title1'),
                title2: t('settings.title2'),
                lede: t('settings.lede'),
              ),
              const SizedBox(height: 22),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PanelHeader(
                      t('settings.language'),
                      trailing: Pill(t('settings.langDevice')),
                    ),
                    const SizedBox(height: 8),
                    Text(t('settings.languageDesc'),
                        style: const TextStyle(
                            color: AppColors.textDim, height: 1.5)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _LangCard(
                            code: 'EN',
                            native: 'English',
                            caption: 'ENGLISH',
                            selected: ctrl.lang == 'en',
                            onTap: () => ctrl.setLang('en'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _LangCard(
                            code: 'မြ',
                            native: 'မြန်မာ',
                            caption: 'BURMESE',
                            selected: ctrl.lang == 'my',
                            onTap: () => ctrl.setLang('my'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _NaraModelsPanel(ctrl: ctrl),
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PanelHeader(
                      'Gemini API',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_testResult == true)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Text(t('settings.connected'),
                                  style: const TextStyle(
                                      color: Color(0xFF7BE0A6),
                                      fontSize: 11.5)),
                            ),
                          const Pill('Optional'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(t('settings.geminiDesc'),
                        style: const TextStyle(
                            color: AppColors.textDim, height: 1.5)),
                    const SizedBox(height: 12),
                    Labeled(
                      label: t('settings.apiKey'),
                      child: TextField(
                        key: const Key('gemini-key-field'),
                        controller: _keyController,
                        obscureText: false,
                        decoration: InputDecoration(
                          hintText: t('settings.apiKeyPlaceholder'),
                        ),
                        onChanged: (v) {
                          ctrl.setGeminiKey(v);
                          if (_testResult != null)
                            setState(() => _testResult = null);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Labeled(
                      label: t('settings.model'),
                      child: Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              value:
                                  kGeminiModels.contains(ctrl.data.geminiModel)
                                      ? ctrl.data.geminiModel
                                      : kGeminiModels.first,
                              dropdownColor: AppColors.panelHi,
                              items: kGeminiModels
                                  .map((m) => DropdownMenuItem(
                                        value: m,
                                        child: Text(
                                          m,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontFamily: 'PlexMono',
                                              fontSize: 12),
                                        ),
                                      ))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) ctrl.setGeminiModel(v);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton(
                            key: const Key('gemini-test-btn'),
                            onPressed: _testing
                                ? null
                                : () async {
                                    setState(() {
                                      _testing = true;
                                      _testResult = null;
                                    });
                                    final ok = await ctrl.testGemini();
                                    if (!mounted || !context.mounted) return;
                                    setState(() {
                                      _testing = false;
                                      _testResult = ok;
                                    });
                                    showAppToast(
                                      context,
                                      ok
                                          ? t('settings.connected')
                                          : t('settings.failed'),
                                    );
                                  },
                            child: Text(_testing
                                ? t('settings.testing')
                                : t('settings.test')),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              MonoLabel(t('settings.about')),
              const SizedBox(height: 8),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Column(
                  children: [
                    _AboutTile(
                      number: '01',
                      title: t('settings.aboutScene.t'),
                      body: t('settings.aboutScene.d'),
                      open: true,
                    ),
                    const Divider(height: 1),
                    _AboutTile(
                      number: '02',
                      title: t('settings.aboutRender.t'),
                      body: t('settings.aboutRender.d'),
                    ),
                    const Divider(height: 1),
                    _AboutTile(
                      number: '03',
                      title: t('settings.aboutApp.t'),
                      body: t('settings.aboutApp.d'),
                    ),
                    const Divider(height: 1),
                    _AboutTile(
                      number: '04',
                      title: t('settings.aboutAdmin.t'),
                      body: t('settings.aboutAdmin.d'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const PanelHeader('Admin'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final path = await ctrl.exportProjectFile();
                              if (!context.mounted) return;
                              showAppToast(
                                context,
                                path == null
                                    ? t('toast.renderFailed')
                                    : '${t('settings.exported')}\n$path',
                              );
                            },
                            child: Text(t('settings.export')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final ok = await confirmAction(
                                context,
                                title: t('settings.confirmReset'),
                                message: t('settings.resetProject'),
                                confirmLabel: t('settings.resetProject'),
                              );
                              if (ok && context.mounted) {
                                ctrl.resetProject();
                                showAppToast(context, t('settings.resetDone'));
                              }
                            },
                            child: Text(t('settings.resetProject')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFFF9A85),
                            ),
                            onPressed: () async {
                              final ok = await confirmAction(
                                context,
                                title: t('settings.confirmClear'),
                                message: t('settings.clearAll'),
                                confirmLabel: t('settings.clearAll'),
                              );
                              if (ok && context.mounted) {
                                ctrl.clearAll();
                                showAppToast(context, t('settings.cleared'));
                              }
                            },
                            child: Text(t('settings.clearAll')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Pill('v2.1.0 · Flutter + Kotlin'),
                        Pill(t('settings.storage')),
                        MonoLabel(
                            '${ctrl.project.scenes.length} ${t('common.scenes')}'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LangCard extends StatelessWidget {
  final String code;
  final String native;
  final String caption;
  final bool selected;
  final VoidCallback onTap;

  const _LangCard({
    required this.code,
    required this.native,
    required this.caption,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.line,
            width: selected ? 1.4 : 1,
          ),
          color:
              selected ? AppColors.accent.withOpacity(0.08) : AppColors.panelHi,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              code,
              style: TextStyle(
                fontFamily: code == 'EN' ? 'Fraunces' : 'NotoSansMyanmar',
                fontStyle: FontStyle.italic,
                fontSize: 26,
                color: selected ? AppColors.accentHi : AppColors.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(native,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            const SizedBox(height: 2),
            MonoLabel(caption, size: 9.5),
          ],
        ),
      ),
    );
  }
}

class _AboutTile extends StatelessWidget {
  final String number;
  final String title;
  final String body;
  final bool open;

  const _AboutTile({
    required this.number,
    required this.title,
    required this.body,
    this.open = false,
  });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: open,
        tilePadding: const EdgeInsets.symmetric(horizontal: 8),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
        leading: MonoLabel(number, color: AppColors.accentHi, size: 11),
        title: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Fraunces',
            fontFamilyFallback: ['NotoSansMyanmar'],
            fontSize: 17,
            fontWeight: FontWeight.w500,
          ),
        ),
        iconColor: AppColors.textDim,
        collapsedIconColor: AppColors.textFaint,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              body,
              style: const TextStyle(
                  color: AppColors.textDim, height: 1.6, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _NaraModelsPanel extends StatelessWidget {
  final AppController ctrl;
  const _NaraModelsPanel({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final t = ctrl.t;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelHeader(
            t('models.title'),
            trailing: const Pill('ONNX'),
          ),
          const SizedBox(height: 8),
          Text(t('models.note'),
              style: const TextStyle(color: AppColors.textDim, height: 1.5)),
          const SizedBox(height: 12),
          for (final spec in NaraModels.catalog) ...[
            _tile(context, spec),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, NaraModelSpec spec) {
    final t = ctrl.t;
    final downloading = ctrl.modelDownloading.contains(spec.id);
    final progress = ctrl.modelProgress[spec.id] ?? 0;
    final installed = ctrl.naraModels.isInstalled(spec.id);
    final kind = spec.engine == 'asr' ? t('models.asr') : t('models.tts');
    final okColor = const Color(0xFF7BE0A6);
    return Container(
      key: Key('model-tile-${spec.id}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0D11),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: installed ? okColor.withOpacity(0.5) : AppColors.lineSoft,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MonoLabel(
                      kind,
                      size: 9.5,
                      color: installed ? okColor : AppColors.accentHi,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      spec.title,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Pill('${spec.totalMb.toStringAsFixed(0)} MB'),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            spec.detail,
            style: const TextStyle(
                color: AppColors.textDim, fontSize: 12, height: 1.45),
          ),
          const SizedBox(height: 10),
          if (downloading) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress <= 0 ? null : progress,
                minHeight: 4,
                backgroundColor: AppColors.line,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 6),
            MonoLabel(
              '${t('models.downloading')} · ${(progress * 100).round()}%',
              color: AppColors.accentHi,
              size: 10,
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: Text(
                    installed
                        ? t('models.installed')
                        : t('models.notInstalled'),
                    style: TextStyle(
                      fontSize: 12,
                      color: installed ? okColor : AppColors.textFaint,
                    ),
                  ),
                ),
                if (installed)
                  OutlinedButton.icon(
                    key: Key('model-delete-${spec.id}'),
                    onPressed: () async {
                      await ctrl.deleteNaraModel(spec.id);
                      if (context.mounted) {
                        showAppToast(context, ctrl.t('models.deleted'));
                      }
                    },
                    icon: const Icon(Icons.delete_outline, size: 15),
                    label: Text(t('models.delete')),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                else
                  FilledButton.icon(
                    key: Key('model-download-${spec.id}'),
                    onPressed: () async {
                      final ok = await ctrl.downloadNaraModel(spec.id);
                      if (context.mounted) {
                        showAppToast(
                          context,
                          ctrl.t(ok ? 'models.done' : 'models.failed'),
                        );
                      }
                    },
                    icon: const Icon(Icons.download, size: 15),
                    label: Text(t('models.download')),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
