part of 'editor_page.dart';

const List<int> kTextSwatches = [
  0xFFF4ECDD,
  0xFFFF5C35,
  0xFFFFC766,
  0xFF7BE0A6,
  0xFF7FA8FF,
  0xFFC59BFF,
  0xFF111317,
  0xFFFFFFFF,
];

const List<int> kBgSwatches = [
  0xFF050608,
  0xFF0B1220,
  0xFF2C1747,
  0xFF3B1208,
  0xFF143324,
  0xFF42300F,
  0xFF1F2937,
  0xFF4C0D12,
];

const List<int> kBorderSwatches = [
  0x66F4ECDD,
  0xFFFF5C35,
  0xFF7BE0A6,
  0xFF7FA8FF,
  0xFFC59BFF,
  0x00FFFFFF,
];

Widget _stylePanel(_EditorPageState st, AppController ctrl) {
  final t = ctrl.t;
  final s = ctrl.style;
  final im = ctrl.imageStyle;
  return Panel(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    child: Theme(
      data: Theme.of(st.context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: const Key('style-tile'),
        tilePadding: const EdgeInsets.symmetric(horizontal: 8),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        title: Text(
          t('editor.style'),
          style: const TextStyle(
            fontFamily: 'Fraunces',
            fontFamilyFallback: ['NotoSansMyanmar'],
            fontSize: 17,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: const MonoLabel('7 Font · 8 Transition', size: 9.5),
        iconColor: AppColors.textDim,
        collapsedIconColor: AppColors.textFaint,
        children: [
          MonoLabel(t('editor.styleTitle')),
          const SizedBox(height: 8),
          Labeled(
            label: t('editor.font'),
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              value: kFonts.contains(s.titleFont) ? s.titleFont : kFonts.first,
              dropdownColor: AppColors.panelHi,
              items: kFonts
                  .map((f) => DropdownMenuItem(
                        value: f,
                        child: Text(f,
                            style: TextStyle(
                                fontFamily: fontFamily(f),
                                fontFamilyFallback: const ['NotoSansMyanmar'],
                                fontSize: 13)),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null)
                  ctrl.updateStyle((st) => st.copyWith(titleFont: v));
              },
            ),
          ),
          const SizedBox(height: 8),
          Labeled(
            label: t('editor.size'),
            trailing: MonoLabel(s.titleSize.toStringAsFixed(0),
                color: AppColors.textDim),
            child: Slider(
              value: s.titleSize.clamp(24.0, 110.0),
              min: 24,
              max: 110,
              divisions: 43,
              onChanged: (v) => ctrl.updateStyle(
                  (st) => st.copyWith(titleSize: v.roundToDouble())),
            ),
          ),
          Labeled(
            label: t('editor.color'),
            child: _swatchesWidget(kTextSwatches, s.titleColor,
                (c) => ctrl.updateStyle((st) => st.copyWith(titleColor: c))),
          ),
          Row(
            children: [
              Expanded(
                child: Text(t('editor.shadow'),
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.textDim)),
              ),
              Switch(
                value: s.titleShadow,
                onChanged: (v) =>
                    ctrl.updateStyle((st) => st.copyWith(titleShadow: v)),
              ),
            ],
          ),
          const Divider(),
          const SizedBox(height: 8),
          MonoLabel(t('editor.styleSub')),
          const SizedBox(height: 8),
          Labeled(
            label: t('editor.font'),
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              value: kFonts.contains(s.subtitleFont)
                  ? s.subtitleFont
                  : kFonts.first,
              dropdownColor: AppColors.panelHi,
              items: kFonts
                  .map((f) => DropdownMenuItem(
                        value: f,
                        child: Text(f,
                            style: TextStyle(
                                fontFamily: fontFamily(f),
                                fontFamilyFallback: const ['NotoSansMyanmar'],
                                fontSize: 13)),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null)
                  ctrl.updateStyle((st) => st.copyWith(subtitleFont: v));
              },
            ),
          ),
          const SizedBox(height: 8),
          Labeled(
            label: t('editor.size'),
            trailing: MonoLabel(s.subtitleSize.toStringAsFixed(0),
                color: AppColors.textDim),
            child: Slider(
              value: s.subtitleSize.clamp(12.0, 48.0),
              min: 12,
              max: 48,
              divisions: 36,
              onChanged: (v) => ctrl.updateStyle(
                  (st) => st.copyWith(subtitleSize: v.roundToDouble())),
            ),
          ),
          Labeled(
            label: t('editor.color'),
            child: _swatchesWidget(kTextSwatches, s.subtitleColor,
                (c) => ctrl.updateStyle((st) => st.copyWith(subtitleColor: c))),
          ),
          const SizedBox(height: 8),
          Labeled(
            label: t('editor.overlay'),
            trailing: MonoLabel(s.overlayOpacity.toStringAsFixed(2),
                color: AppColors.textDim),
            child: Slider(
              value: s.overlayOpacity.clamp(0.0, 0.85),
              min: 0,
              max: 0.85,
              divisions: 17,
              onChanged: (v) => ctrl.updateStyle(
                  (st) => st.copyWith(overlayOpacity: (v * 100).round() / 100)),
            ),
          ),
          Labeled(
            label: t('editor.background'),
            child: _swatchesWidget(kBgSwatches, s.background,
                (c) => ctrl.updateStyle((st) => st.copyWith(background: c))),
          ),
          const SizedBox(height: 8),
          Labeled(
            label: t('editor.opacity'),
            trailing: MonoLabel(s.backgroundOpacity.toStringAsFixed(2),
                color: AppColors.textDim),
            child: Slider(
              value: s.backgroundOpacity.clamp(0.0, 1.0),
              min: 0,
              max: 1,
              divisions: 20,
              onChanged: (v) => ctrl.updateStyle((st) =>
                  st.copyWith(backgroundOpacity: (v * 100).round() / 100)),
            ),
          ),
          Labeled(
            label: t('editor.border'),
            trailing: MonoLabel(s.borderWidth.toStringAsFixed(1),
                color: AppColors.textDim),
            child: Slider(
              value: s.borderWidth.clamp(0.0, 6.0),
              min: 0,
              max: 6,
              divisions: 12,
              onChanged: (v) => ctrl.updateStyle(
                  (st) => st.copyWith(borderWidth: (v * 2).round() / 2)),
            ),
          ),
          Labeled(
            label: t('editor.color'),
            child: _swatchesWidget(kBorderSwatches, s.borderColor,
                (c) => ctrl.updateStyle((st) => st.copyWith(borderColor: c))),
          ),
          Row(
            children: [
              Expanded(
                child: Text(t('editor.shadow'),
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.textDim)),
              ),
              Switch(
                value: s.subtitleShadow,
                onChanged: (v) =>
                    ctrl.updateStyle((st) => st.copyWith(subtitleShadow: v)),
              ),
            ],
          ),
          const Divider(),
          const SizedBox(height: 8),
          MonoLabel(t('editor.styleImage')),
          const SizedBox(height: 8),
          Labeled(
            label: t('editor.frame'),
            child: Wrap(
              spacing: 8,
              children: [
                for (final entry in const [
                  ['none', 'editor.frameNone'],
                  ['inset', 'editor.frameInset'],
                  ['full', 'editor.frameFull'],
                ])
                  ChoiceChip(
                    label: Text(t(entry[1])),
                    selected: im.frame == entry[0],
                    onSelected: (_) => ctrl
                        .updateImageStyle((st) => st.copyWith(frame: entry[0])),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Labeled(
            label: t('editor.border'),
            trailing: MonoLabel(im.borderWidth.toStringAsFixed(1),
                color: AppColors.textDim),
            child: Slider(
              value: im.borderWidth.clamp(0.0, 8.0),
              min: 0,
              max: 8,
              divisions: 16,
              onChanged: (v) => ctrl.updateImageStyle(
                  (st) => st.copyWith(borderWidth: (v * 2).round() / 2)),
            ),
          ),
          Labeled(
            label: t('editor.color'),
            child: _swatchesWidget(
                kBorderSwatches,
                im.borderColor,
                (c) =>
                    ctrl.updateImageStyle((st) => st.copyWith(borderColor: c))),
          ),
          const SizedBox(height: 8),
          Labeled(
            label: t('editor.shadow'),
            trailing: MonoLabel(im.shadow.toStringAsFixed(2),
                color: AppColors.textDim),
            child: Slider(
              value: im.shadow.clamp(0.0, 1.0),
              min: 0,
              max: 1,
              divisions: 20,
              onChanged: (v) => ctrl.updateImageStyle(
                  (st) => st.copyWith(shadow: (v * 100).round() / 100)),
            ),
          ),
          Labeled(
            label: t('editor.opacity'),
            trailing: MonoLabel(im.opacity.toStringAsFixed(2),
                color: AppColors.textDim),
            child: Slider(
              value: im.opacity.clamp(0.1, 1.0),
              min: 0.1,
              max: 1.0,
              divisions: 18,
              onChanged: (v) => ctrl.updateImageStyle(
                  (st) => st.copyWith(opacity: (v * 100).round() / 100)),
            ),
          ),
        ],
      ),
    ),
  );
}
