import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/models/adhan_sound.dart';
import '../../../../core/models/notification_preferences.dart';
import '../../../../core/services/adhan_library.dart';
import '../../../../core/services/adhan_preview_player.dart';
import '../../../../core/services/adhan_sound_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/saved_adhan_store.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../pages/adhan_library_page.dart';

/// Which adhan plays: the bundled recordings, then every sound the user has
/// added, then the ways to add one more.
class AdhanSoundPicker extends StatefulWidget {
  const AdhanSoundPicker({
    super.key,
    required this.preferences,
    required this.onSelected,
    required this.onPreferencesChanged,
    this.forFajr = false,
    this.busy = false,
  });

  final NotificationPreferences preferences;

  /// Saves the choice for this picker's scope (all prayers, or Fajr).
  final void Function(AdhanSoundSelection selection) onSelected;

  /// Saves and reschedules when deleting a sound moves prayers off it.
  final Future<void> Function(NotificationPreferences next)
  onPreferencesChanged;

  final bool forFajr;
  final bool busy;

  @override
  State<AdhanSoundPicker> createState() => _AdhanSoundPickerState();
}

class _AdhanSoundPickerState extends State<AdhanSoundPicker> {
  SharedPreferences? _prefs;
  List<SavedAdhan> _saved = const [];
  bool _ownSoundOpen = false;

  AdhanSoundSelection get _selection =>
      widget.forFajr
          ? widget.preferences.fajrAdhanSound ?? widget.preferences.adhanSound
          : widget.preferences.adhanSound;

  @override
  void initState() {
    super.initState();
    AdhanPreviewPlayer.playing.addListener(_onPreviewChanged);
    SavedAdhanStore.revision.addListener(_reload);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void didUpdateWidget(AdhanSoundPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.preferences;
    final after = widget.preferences;
    if (before.adhanSound != after.adhanSound ||
        before.fajrAdhanSound != after.fajrAdhanSound) {
      unawaited(_sync());
    }
  }

  @override
  void dispose() {
    AdhanPreviewPlayer.playing.removeListener(_onPreviewChanged);
    SavedAdhanStore.revision.removeListener(_reload);
    super.dispose();
  }

  void _onPreviewChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _reload() {
    final prefs = _prefs;
    if (mounted && prefs != null) {
      setState(() => _saved = SavedAdhanStore.read(prefs));
    }
  }

  /// Load the list, taking in anything chosen or downloaded before it existed.
  Future<void> _sync() async {
    if (!mounted) {
      return;
    }
    final fallbackTitle = context.tr('adhan_sound_custom');
    final prefs = await SharedPreferences.getInstance();
    await AdhanLibrary.load(prefs);
    if (!mounted) {
      return;
    }
    _prefs = prefs;
    await SavedAdhanStore.adopt(prefs, [
      widget.preferences.adhanSound,
      widget.preferences.fajrAdhanSound,
      ...AdhanLibrary.installedSelections,
    ], fallbackTitle: fallbackTitle);
    _reload();
  }

  Future<void> _preview(AdhanSoundSelection target) async {
    final result = await AdhanPreviewPlayer.toggle(target);
    if (!mounted) {
      return;
    }

    final message = switch (result) {
      AdhanPreviewResult.unavailable => context.tr('preview_unavailable'),
      AdhanPreviewResult.failed => context.tr('preview_failed'),
      AdhanPreviewResult.started || AdhanPreviewResult.stopped => null,
    };
    if (message != null) {
      AppToast.show(context, message, type: AppToastType.warning);
    }
  }

  /// One id per row: every custom sound shares [AdhanSoundSelection.customId],
  /// which would make a second row look like the one already playing.
  String _previewId(SavedAdhan adhan) => 'saved_${adhan.id}';

  /// A channel that cannot be made now is made again at scheduling time.
  Future<void> _ensureChannel(AdhanSoundSelection selection) async {
    try {
      await NotificationService.ensureAdhanChannel(selection);
    } catch (e) {
      AppLogger.warning('Could not create the adhan channel: $e');
    }
  }

  Future<void> _select(AdhanSoundSelection selection) async {
    final onSelected = widget.onSelected;
    await _ensureChannel(selection);
    onSelected(selection);
  }

  /// Run a picker, keep what it returns in the list and choose it.
  Future<void> _add(Future<AdhanSoundSelection?> Function() picker) async {
    final onSelected = widget.onSelected;
    final fallbackTitle = context.tr('adhan_sound_custom');
    try {
      final choice = await picker();
      if (choice == null) {
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      final saved = await SavedAdhanStore.add(
        prefs,
        uri: choice.uri!,
        title: choice.title,
        fallbackTitle: fallbackTitle,
      );
      await _ensureChannel(saved.selection);
      onSelected(saved.selection);
      if (mounted) {
        AppToast.show(context, context.tr('adhan_sound_saved'));
      }
    } on AdhanImportException catch (error) {
      if (!mounted) {
        return;
      }
      AppToast.show(
        context,
        error.isUnsupported
            ? context.tr('adhan_import_unsupported')
            : context.tr('adhan_import_failed'),
      );
    }
  }

  void _openLibrary() {
    final onSelected = widget.onSelected;
    final fallbackTitle = context.tr('adhan_sound_custom');
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => AdhanLibraryPage(
              current: _selection,
              forFajr: widget.forFajr,
              onSelected: (choice) async {
                if (choice.isCustom) {
                  await SavedAdhanStore.add(
                    await SharedPreferences.getInstance(),
                    uri: choice.uri!,
                    title: choice.title,
                    fallbackTitle: fallbackTitle,
                  );
                }
                await _ensureChannel(choice);
                onSelected(choice);
              },
            ),
      ),
    );
  }

  Future<void> _rename(SavedAdhan adhan) async {
    var name = adhan.title;
    final save = await AppDialog.show<bool>(
      context: context,
      title: context.tr('saved_adhan_rename'),
      content: _RenameField(
        initial: adhan.title,
        onChanged: (value) => name = value,
      ),
      actions: [
        AppDialogAction<bool>(label: context.tr('cancel'), value: false),
        AppDialogAction<bool>(
          label: context.tr('save'),
          value: true,
          isPrimary: true,
        ),
      ],
    );
    final prefs = _prefs;
    if (save == true && prefs != null) {
      await SavedAdhanStore.rename(prefs, adhan.id, name);
    }
  }

  String _bundledName(String id) =>
      context.tr(NotificationService.adhanSoundById(id).nameKey);

  String _deleteMessage(SavedAdhan adhan) {
    final used = SavedAdhanStore.usage(widget.preferences, adhan.uri);
    String line(String key, String fallbackId) =>
        context.tr(key).replaceAll('{fallback}', _bundledName(fallbackId));

    return [
      context
          .tr('saved_adhan_delete_message')
          .replaceAll('{name}', adhan.title),
      if (used.general)
        line(
          widget.preferences.fajrAdhanSound == null
              ? 'saved_adhan_used_general'
              : 'saved_adhan_used_others',
          SavedAdhanStore.fallbackId,
        ),
      if (used.fajr)
        line('saved_adhan_used_fajr', SavedAdhanStore.fajrFallbackId),
    ].join('\n');
  }

  Future<void> _delete(SavedAdhan adhan) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: context.tr('saved_adhan_delete_title'),
      message: _deleteMessage(adhan),
      confirmLabel: context.tr('delete'),
      destructive: true,
    );
    final prefs = _prefs;
    if (!confirmed || prefs == null || !mounted) {
      return;
    }

    final preferences = widget.preferences;
    final save = widget.onPreferencesChanged;
    final done = context.tr('saved_adhan_deleted');
    final used = SavedAdhanStore.usage(preferences, adhan.uri);
    // Every spelling of the address that may have a channel of its own.
    final channels = <AdhanSoundSelection>{
      adhan.selection,
      if (used.general) preferences.adhanSound,
      if (used.fajr) preferences.fajrAdhanSound!,
    };

    if (AdhanPreviewPlayer.playingId == _previewId(adhan)) {
      await AdhanPreviewPlayer.stop();
    }
    // Off the list first, so nothing re-adopts it while the prayers move.
    await AdhanLibrary.forget(adhan.uri, prefs);
    await SavedAdhanStore.remove(prefs, adhan.id);

    // Reschedule before the channel and file go, so no alarm is left aimed at
    // them.
    if (used.general || used.fajr) {
      await save(SavedAdhanStore.withoutSound(preferences, adhan.uri));
    }
    for (final selection in channels) {
      try {
        await NotificationService.releaseAdhanChannel(selection);
      } catch (e) {
        AppLogger.warning('Could not remove the adhan channel: $e');
      }
    }
    await AdhanSoundService.deleteFile(adhan.uri);

    if (mounted) {
      AppToast.show(context, done);
    }
  }

  String _date(DateTime date) =>
      localizeDigits(context, '${date.day}/${date.month}/${date.year}');

  Widget _previewButton(AdhanSoundSelection target) {
    final tokens = context.tokens;
    final playing = AdhanPreviewPlayer.playingId == target.id;
    return AppIconButton(
      icon:
          playing
              ? Icons.stop_circle_outlined
              : Icons.play_circle_outline_rounded,
      tooltip: context.tr('preview_sound'),
      flat: true,
      color: playing ? tokens.brand : tokens.inkMuted,
      onPressed: () => _preview(target),
    );
  }

  Widget _savedRow(SavedAdhan adhan) {
    final tokens = context.tokens;
    final selected =
        _selection.isCustom &&
        SavedAdhanStore.sameSound(_selection.uri, adhan.uri);

    return _ChoiceRow(
      key: ValueKey('saved_adhan_${adhan.id}'),
      title: adhan.title,
      subtitle: context
          .tr('saved_adhan_added')
          .replaceAll('{date}', _date(adhan.addedAt)),
      selected: selected,
      onTap: () => _select(adhan.selection),
      // Under the name rather than beside it: three buttons on one line would
      // leave a long title almost no room on a narrow phone.
      actions: [
        _previewButton(
          AdhanSoundSelection(
            id: _previewId(adhan),
            uri: adhan.uri,
            title: adhan.title,
          ),
        ),
        AppIconButton(
          icon: Icons.edit_outlined,
          tooltip: context.tr('saved_adhan_rename'),
          flat: true,
          color: tokens.inkMuted,
          onPressed: () => _rename(adhan),
        ),
        AppIconButton(
          icon: Icons.delete_outline_rounded,
          tooltip: context.tr('saved_adhan_delete'),
          flat: true,
          color: tokens.inkMuted,
          onPressed: widget.busy ? null : () => _delete(adhan),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final busy = widget.busy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final sound in NotificationService.adhanSounds)
          _ChoiceRow(
            title: context.tr(sound.nameKey),
            subtitle: sound.credit,
            selected: _selection.id == sound.id,
            trailing:
                sound.rawResource == null
                    ? null
                    : _previewButton(AdhanSoundSelection(id: sound.id)),
            onTap: () => widget.onSelected(AdhanSoundSelection(id: sound.id)),
          ),
        if (_saved.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              context.tr('saved_adhans_heading'),
              style: AppTextStyles.caption(
                context,
                color: tokens.inkMuted,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          for (final adhan in _saved) _savedRow(adhan),
        ],
        // Next to the bundled sounds, not folded away: this is how most people
        // find an adhan they grew up with. It gets the scope of the picker it
        // sits in, so Fajr's copy saves to Fajr and the other to all prayers.
        const SizedBox(height: AppSpacing.sm),
        _LinkRow(
          icon: Icons.public_rounded,
          title: context.tr('adhan_library_entry'),
          subtitle: context.tr('adhan_library_entry_desc'),
          onTap: busy ? null : _openLibrary,
        ),
        // Folded away, because bringing your own adhan is the rare case and it
        // was taking the loudest two controls on the screen. Behind one line it
        // is still one tap from being found.
        _LinkRow(
          icon: Icons.library_music_outlined,
          title: context.tr('adhan_own_sound'),
          subtitle: context.tr('adhan_own_sound_desc'),
          expanded: _ownSoundOpen,
          onTap: () => setState(() => _ownSoundOpen = !_ownSoundOpen),
        ),
        AnimatedSize(
          duration: AppMotion.base,
          curve: AppMotion.enter,
          alignment: Alignment.topCenter,
          child:
              _ownSoundOpen
                  ? Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Both actions are the same weight: they do the same
                        // kind of thing — point at a file.
                        AppGlassButton(
                          label: context.tr('import_adhan'),
                          icon: Icons.upload_file_rounded,
                          expand: true,
                          onPressed:
                              busy
                                  ? null
                                  : () => _add(AdhanSoundService.importFile),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppGlassButton(
                          label: context.tr('pick_device_sound'),
                          icon: Icons.library_music_outlined,
                          expand: true,
                          onPressed:
                              busy
                                  ? null
                                  : () =>
                                      _add(AdhanSoundService.pickSystemSound),
                        ),
                      ],
                    ),
                  )
                  : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _RenameField extends StatefulWidget {
  const _RenameField({required this.initial, required this.onChanged});

  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<_RenameField> createState() => _RenameFieldState();
}

class _RenameFieldState extends State<_RenameField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: _controller,
      autofocus: true,
      onChanged: widget.onChanged,
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.actions,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Buttons on their own line under the name.
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final row = Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  key: ValueKey(selected),
                  size: 22,
                  color: selected ? tokens.brand : tokens.inkFaint,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body(
                          context,
                          fontSize: 15,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: tokens.ink,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: AppTextStyles.caption(
                            context,
                            color: tokens.inkFaint,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
    if (actions == null) {
      return row;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Row(mainAxisAlignment: MainAxisAlignment.end, children: actions!),
      ],
    );
  }
}

/// A row that leads somewhere, or unfolds what is under it.
class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.expanded,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  /// Non-null for a row that unfolds; it then shows a turning chevron.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: [
              AppIconTile(icon, role: AppIconRole.row),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.body(
                        context,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: tokens.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (expanded != null)
                AnimatedRotation(
                  turns: expanded! ? 0.5 : 0,
                  duration: AppMotion.base,
                  child: Icon(
                    Icons.expand_more_rounded,
                    size: 24,
                    color: tokens.inkFaint,
                  ),
                )
              else
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: tokens.inkFaint,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
