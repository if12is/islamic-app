import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassDatePicker, GlassSurfaceStyle;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../widgets/staggered_entrance.dart';
import '../../domain/zakat_calculator.dart';

/// Work out the zakat due on wealth, with the arithmetic left showing.
///
/// The prices are typed in rather than fetched. Gold moves daily and differs
/// by market; an app that quietly used yesterday's figure would hand someone a
/// number they might pay against, which is not a thing to be casual about.
class ZakatPage extends StatefulWidget {
  const ZakatPage({super.key});

  @override
  State<ZakatPage> createState() => _ZakatPageState();
}

class _ZakatPageState extends State<ZakatPage> {
  static const String _prefix = 'zakat_';

  final Map<String, TextEditingController> _fields = {
    for (final key in const [
      'cash',
      'savings',
      'goldGrams',
      'silverGrams',
      'businessGoods',
      'receivables',
      'debts',
      'goldPrice',
      'silverPrice',
    ])
      key: TextEditingController(),
  };

  NisabBasis _basis = NisabBasis.silver;
  DateTime? _hawlStart;
  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) {
      return;
    }
    setState(() {
      _prefs = prefs;
      for (final entry in _fields.entries) {
        final saved = prefs.getDouble('$_prefix${entry.key}');
        if (saved != null && saved != 0) {
          entry.value.text = _trim(saved);
        }
      }
      _basis =
          prefs.getString('${_prefix}basis') == NisabBasis.gold.name
              ? NisabBasis.gold
              : NisabBasis.silver;
      final start = prefs.getInt('${_prefix}hawlStart');
      _hawlStart =
          start == null ? null : DateTime.fromMillisecondsSinceEpoch(start);
    });
  }

  Future<void> _save() async {
    final prefs = _prefs;
    if (prefs == null) {
      return;
    }
    for (final entry in _fields.entries) {
      await prefs.setDouble('$_prefix${entry.key}', _value(entry.key));
    }
    await prefs.setString('${_prefix}basis', _basis.name);
  }

  double _value(String key) =>
      double.tryParse(_fields[key]!.text.trim().replaceAll(',', '')) ?? 0;

  static String _trim(double value) =>
      value == value.roundToDouble()
          ? value.toStringAsFixed(0)
          : value.toString();

  ZakatAssets get _assets => ZakatAssets(
    cash: _value('cash'),
    savings: _value('savings'),
    goldGrams: _value('goldGrams'),
    silverGrams: _value('silverGrams'),
    businessGoods: _value('businessGoods'),
    receivables: _value('receivables'),
    debts: _value('debts'),
  );

  MetalPrices get _prices => MetalPrices(
    goldPerGram: _value('goldPrice'),
    silverPerGram: _value('silverPrice'),
  );

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final prices = _prices;
    final result = ZakatCalculator.calculate(
      assets: _assets,
      prices: prices,
      basis: _basis,
    );

    return AppScaffold(
      title: 'zakat',
      showBack: true,
      body: Builder(
        builder:
            (context) => ListView(
              padding: AppScaffold.scrollPaddingOf(context),
              children: [
                StaggeredEntrance(
                  index: 0,
                  child: _disclaimer(context, tokens),
                ),
                const SizedBox(height: AppSpacing.lg),

                StaggeredEntrance(
                  index: 1,
                  child: AppSettingsSection(
                    header: context.tr('zakat_prices'),
                    footer: context.tr('zakat_prices_desc'),
                    children: [
                      _field(
                        context,
                        'goldPrice',
                        'zakat_gold_price',
                        Icons.monetization_on_outlined,
                      ),
                      _field(
                        context,
                        'silverPrice',
                        'zakat_silver_price',
                        Icons.monetization_on_outlined,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: _basisSelector(context),
                      ),
                    ],
                  ),
                ),

                StaggeredEntrance(
                  index: 2,
                  child: AppSettingsSection(
                    header: context.tr('zakat_assets'),
                    children: [
                      _field(
                        context,
                        'cash',
                        'zakat_cash',
                        Icons.payments_outlined,
                      ),
                      _field(
                        context,
                        'savings',
                        'zakat_savings',
                        Icons.savings_outlined,
                      ),
                      _field(
                        context,
                        'goldGrams',
                        'zakat_gold_grams',
                        Icons.diamond_outlined,
                      ),
                      _field(
                        context,
                        'silverGrams',
                        'zakat_silver_grams',
                        Icons.circle_outlined,
                      ),
                      _field(
                        context,
                        'businessGoods',
                        'zakat_business',
                        Icons.inventory_2_outlined,
                      ),
                      _field(
                        context,
                        'receivables',
                        'zakat_receivables',
                        Icons.call_received_rounded,
                      ),
                    ],
                  ),
                ),

                StaggeredEntrance(
                  index: 3,
                  child: AppSettingsSection(
                    header: context.tr('zakat_debts'),
                    footer: context.tr('zakat_debts_desc'),
                    children: [
                      _field(
                        context,
                        'debts',
                        'zakat_debts_amount',
                        Icons.call_made_rounded,
                      ),
                    ],
                  ),
                ),

                StaggeredEntrance(
                  index: 4,
                  child: _resultCard(context, tokens, result, prices),
                ),
                const SizedBox(height: AppSpacing.lg),
                StaggeredEntrance(index: 5, child: _hawlCard(context, tokens)),
              ],
            ),
      ),
    );
  }

  Widget _disclaimer(BuildContext context, AppTokens tokens) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: tokens.gold.withValues(alpha: 0.13),
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: tokens.gold.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.balance_rounded, size: 20, color: tokens.goldInk),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              context.tr('zakat_disclaimer'),
              style: AppTextStyles.caption(context, color: tokens.ink),
            ),
          ),
        ],
      ),
    );
  }

  /// A labelled number field, one row of a grouped section.
  Widget _field(
    BuildContext context,
    String key,
    String labelKey,
    IconData icon,
  ) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.xs,
              bottom: AppSpacing.xs + 2,
            ),
            child: Text(
              context.tr(labelKey),
              style: AppTextStyles.caption(
                context,
                fontSize: 12.5,
                color: tokens.inkMuted,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          AppTextField(
            controller: _fields[key],
            prefixIcon: icon,
            hintText: '0',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              setState(() {});
              _save();
            },
          ),
        ],
      ),
    );
  }

  Widget _basisSelector(BuildContext context) {
    return PillSelector<NisabBasis>(
      compact: true,
      scrollable: false,
      value: _basis,
      onChanged: (value) {
        setState(() => _basis = value);
        _save();
      },
      options: [
        PillOption(
          value: NisabBasis.silver,
          label: context.tr('zakat_basis_silver'),
        ),
        PillOption(
          value: NisabBasis.gold,
          label: context.tr('zakat_basis_gold'),
        ),
      ],
    );
  }

  Widget _resultCard(
    BuildContext context,
    AppTokens tokens,
    ZakatResult result,
    MetalPrices prices,
  ) {
    if (!prices.isComplete) {
      return AppCard(
        child: Row(
          children: [
            const AppIconTile(
              Icons.hourglass_empty_rounded,
              role: AppIconRole.row,
              tone: AppIconTone.neutral,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                context.tr('zakat_need_prices'),
                style: AppTextStyles.caption(context, color: tokens.inkMuted),
              ),
            ),
          ],
        ),
      );
    }

    final amount = result.isDue ? result.due : result.shortfall;
    final ratio =
        result.nisab <= 0
            ? 0.0
            : (result.netWealth / result.nisab).clamp(0.0, 1.0).toDouble();

    return AppCard(
      corners: true,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(result.isDue ? 'zakat_due' : 'zakat_not_due'),
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
          const SizedBox(height: AppSpacing.xs),
          // The figure counts up to its value, so a change in any field is
          // seen as a change in the answer.
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: amount),
            duration:
                MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.slow,
            curve: AppMotion.enter,
            builder:
                (context, value, _) => Text(
                  _money(value),
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: AppTextStyles.display(
                    context,
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    color: result.isDue ? tokens.brand : tokens.inkMuted,
                  ),
                ),
          ),
          if (!result.isDue) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              context.tr('zakat_shortfall'),
              textAlign: TextAlign.center,
              style: AppTextStyles.caption(context, color: tokens.inkFaint),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          // Net wealth against the threshold.
          AppProgress.linear(value: ratio, height: 8, minWidth: 100),
          const SizedBox(height: AppSpacing.lg),
          Divider(height: 1, color: tokens.line.withValues(alpha: 0.6)),
          const SizedBox(height: AppSpacing.md),

          // The working, so the number is checkable rather than magic.
          _line(context, 'zakat_total_assets', _money(result.totalAssets)),
          _line(context, 'zakat_debts_amount', '−${_money(_value('debts'))}'),
          _line(context, 'zakat_net', _money(result.netWealth), bold: true),
          _line(context, 'zakat_nisab', _money(result.nisab)),
          _line(context, 'zakat_rate', '٢٫٥٪'),
        ],
      ),
    );
  }

  Widget _line(
    BuildContext context,
    String labelKey,
    String value, {
    bool bold = false,
  }) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.tr(labelKey),
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ),
          Text(
            value,
            textDirection: TextDirection.ltr,
            style: AppTextStyles.body(
              context,
              fontSize: 14,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: tokens.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _hawlCard(BuildContext context, AppTokens tokens) {
    final start = _hawlStart;
    final left = start == null ? null : ZakatCalculator.daysUntilHawl(start);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppIconTile(
                Icons.event_repeat_rounded,
                role: AppIconRole.row,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  context.tr('zakat_hawl'),
                  style: AppTextStyles.display(context, fontSize: 17),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.tr('zakat_hawl_desc'),
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (start == null)
            AppGlassButton(
              label: context.tr('zakat_set_hawl'),
              icon: Icons.event_rounded,
              style: AppButtonStyle.primary,
              expand: true,
              onPressed: _pickHawlStart,
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    _daysMessage(context, start),
                    style: AppTextStyles.body(
                      context,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color:
                          left != null && left <= 0 ? tokens.brand : tokens.ink,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                AppGlassButton(
                  label: context.tr('change'),
                  onPressed: _pickHawlStart,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _daysMessage(BuildContext context, DateTime start) {
    final left = ZakatCalculator.daysUntilHawl(start);
    final language = Localizations.localeOf(context).languageCode;

    if (left <= 0) {
      return context.tr('zakat_hawl_complete');
    }
    return AppLocalizations.translate(
      language,
      'zakat_hawl_left',
      replacements: {'days': '$left'},
    );
  }

  Future<void> _pickHawlStart() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var chosen = _hawlStart ?? today;
    final months = context.tr('misc_months').split('|');
    final picked = await AppSheet.show<DateTime>(
      context: context,
      title: context.tr('zakat_hawl'),
      builder:
          (sheetContext) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassDatePicker.wheel(
                initialDateTime: chosen,
                minimumDate: DateTime(now.year - 2),
                maximumDate: today,
                monthNames: months.length == 12 ? months : null,
                tintColor: sheetContext.tokens.brand,
                surfaceStyle: GlassSurfaceStyle.solid,
                onDateTimeChanged: (value) => chosen = value,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppGlassButton(
                label: sheetContext.tr('save'),
                icon: Icons.check_rounded,
                style: AppButtonStyle.primary,
                expand: true,
                onPressed: () => Navigator.of(sheetContext).pop(chosen),
              ),
            ],
          ),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _hawlStart = picked);
    await _prefs?.setInt('${_prefix}hawlStart', picked.millisecondsSinceEpoch);
  }

  static String _money(double value) {
    final rounded = value.abs() < 0.005 ? 0.0 : value;
    return rounded
        .toStringAsFixed(2)
        .replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+\.)'),
          (match) => '${match[1]},',
        );
  }
}
