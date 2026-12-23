import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/data_saver.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../quran/data/services/audio_download_service.dart';
import '../../../quran/data/services/quran_enc_library.dart';
import '../../../quran/data/services/tilawa_store.dart';
import '../widgets/staggered_entrance.dart';

/// What the app is keeping, and what can go.
///
/// Every row says how much space it is using and what is lost by clearing it.
/// "Clear cache" with no number behind it is a button people either never
/// press or press and then regret.
class StoragePage extends StatefulWidget {
  const StoragePage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const StoragePage()));
  }

  @override
  State<StoragePage> createState() => _StoragePageState();
}

/// One thing taking up room.
class _StorageItem {
  const _StorageItem({
    required this.titleKey,
    required this.descriptionKey,
    required this.bytes,
    required this.icon,
    required this.clear,
    this.countLabel,
  });

  final String titleKey;
  final String descriptionKey;
  final int bytes;
  final IconData icon;
  final Future<void> Function() clear;

  /// "12 surahs", when a count says more than a size does.
  final String? countLabel;
}

class _StoragePageState extends State<StoragePage> {
  final AudioDownloadService _audio = AudioDownloadService();

  List<_StorageItem> _items = const [];
  bool _loading = true;
  bool _dataSaver = DataSaver.isEnabled;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  Future<void> _measure() async {
    setState(() => _loading = true);

    final items = <_StorageItem>[];

    // Downloaded recitations, which is nearly always the biggest thing here.
    final downloads = await _audio.listDownloads();
    items.add(
      _StorageItem(
        titleKey: 'storage_audio',
        descriptionKey: 'storage_audio_desc',
        icon: Icons.headphones_outlined,
        bytes: downloads.fold(0, (sum, item) => sum + item.bytes),
        countLabel: '${downloads.length}',
        clear: _audio.deleteAll,
      ),
    );

    // The recitation listener's models, which are large and easy to forget.
    final listenerBytes = await TilawaStore.installedSize();
    items.add(
      _StorageItem(
        titleKey: 'storage_models',
        descriptionKey: 'storage_models_desc',
        icon: Icons.mic_none,
        bytes: listenerBytes,
        countLabel: listenerBytes > 0 ? '1' : '0',
        clear: TilawaStore.remove,
      ),
    );

    // The tafsir the reader has fetched. Text, so small — but it is the one
    // cache clearing actually costs something, because it is fetched per surah.
    items.add(
      _StorageItem(
        titleKey: 'storage_tafsir',
        descriptionKey: 'storage_tafsir_desc',
        icon: Icons.menu_book_outlined,
        bytes:
            await _boxBytes('tafsir_cache') +
            await QuranEncLibrary().installedBytes(),
        clear: () async {
          await _clearBox('tafsir_cache');
          await QuranEncLibrary().removeAll();
        },
      ),
    );

    if (!mounted) {
      return;
    }
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  /// Hive reports no size of its own, so this is the box file on disk.
  ///
  /// In a browser there is no file — the box lives in IndexedDB — so this
  /// reports nothing rather than guessing, and the row shows 0 B.
  Future<int> _boxBytes(String name) async {
    if (kIsWeb) {
      return 0;
    }
    try {
      final box =
          Hive.isBoxOpen(name)
              ? Hive.box<Map>(name)
              : await Hive.openBox<Map>(name);
      final path = box.path;
      if (path == null) {
        return 0;
      }
      final file = File(path);
      return file.existsSync() ? await file.length() : 0;
    } catch (e) {
      AppLogger.warning('Could not measure $name: $e');
      return 0;
    }
  }

  Future<void> _clearBox(String name) async {
    final box =
        Hive.isBoxOpen(name)
            ? Hive.box<Map>(name)
            : await Hive.openBox<Map>(name);
    await box.clear();
    // clear() empties the entries but leaves the file at its high-water mark
    // until Hive compacts it, which would make the row still read megabytes.
    await box.compact();
  }

  Future<void> _confirmClear(_StorageItem item) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: context.tr(item.titleKey),
      message: context.tr('storage_clear_body'),
      confirmLabel: context.tr('storage_clear'),
      destructive: true,
    );

    if (!confirmed) {
      return;
    }
    await item.clear();
    await _measure();
    if (mounted) {
      AppToast.show(
        context,
        context.tr(item.titleKey),
        type: AppToastType.success,
        icon: Icons.delete_sweep_rounded,
      );
    }
  }

  /// The slice colours, in the order of the rows — brand, gold, then a quiet
  /// neutral. Colour is only ever a second cue: every slice is also named in
  /// the row beside it.
  List<Color> _sliceColors(AppTokens tokens) => [
    tokens.brand,
    tokens.gold,
    tokens.inkFaint,
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final total = _items.fold(0, (sum, item) => sum + item.bytes);
    final colors = _sliceColors(tokens);

    return AppScaffold(
      title: 'storage',
      showBack: true,
      body:
          _loading
              ? const Center(child: AppProgress.circular(size: 30))
              : Builder(
                builder:
                    (context) => ListView(
                      padding: AppScaffold.scrollPaddingOf(context),
                      children: [
                        StaggeredEntrance(
                          index: 0,
                          child: Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.lg,
                            ),
                            child: _UsageCard(
                              total: total,
                              items: _items,
                              colors: colors,
                            ),
                          ),
                        ),
                        StaggeredEntrance(
                          index: 1,
                          child: AppSettingsSection(
                            header: context.tr('storage_kept'),
                            children: [
                              for (var i = 0; i < _items.length; i++)
                                _row(
                                  _items[i],
                                  tokens,
                                  colors[i % colors.length],
                                ),
                            ],
                          ),
                        ),
                        StaggeredEntrance(
                          index: 2,
                          child: AppSettingsSection(
                            header: context.tr('data_saver'),
                            footer:
                                _dataSaver
                                    ? AppLocalizations.translate(
                                      Localizations.localeOf(
                                        context,
                                      ).languageCode,
                                      'data_saver_warn',
                                      replacements: {
                                        'mb': '${DataSaver.warnMegabytes}',
                                      },
                                    )
                                    : context.tr('data_saver_desc'),
                            children: [
                              AppSwitchTile(
                                icon: Icons.data_saver_on_rounded,
                                value: _dataSaver,
                                onChanged: (value) async {
                                  await DataSaver.setEnabled(value);
                                  if (mounted) {
                                    setState(() => _dataSaver = value);
                                  }
                                },
                                title: context.tr('data_saver'),
                                subtitle: context.tr('data_saver_what'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
              ),
    );
  }

  Widget _row(_StorageItem item, AppTokens tokens, Color dot) {
    final empty = item.bytes == 0;

    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AppIconTile(item.icon, role: AppIconRole.row),
                PositionedDirectional(
                  top: -2,
                  end: -2,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: dot,
                      shape: BoxShape.circle,
                      border: Border.all(color: tokens.surface, width: 2),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(item.titleKey),
                    style: AppTextStyles.body(
                      context,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: tokens.ink,
                    ),
                  ),
                  Text(
                    context.tr(item.descriptionKey),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  AudioDownloadService.formatBytes(item.bytes),
                  textDirection: TextDirection.ltr,
                  style: AppTextStyles.body(
                    context,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: empty ? tokens.inkFaint : tokens.ink,
                  ),
                ),
                if (!empty)
                  InkWell(
                    onTap: () => _confirmClear(item),
                    borderRadius: AppRadii.pillAll,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: 44,
                        minWidth: 48,
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(
                          context.tr('storage_clear'),
                          style: AppTextStyles.caption(
                            context,
                            fontSize: 13,
                            color: tokens.danger,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The total, and what it is made of, as one proportional bar that grows into
/// place. A bar with nothing in it (a fresh install) shows an empty track.
class _UsageCard extends StatelessWidget {
  const _UsageCard({
    required this.total,
    required this.items,
    required this.colors,
  });

  final int total;
  final List<_StorageItem> items;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return AppCard(
      corners: true,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIconTile(
                Icons.donut_large_rounded,
                role: AppIconRole.card,
                tone: AppIconTone.accent,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  context.tr('storage_total_desc'),
                  style: AppTextStyles.caption(context, color: tokens.inkMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            AudioDownloadService.formatBytes(total),
            textDirection: TextDirection.ltr,
            style: AppTextStyles.display(
              context,
              fontSize: 40,
              fontWeight: FontWeight.w700,
              color: tokens.ink,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduce ? 1 : 0, end: 1),
            duration: reduce ? Duration.zero : AppMotion.slow * 2,
            curve: Curves.easeOutCubic,
            builder:
                (context, t, _) => ClipRRect(
                  borderRadius: AppRadii.pillAll,
                  child: SizedBox(
                    height: 12,
                    child: Row(
                      children: [
                        for (var i = 0; i < items.length; i++)
                          if (items[i].bytes > 0 && total > 0)
                            Expanded(
                              flex: (items[i].bytes * 1000 / total).ceil(),
                              child: FractionallySizedBox(
                                alignment: AlignmentDirectional.centerStart,
                                widthFactor: t,
                                child: Container(
                                  margin: const EdgeInsetsDirectional.only(
                                    end: 2,
                                  ),
                                  color: colors[i % colors.length],
                                ),
                              ),
                            ),
                        if (total == 0)
                          Expanded(
                            child: ColoredBox(
                              color: tokens.groundAlt,
                              child: const SizedBox.expand(),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
          ),
        ],
      ),
    );
  }
}
