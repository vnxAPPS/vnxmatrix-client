import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/profiles/add.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'look.dart';
import 'rows.dart';
import 'welcome.dart';

enum _Way { link, scan, file, phone, custom }

/// The phone's way to add a key, from the home's plus and the welcome's
/// "I have a key": paste the link the bot gave, type it, scan its QR code
/// or open a file. The sheet closes before the key is added, so the loading
/// and any error show over the page it was opened from.
Future<void> showAddKeySheet(BuildContext context, WidgetRef ref) async {
  final look = HomeLook(context);
  final choice = await showModalBottomSheet<(_Way, String?)>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: look.page,
    shape: RoundedSuperellipseBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      side: BorderSide(color: look.edge),
    ),
    builder: (_) => const AddKeySheet(),
  );
  if (choice == null || !context.mounted) {
    return;
  }
  switch (choice) {
    case (_Way.link, final String link):
      unawaited(
        ref
            .read(profilesActionProvider.notifier)
            .addProfileFromLink(link, showProfiles: false),
      );
    case (_Way.scan, _):
      await addProfileByScan(context, ref);
    case (_Way.file, _):
      addProfileByFile(ref);
    case (_Way.phone, _):
      await addProfileFromPhone(ref);
    case (_Way.custom, _):
      addCustomProfileAndEdit(context, ref);
    case (_Way.link, null):
      break;
  }
}

class AddKeySheet extends ConsumerStatefulWidget {
  const AddKeySheet({super.key});

  @override
  ConsumerState<AddKeySheet> createState() => _AddKeySheetState();
}

class _AddKeySheetState extends ConsumerState<AddKeySheet> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pick(_Way way, [String? link]) =>
      Navigator.of(context).pop((way, link));

  void _submit() {
    final link = _controller.text.trim();
    if (link.isEmpty) {
      return;
    }
    if (!isProfileLink(link)) {
      setState(() => _error = context.appLocalizations.invalidLinkTip);
      return;
    }
    _pick(_Way.link, link);
  }

  /// The bot hands out a link to copy: one tap adds it.
  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted) {
      return;
    }
    if (text == null || !isProfileLink(text)) {
      setState(() => _error = context.appLocalizations.invalidLinkTip);
      return;
    }
    _pick(_Way.link, text);
  }

  @override
  Widget build(BuildContext context) {
    final look = HomeLook(context);
    final appLocalizations = context.appLocalizations;
    final simple = ref.watch(simpleModeProvider);
    final mono = AppTextStyle.callout.of(context).toJetBrainsMono;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        key: const Key('add-key-sheet'),
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + context.bottomInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              appLocalizations.addKeyTitle,
              style: AppTextStyle.title2
                  .of(context)
                  .toBrandHeavy
                  .copyWith(color: look.text),
            ),
            const SizedBox(height: 6),
            Text(
              appLocalizations.addKeyBody,
              style: AppTextStyle.subheadline
                  .of(context)
                  .toBrandMedium
                  .copyWith(color: look.muted, height: 1.4),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 54,
              child: FilledButton.icon(
                key: const Key('add-key-paste'),
                onPressed: () => unawaited(_paste()),
                style: FilledButton.styleFrom(
                  backgroundColor: look.dark
                      ? BrandColors.neon
                      : BrandColors.matrixOnLight,
                  foregroundColor: look.dark
                      ? BrandColors.onNeon
                      : Colors.white,
                  elevation: 0,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: AppRadius.all(18),
                  ),
                  textStyle: AppTextStyle.headline.of(context).toBrandHeavy,
                ),
                icon: const GlyphIcon(AppGlyphs.paste, fill: 1, size: 20),
                label: Text(
                  appLocalizations.addKeyPaste,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('add-key-field'),
              controller: _controller,
              autocorrect: false,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              inputFormatters: TextInputLimits.limit(TextInputLimits.url),
              style: mono.copyWith(color: look.text),
              cursorColor: look.accent,
              decoration: InputDecoration(
                hintText: appLocalizations.addKeyLinkHint,
                hintStyle: AppTextStyle.callout
                    .of(context)
                    .toBrandMedium
                    .copyWith(color: look.muted),
                errorText: _error,
                errorMaxLines: 3,
                filled: true,
                fillColor: look.card,
                contentPadding: const EdgeInsets.fromLTRB(16, 15, 8, 15),
                enabledBorder: border(look.edge),
                focusedBorder: border(look.accent.withValues(alpha: 0.6)),
                errorBorder: border(context.colorScheme.error),
                focusedErrorBorder: border(context.colorScheme.error),
                suffixIcon: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: IconButton(
                    key: const Key('add-key-submit'),
                    tooltip: appLocalizations.add,
                    onPressed: _controller.text.trim().isEmpty ? null : _submit,
                    color: look.accent,
                    disabledColor: look.muted.withValues(alpha: 0.5),
                    icon: const GlyphIcon(AppGlyphs.check, size: 22),
                  ),
                ),
              ),
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 14),
            HomeCard(
              look: look,
              children: [
                HomeRow(
                  key: const Key('add-key-scan'),
                  look: look,
                  glyph: AppGlyphs.qrCode,
                  title: appLocalizations.addKeyScan,
                  subtitle: appLocalizations.addKeyScanDesc,
                  onTap: () => _pick(_Way.scan),
                ),
                HomeRow(
                  key: const Key('add-key-file'),
                  look: look,
                  glyph: AppGlyphs.importFile,
                  title: appLocalizations.addKeyFile,
                  subtitle: appLocalizations.addKeyFileDesc,
                  onTap: () => _pick(_Way.file),
                ),
                if (system.isTV)
                  HomeRow(
                    key: const Key('add-key-phone'),
                    look: look,
                    glyph: AppGlyphs.devices,
                    title: appLocalizations.sendFromPhone,
                    onTap: () => _pick(_Way.phone),
                  ),
                if (!simple)
                  HomeRow(
                    key: const Key('add-key-custom'),
                    look: look,
                    glyph: AppGlyphs.customize,
                    title: appLocalizations.customProfile,
                    subtitle: appLocalizations.addKeyCustomDesc,
                    onTap: () => _pick(_Way.custom),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            HomeCard(
              look: look,
              children: [
                HomeRow(
                  key: const Key('add-key-telegram'),
                  look: look,
                  glyph: AppGlyphs.send,
                  title: appLocalizations.addKeyNoKey,
                  subtitle: '@${Uri.parse(gatewayBotUrl).pathSegments.last}',
                  external: true,
                  // The sheet stays: back from the bot, the key is one
                  // "paste" away.
                  onTap: () => unawaited(VnxWelcome.openBot()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
