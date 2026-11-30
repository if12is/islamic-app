import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/follow_up_reminders.dart';
import '../../../../core/services/friday_progress.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../data/salawat_store.dart';
import '../../domain/salawat_forms.dart';
import '../widgets/azkar_motion.dart';
import '../widgets/tasbeeh_dial.dart';

/// A counter for the prayer upon the Prophet ﷺ, with the wording in front of
/// you rather than left to memory.
///
/// The count is a record, not a target. No number here unlocks anything, and
/// the screen sets no goal — the narration promises tenfold for one, which is
/// already the whole point.
class SalawatPage extends StatefulWidget {
  const SalawatPage({super.key});

  @override
  State<SalawatPage> createState() => _SalawatPageState();
}

class _SalawatPageState extends State<SalawatPage> {
  SharedPreferences? _prefs;
  SalawatForm _form = SalawatForms.all.first;
  int _total = 0;
  int _today = 0;

  bool get _isFriday => DateTime.now().weekday == DateTime.friday;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) {
      return;
    }
    setState(() {
      _prefs = prefs;
      _form = SalawatForms.byId(SalawatStore.formId(prefs));
      _total = SalawatStore.total(prefs);
      _today = SalawatStore.today(prefs);
    });
  }

  Future<void> _count() async {
    HapticFeedback.lightImpact();
    final prefs = _prefs;
    final next =
        prefs == null ? _total + 1 : await SalawatStore.increment(prefs);

    if (prefs != null) {
      // On a Friday, reaching the day's count ends the day's reminders.
      await FollowUpReminders.salawatCounted(prefs);
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _total = next;
      _today++;
    });
    if (next % 100 == 0) {
      HapticFeedback.heavyImpact();
    }
  }

  Future<void> _chooseForm(SalawatForm form) async {
    if (form.id == _form.id) {
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _form = form);
    final prefs = _prefs;
    if (prefs != null) {
      await SalawatStore.setFormId(prefs, form.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    var step = 0;
    Widget section(Widget child) => StaggerIn(index: step++, child: child);

    return AppScaffold(
      showBack: true,
      titleWidget: Text(
        context.tr('salawat'),
        style: AppTextStyles.display(context, fontSize: 18, color: tokens.ink),
      ),
      body: ListView(
        padding: AppScaffold.scrollPaddingOf(context),
        children: [
          section(_virtueCard(context, tokens)),
          if (_isFriday)
            section(
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: _fridayCard(context, tokens),
              ),
            ),
          const SizedBox(height: AppSpacing.xl),

          section(_counter(context, tokens)),
          const SizedBox(height: AppSpacing.xl),

          section(
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('salawat_forms'),
                    style: AppTextStyles.display(
                      context,
                      fontSize: 19,
                      color: tokens.ink,
                    ),
                  ),
                  Text(
                    context.tr('salawat_forms_desc'),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final form in SalawatForms.all) ...[
            _formCard(context, tokens, form),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }

  Widget _virtueCard(BuildContext context, AppTokens tokens) {
    return AppCard(
      corners: true,
      child: Column(
        children: [
          Text(
            SalawatForms.virtueAr,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppTextStyles.quran(context, fontSize: 20),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            SalawatForms.virtueSourceAr,
            style: AppTextStyles.caption(
              context,
              fontSize: 12,
              color: tokens.goldInk,
            ),
          ),
        ],
      ),
    );
  }

  Widget _fridayCard(BuildContext context, AppTokens tokens) {
    return AppCard(
      accent: tokens.brand.withValues(alpha: tokens.isDark ? 0.18 : 0.10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            SalawatForms.fridayAr,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppTextStyles.body(context, fontSize: 15.5),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            SalawatForms.fridaySourceAr,
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(
              context,
              fontSize: 12,
              color: tokens.brand,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          // The Friday reminders need a point at which to stop; this says
          // where it is, so the count is not a mystery that silences them.
          Text(
            AppLocalizations.translate(
              Localizations.localeOf(context).languageCode,
              'salawat_friday_goal',
              replacements: {
                'goal': _digits(context, FridayProgress.salawatGoal),
              },
            ),
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(
              context,
              fontSize: 12,
              color: tokens.inkMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _counter(BuildContext context, AppTokens tokens) {
    final ink = TasbeehDial.onJewel(tokens);

    return Column(
      children: [
        AnimatedSwitcher(
          duration: AppMotion.base,
          child: Text(
            _form.textAr,
            key: ValueKey(_form.id),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppTextStyles.quran(
              context,
              fontSize: 22,
              color: tokens.ink,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        TasbeehDial(
          value: _today,
          beads: 10,
          litBeads: (_today % 100) ~/ 10,
          milestone: (previous, current) => current % 100 == 0,
          onTap: _count,
          semanticLabel:
              '${context.tr('salawat_today')} ${_digits(context, _today)}',
          centre: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr('salawat_today'),
                style: AppTextStyles.caption(
                  context,
                  fontSize: 12,
                  color: ink.withValues(alpha: 0.78),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder:
                      (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween(begin: 0.7, end: 1.0).animate(animation),
                          child: child,
                        ),
                      ),
                  child: Text(
                    _digits(context, _today),
                    key: ValueKey(_today),
                    style: TextStyle(
                      fontFamily: AppTextStyles.displayFamily,
                      fontSize: 48,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          '${context.tr('salawat_total')}: ${_digits(context, _total)}',
          style: AppTextStyles.body(
            context,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: tokens.ink,
          ),
        ),
        Text(
          context.tr('azkar_salawat_tap'),
          style: AppTextStyles.caption(context, color: tokens.inkMuted),
        ),
      ],
    );
  }

  Widget _formCard(BuildContext context, AppTokens tokens, SalawatForm form) {
    final selected = form.id == _form.id;

    return SpringPress(
      pressedScale: 0.98,
      child: AppCard(
        onTap: () => _chooseForm(form),
        accent: selected ? tokens.brand.withValues(alpha: 0.11) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AnimatedSwitcher(
                  duration: AppMotion.fast,
                  child: Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    key: ValueKey(selected),
                    size: 22,
                    color: selected ? tokens.brand : tokens.inkFaint,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        form.sourceAr,
                        style: AppTextStyles.caption(
                          context,
                          fontSize: 12,
                          color: tokens.goldInk,
                        ),
                      ),
                      if (selected)
                        Text(
                          context.tr('azkar_form_active'),
                          style: AppTextStyles.caption(
                            context,
                            fontSize: 11.5,
                            color: tokens.brand,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              form.textAr,
              textDirection: TextDirection.rtl,
              style: AppTextStyles.quran(context, fontSize: 18),
            ),
            if (form.noteAr != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                form.noteAr!,
                textDirection: TextDirection.rtl,
                style: AppTextStyles.caption(context, color: tokens.inkMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _digits(BuildContext context, int value) =>
      localizeDigits(context, '$value');
}
