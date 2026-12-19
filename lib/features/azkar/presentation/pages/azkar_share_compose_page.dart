import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/custom_loader.dart';
import '../../domain/azkar_share_copy.dart';
import '../../domain/azkar_share_set.dart';
import '../../domain/dua_catalog.dart';
import '../../domain/share_selection.dart';
import '../providers/dua_share_providers.dart';
import '../widgets/azkar_empty_state.dart';
import 'azkar_share_page.dart';
import 'dua_share_library_page.dart';

/// Edit the lines of a card, then share it.
///
/// Two ways in. With [period] it is the reader's morning or evening card: it
/// opens on the built-in set, every change is saved, and "reset" brings the
/// default back. Without, it is a one-off card built from ticked duas
/// ([initialIds]) with its own [initialTitle], and nothing is saved.
class AzkarShareComposePage extends ConsumerStatefulWidget {
  const AzkarShareComposePage({
    super.key,
    this.period,
    this.initialIds = const [],
    this.initialTitle = '',
  });

  final AzkarSharePeriod? period;
  final List<String> initialIds;
  final String initialTitle;

  @override
  ConsumerState<AzkarShareComposePage> createState() =>
      _AzkarShareComposePageState();
}

class _AzkarShareComposePageState extends ConsumerState<AzkarShareComposePage> {
  late ShareSelection _local = ShareSelection(widget.initialIds);
  late final TextEditingController _title = TextEditingController(
    text:
        widget.period != null
            ? AzkarShareCopy.title(widget.period!)
            : widget.initialTitle,
  );

  AzkarSharePeriod? get _period => widget.period;

  ShareSelection get _selection =>
      _period == null ? _local : ref.read(periodShareProvider(_period!));

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _commit(ShareSelection next) {
    final period = _period;
    if (period == null) {
      setState(() => _local = next);
    } else {
      ref.read(periodShareProvider(period).notifier).update(next);
    }
  }

  Future<void> _add(DuaCatalog catalog) async {
    final current = ShareSelection([
      for (final entry in catalog.resolve(_selection.ids)) entry.id,
    ]);
    final picked = await Navigator.of(context).push<ShareSelection>(
      MaterialPageRoute<ShareSelection>(
        builder: (_) => DuaShareLibraryPage(pickFrom: current),
      ),
    );
    if (picked == null || !mounted) {
      return;
    }
    // Keep the lines already on the card where they are; new ones go at the
    // end, in the order they were ticked.
    var next = current;
    for (final id in picked.ids) {
      next = next.add(id);
    }
    for (final id in current.ids) {
      if (!picked.contains(id)) {
        next = next.remove(id);
      }
    }
    _commit(next);
  }

  Future<void> _reset() async {
    final period = _period;
    if (period == null) {
      return;
    }
    final ok = await AppDialog.confirm(
      context: context,
      title: context.tr('dua_share_reset_title'),
      message: context.tr('dua_share_reset_body'),
      confirmLabel: context.tr('dua_share_reset'),
    );
    if (!ok || !mounted) {
      return;
    }
    await ref.read(periodShareProvider(period).notifier).reset();
    if (mounted) {
      _title.text = AzkarShareCopy.title(period);
    }
  }

  void _share(List<DuaEntry> entries) {
    final title = _title.text.trim();
    final fallback = _period != null ? AzkarShareCopy.title(_period!) : 'أدعية';
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => AzkarSharePage(
              set: AzkarShareSet(
                title: title.isEmpty ? fallback : title,
                period: _period,
                items: [for (final entry in entries) entry.toShareable()],
              ),
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(duaCatalogProvider);
    final period = _period;
    // Watch so the list redraws when the saved card changes.
    final saved =
        period == null ? null : ref.watch(periodShareProvider(period));
    final customised =
        period != null &&
        saved != null &&
        !saved.sameAs(ref.read(periodShareProvider(period).notifier).defaults);

    return AppScaffold(
      title: 'dua_share_compose_title',
      showBack: true,
      actions: [
        if (customised)
          AppIconButton(
            icon: Icons.restart_alt_rounded,
            tooltip: context.tr('dua_share_reset'),
            onPressed: _reset,
          ),
      ],
      body: catalogAsync.when(
        loading: () => const Center(child: CustomLoader()),
        error:
            (error, stack) => AzkarEmptyState(
              message: context.tr('dua_share_load_failed'),
              icon: Icons.menu_book_outlined,
            ),
        data: (catalog) => _body(context, catalog, customised),
      ),
    );
  }

  Widget _body(BuildContext context, DuaCatalog catalog, bool customised) {
    final tokens = context.tokens;
    final selection =
        _period == null ? _local : ref.watch(periodShareProvider(_period!));
    final entries = catalog.resolve(selection.ids);
    final shareables = [for (final entry in entries) entry.toShareable()];
    final tooLong = ShareLength.tooLong(shareables);
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.sm,
            AppSpacing.page,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.xs,
                  bottom: AppSpacing.xs,
                ),
                child: Text(
                  context.tr('dua_share_card_title'),
                  style: AppTextStyles.caption(
                    context,
                    color: tokens.inkMuted,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              AppTextField(
                controller: _title,
                hintText: context.tr('dua_share_card_title'),
                textInputAction: TextInputAction.done,
                maxLines: 1,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${context.tr('dua_share_n_items').replaceAll('{n}', localizeDigits(context, '${entries.length}'))}'
                '${_period != null ? '  ·  ${context.tr(customised ? 'dua_share_customised' : 'dua_share_default')}' : ''}',
                style: AppTextStyles.caption(
                  context,
                  color: tokens.inkMuted,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
              if (entries.length > 1)
                Text(
                  context.tr('dua_share_drag'),
                  style: AppTextStyles.caption(context, color: tokens.inkFaint),
                ),
              if (tooLong) ...[
                const SizedBox(height: AppSpacing.sm),
                HintPill(
                  text: context.tr('dua_share_too_long'),
                  icon: Icons.info_outline_rounded,
                  tone: HintTone.accent,
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child:
              entries.isEmpty
                  ? AzkarEmptyState(
                    message: context.tr('dua_share_empty'),
                    hint: context.tr('dua_share_empty_hint'),
                    icon: Icons.playlist_add_rounded,
                  )
                  : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page,
                      AppSpacing.xs,
                      AppSpacing.page,
                      AppSpacing.md,
                    ),
                    itemCount: entries.length,
                    proxyDecorator:
                        (child, index, animation) =>
                            Material(color: Colors.transparent, child: child),
                    onReorderItem: (oldIndex, newIndex) {
                      HapticFeedback.selectionClick();
                      final moved = ShareSelection([
                        for (final entry in entries) entry.id,
                      ]).move(oldIndex, newIndex);
                      _commit(moved);
                    },
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      return _ComposeRow(
                        key: ValueKey(entry.id),
                        index: index,
                        entry: entry,
                        onRemove: () {
                          _commit(
                            ShareSelection([
                              for (final item in entries)
                                if (item.id != entry.id) item.id,
                            ]),
                          );
                        },
                      );
                    },
                  ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.sm,
            AppSpacing.page,
            AppSpacing.md + bottom,
          ),
          child: Row(
            children: [
              Expanded(
                child: AppGlassButton(
                  expand: true,
                  icon: Icons.add_rounded,
                  label: context.tr('dua_share_add_more'),
                  onPressed: () => _add(catalog),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: AppGlassButton(
                  expand: true,
                  style: AppButtonStyle.primary,
                  icon: Icons.ios_share_rounded,
                  label: context.tr('dua_share_share_card'),
                  onPressed: entries.isEmpty ? null : () => _share(entries),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ComposeRow extends StatelessWidget {
  const _ComposeRow({
    super.key,
    required this.index,
    required this.entry,
    required this.onRemove,
  });

  final int index;
  final DuaEntry entry;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isQuran = entry.source == DuaSource.quran;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.xs,
          AppSpacing.sm,
          AppSpacing.xs,
          AppSpacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Semantics(
                label: context.tr('dua_share_drag'),
                child: SizedBox(
                  width: 44,
                  height: 48,
                  child: Icon(
                    Icons.drag_indicator_rounded,
                    color: tokens.inkFaint,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    entry.text,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style:
                        isQuran
                            ? AppTextStyles.quran(
                              context,
                              fontSize: 19,
                              color: tokens.ink,
                            )
                            : AppTextStyles.body(
                              context,
                              fontSize: 16,
                              color: tokens.ink,
                            ).copyWith(height: 1.85),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.count > 1
                        ? '${entry.reference}  ·  \u2066×${localizeDigits(context, '${entry.count}')}\u2069'
                        : entry.reference,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            AppIconButton(
              icon: Icons.close_rounded,
              tooltip: context.tr('dua_share_remove'),
              flat: true,
              onPressed: onRemove,
            ),
          ],
        ),
      ),
    );
  }
}
