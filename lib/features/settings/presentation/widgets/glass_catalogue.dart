import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../../core/widgets/glass_style_settings_section.dart';

/// Every shared Liquid Glass widget, live, for the design gallery.
///
/// This is the catalogue `docs/GLASS_DESIGN.md` describes: change the glass
/// settings at the top and watch every component below follow.
class GlassCatalogue extends StatefulWidget {
  const GlassCatalogue({super.key});

  @override
  State<GlassCatalogue> createState() => _GlassCatalogueState();
}

class _GlassCatalogueState extends State<GlassCatalogue> {
  bool _switch = true;
  double _slider = 0.4;
  int _segment = 0;
  final Set<int> _chips = {0};
  final TextEditingController _search = TextEditingController();
  final TextEditingController _field = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
      child: Text(
        text,
        style: AppTextStyles.caption(
          context,
          fontSize: 12.5,
          color: tokens.inkMuted,
        ).copyWith(fontWeight: FontWeight.w700),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.xl),
        const GlassStyleSettingsSection(),

        label('AppGlassButton — primary · accent · glass · quiet'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            AppGlassButton(
              label: context.tr('play'),
              icon: Icons.play_arrow_rounded,
              style: AppButtonStyle.primary,
              onPressed: () {},
            ),
            AppGlassButton(
              label: context.tr('bookmarks'),
              icon: Icons.bookmark_rounded,
              style: AppButtonStyle.accent,
              onPressed: () {},
            ),
            AppGlassButton(label: context.tr('retry'), onPressed: () {}),
            AppGlassButton(
              label: context.tr('cancel'),
              style: AppButtonStyle.quiet,
              onPressed: () {},
            ),
            AppGlassButton(
              label: context.tr('retry'),
              loading: true,
              onPressed: () {},
            ),
          ],
        ),

        label('AppIconButton — glass · prominent · flat · badge'),
        Wrap(
          spacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppIconButton(
              icon: Icons.refresh_rounded,
              tooltip: context.tr('retry'),
              onPressed: () {},
            ),
            AppIconButton(
              icon: Icons.add_rounded,
              prominent: true,
              tooltip: context.tr('more'),
              onPressed: () {},
            ),
            AppIconButton(
              icon: Icons.bookmark_outline_rounded,
              flat: true,
              tooltip: context.tr('bookmarks'),
              onPressed: () {},
            ),
            AppIconButton(
              icon: Icons.notifications_none_rounded,
              badge: '3',
              tooltip: context.tr('settings'),
              onPressed: () {},
            ),
            AppMenuButton(
              tooltip: context.tr('more'),
              items: [
                AppMenuItem(
                  label: context.tr('copied'),
                  icon: Icons.copy_rounded,
                  onTap: () {},
                ),
                AppMenuItem(
                  label: context.tr('delete'),
                  icon: Icons.delete_outline_rounded,
                  destructive: true,
                  onTap: () {},
                ),
              ],
            ),
          ],
        ),

        label('PillSelector / AppSegmentedControl'),
        PillSelector<int>(
          value: _segment,
          onChanged: (v) => setState(() => _segment = v),
          options: [
            PillOption(value: 0, label: context.tr('surahs_tab')),
            PillOption(value: 1, label: context.tr('juz_tab')),
            PillOption(value: 2, label: context.tr('pages_tab')),
          ],
        ),

        label('AppChip'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (var i = 0; i < 3; i++)
              AppChip(
                label:
                    [
                      context.tr('surahs_tab'),
                      context.tr('juz_tab'),
                      context.tr('pages_tab'),
                    ][i],
                selected: _chips.contains(i),
                onChanged:
                    (on) => setState(() {
                      on ? _chips.add(i) : _chips.remove(i);
                    }),
              ),
          ],
        ),

        label('AppSettingsSection · AppListTile · AppSwitchTile · AppSlider'),
        AppSettingsSection(
          children: [
            AppSwitchTile(
              icon: Icons.notifications_active_outlined,
              title: context.tr('notifications'),
              value: _switch,
              onChanged: (v) => setState(() => _switch = v),
            ),
            AppListTile(
              icon: Icons.language_rounded,
              title: context.tr('language'),
              subtitle: 'العربية',
              chevron: true,
              onTap: () {},
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: AppSlider(
                value: _slider,
                onChanged: (v) => setState(() => _slider = v),
              ),
            ),
          ],
        ),

        label('AppProgress'),
        const Row(
          children: [
            AppProgress.circular(),
            SizedBox(width: AppSpacing.lg),
            Expanded(child: AppProgress.linear(value: 0.6)),
          ],
        ),

        label('GlassSearchField · AppTextField'),
        GlassSearchField(
          controller: _search,
          hintText: context.tr('search_surah_hint'),
          onVoiceSearch: () {},
        ),
        const SizedBox(height: AppSpacing.sm),
        AppTextField(
          controller: _field,
          hintText: context.tr('search_surah_hint'),
          prefixIcon: Icons.edit_outlined,
        ),

        label('GlassContainer — floating panel (use sparingly)'),
        GlassContainer(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            context.tr('design_gallery_glass'),
            style: AppTextStyles.caption(context),
          ),
        ),

        label('AppSheet · AppDialog · AppToast'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            AppGlassButton(
              label: 'AppSheet',
              onPressed:
                  () => AppSheet.show<void>(
                    context: context,
                    title: context.tr('settings'),
                    builder:
                        (_) => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppSettingsSection(
                              children: [
                                AppListTile(
                                  icon: Icons.language_rounded,
                                  title: context.tr('language'),
                                  chevron: true,
                                  onTap: () {},
                                ),
                                AppListTile(
                                  icon: Icons.notifications_none_rounded,
                                  title: context.tr('notifications'),
                                  chevron: true,
                                  onTap: () {},
                                ),
                              ],
                            ),
                          ],
                        ),
                  ),
            ),
            AppGlassButton(
              label: 'AppDialog',
              onPressed:
                  () => AppDialog.confirm(
                    context: context,
                    title: context.tr('delete'),
                    message: context.tr('undo'),
                    destructive: true,
                    confirmLabel: context.tr('delete'),
                  ),
            ),
            AppGlassButton(
              label: 'AppToast',
              onPressed:
                  () => AppToast.show(
                    context,
                    context.tr('copied'),
                    type: AppToastType.success,
                    icon: Icons.check_rounded,
                  ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          child: Text(
            'AppCard — flat, translucent, belongs in lists',
            style: AppTextStyles.caption(context),
          ),
        ),
      ],
    );
  }
}
