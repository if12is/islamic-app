import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../domain/dua_catalog.dart';

/// A square tick box, drawn here because the app has no shared checkbox: the
/// selection is what the whole library page is about, so it should read at a
/// glance and be at least a 48 px target through its row.
class DuaCheckBox extends StatelessWidget {
  const DuaCheckBox({super.key, required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return AnimatedContainer(
      duration: AppMotion.fast,
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: checked ? tokens.brand : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: checked ? tokens.brand : tokens.inkFaint,
          width: 1.6,
        ),
      ),
      child:
          checked
              ? Icon(
                Icons.check_rounded,
                size: 18,
                color: tokens.isDark ? tokens.ground : tokens.surfaceRaised,
              )
              : null,
    );
  }
}

/// One dua in a list: tick box, the text, where it is from, and a quick
/// "share just this one" button.
class DuaEntryTile extends StatefulWidget {
  const DuaEntryTile({
    super.key,
    required this.entry,
    required this.selected,
    required this.onToggle,
    required this.onShare,
  });

  final DuaEntry entry;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback onShare;

  /// Past this many characters the text is folded until asked for.
  static const int foldedAfter = 190;

  @override
  State<DuaEntryTile> createState() => _DuaEntryTileState();
}

class _DuaEntryTileState extends State<DuaEntryTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final entry = widget.entry;
    final long = entry.text.length > DuaEntryTile.foldedAfter;
    final isQuran = entry.source == DuaSource.quran;

    final text = Text(
      entry.text,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      maxLines: long && !_open ? 4 : null,
      overflow: long && !_open ? TextOverflow.ellipsis : TextOverflow.visible,
      style:
          isQuran
              ? AppTextStyles.quran(context, fontSize: 21, color: tokens.ink)
              : AppTextStyles.body(
                context,
                fontSize: 17,
                color: tokens.ink,
              ).copyWith(height: 1.95),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      child: Semantics(
        container: true,
        checked: widget.selected,
        child: AppCard(
          accent: widget.selected ? tokens.brand.withValues(alpha: 0.10) : null,
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.sm,
          ),
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onToggle();
          },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 6, end: 12),
                child: DuaCheckBox(checked: widget.selected),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    text,
                    if (long)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _open = !_open),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              context.tr(
                                _open ? 'dua_share_less' : 'dua_share_more',
                              ),
                              style: AppTextStyles.caption(
                                context,
                                color: tokens.brand,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.count > 1
                                ? '${entry.reference}  ·  \u2066×${localizeDigits(context, '${entry.count}')}\u2069'
                                : entry.reference,
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.start,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption(
                              context,
                              color: tokens.inkMuted,
                            ),
                          ),
                        ),
                        AppIconButton(
                          icon: Icons.ios_share_rounded,
                          tooltip: context.tr('dua_share_item'),
                          flat: true,
                          onPressed: widget.onShare,
                        ),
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
