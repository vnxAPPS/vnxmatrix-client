import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/about.dart';
import 'package:fl_clash/views/access.dart';
import 'package:fl_clash/views/backup_and_restore.dart';
import 'package:fl_clash/views/config/advanced.dart';
import 'package:fl_clash/views/config/custom_resources.dart';
import 'package:fl_clash/views/config/general.dart';
import 'package:fl_clash/views/developer.dart';
import 'package:fl_clash/views/disclaimer.dart';
import 'package:fl_clash/views/theme.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'look.dart';

/// The phone's settings, opened by the gear on the home, in the home's own
/// look: what a person needs on top (language, theme, apps through the VPN,
/// the key in Telegram, about), the rest folded under "For experienced
/// users". Wide windows keep [ToolsView] with its full list.
class VnxSettingsView extends ConsumerStatefulWidget {
  const VnxSettingsView({super.key});

  @override
  ConsumerState<VnxSettingsView> createState() => _VnxSettingsViewState();
}

class _VnxSettingsViewState extends ConsumerState<VnxSettingsView> {
  var _experienced = false;

  void _open(Widget page) => unawaited(BaseNavigator.push(context, page));

  List<Widget> _experiencedRows(HomeLook look, {required bool simple}) {
    final appLocalizations = context.appLocalizations;
    final developerMode = ref.watch(
      appSettingProvider.select((state) => state.developerMode),
    );
    final tools = ref.watch(moreToolsSelectorStateProvider).navigationItems;
    final (controller, secret) = ref.watch(
      patchClashConfigProvider.select(
        (state) => (state.externalController, state.secret),
      ),
    );
    return [
      for (final item in tools) ...[
        _Row(
          key: Key('settings-tool-${item.label.name}'),
          look: look,
          glyph: item.glyph,
          title: item.label.label,
          onTap: () => _open(item.builder(context)),
        ),
        if (item.label == PageLabel.resources && controller.isNotEmpty)
          _Row(
            look: look,
            glyph: AppGlyphs.zashboard,
            title: 'Zashboard',
            subtitle: controller,
            external: true,
            onTap: () => unawaited(
              launchUrl(Uri.parse(zashboardUrl(controller, secret: secret))),
            ),
          ),
      ],
      _Row(
        key: const Key('settings-general'),
        look: look,
        glyph: AppGlyphs.settings,
        title: appLocalizations.general,
        onTap: () => _open(const GeneralView()),
      ),
      if (!simple) ...[
        _Row(
          key: const Key('settings-advanced'),
          look: look,
          glyph: AppGlyphs.code,
          title: appLocalizations.advancedConfig,
          subtitle: appLocalizations.advancedConfigDesc,
          onTap: () => _open(const AdvancedConfigView()),
        ),
        _Row(
          key: const Key('settings-resources'),
          look: look,
          glyph: AppGlyphs.customize,
          title: appLocalizations.customProfileResources,
          onTap: () => _open(const CustomResourcesView()),
        ),
        _Row(
          key: const Key('settings-backup'),
          look: look,
          glyph: AppGlyphs.cloudSync,
          title: appLocalizations.backupAndRestore,
          onTap: () => _open(const BackupAndRestore()),
        ),
      ],
      _Row(
        key: const Key('settings-theme-more'),
        look: look,
        glyph: AppGlyphs.palette,
        title: appLocalizations.settingsColorsAndFonts,
        onTap: () => _open(const ThemeView()),
      ),
      if (developerMode && !simple)
        _Row(
          look: look,
          glyph: AppGlyphs.cpu,
          title: appLocalizations.developerMode,
          onTap: () => _open(const DeveloperView()),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final look = HomeLook(context);
    final appLocalizations = context.appLocalizations;
    final simple = ref.watch(simpleModeProvider);
    return Scaffold(
      backgroundColor: look.page,
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('vnx-settings'),
          padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + context.bottomInset),
          children: [
            _Header(look: look, title: appLocalizations.settings),
            const SizedBox(height: 20),
            _Section(
              look: look,
              title: appLocalizations.settingsAppearance,
              children: [
                _LanguageRow(look: look),
                _ThemeModeRow(look: look),
              ],
            ),
            if (system.isAndroid)
              _Section(
                look: look,
                title: appLocalizations.settingsConnection,
                children: [
                  _Row(
                    key: const Key('settings-access'),
                    look: look,
                    glyph: AppGlyphs.appsList,
                    title: appLocalizations.settingsAppsThroughVpn,
                    subtitle: appLocalizations.settingsAppsThroughVpnDesc,
                    onTap: () => _open(const AccessView()),
                  ),
                ],
              ),
            _Section(
              look: look,
              title: appLocalizations.settingsKeyAndHelp,
              children: [
                _Row(
                  key: const Key('settings-telegram'),
                  look: look,
                  glyph: AppGlyphs.send,
                  title: appLocalizations.settingsTelegram,
                  subtitle: '@${Uri.parse(gatewayBotUrl).pathSegments.last}',
                  external: true,
                  onTap: () => unawaited(
                    launchUrl(
                      Uri.parse(gatewayBotUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                ),
              ],
            ),
            _Section(
              look: look,
              title: appLocalizations.settingsAboutSection,
              children: [
                _Row(
                  key: const Key('settings-about'),
                  look: look,
                  glyph: AppGlyphs.info,
                  title: appLocalizations.about,
                  onTap: () => _open(const AboutView()),
                ),
                if (!simple)
                  _Row(
                    key: const Key('settings-disclaimer'),
                    look: look,
                    glyph: AppGlyphs.gavel,
                    title: appLocalizations.disclaimer,
                    onTap: () => _open(const DisclaimerView()),
                  ),
              ],
            ),
            _Card(
              look: look,
              children: [
                _Row(
                  key: const Key('settings-experienced'),
                  look: look,
                  glyph: AppGlyphs.wrench,
                  title: appLocalizations.settingsExperienced,
                  subtitle: appLocalizations.settingsExperiencedDesc,
                  trailing: AnimatedRotation(
                    turns: _experienced ? 0.5 : 0,
                    duration: context.motionDuration(
                      const Duration(milliseconds: 200),
                    ),
                    child: GlyphIcon(
                      AppGlyphs.chevronDown,
                      size: 18,
                      color: look.muted,
                    ),
                  ),
                  onTap: () => setState(() => _experienced = !_experienced),
                ),
                AnimatedSize(
                  duration: context.motionDuration(
                    const Duration(milliseconds: 220),
                  ),
                  alignment: Alignment.topCenter,
                  child: _experienced
                      ? Column(
                          children: [
                            Divider(height: 9, color: look.edge),
                            ..._experiencedRows(look, simple: simple),
                          ],
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Back in a small square, like the home's buttons, and the page's name.
class _Header extends StatelessWidget {
  const _Header({required this.look, required this.title});

  final HomeLook look;
  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          IconButton(
            key: const Key('settings-back'),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
            style: IconButton.styleFrom(
              fixedSize: const Size.square(44),
              minimumSize: const Size.square(44),
              foregroundColor: look.icon,
              backgroundColor: look.dark
                  ? BrandColors.surface.withValues(alpha: 0.8)
                  : look.card,
              shape: RoundedSuperellipseBorder(
                borderRadius: AppRadius.all(14),
                side: BorderSide(
                  color: look.dark
                      ? BrandColors.neon.withValues(alpha: 0.2)
                      : look.edge,
                ),
              ),
            ),
            icon: GlyphIcon(
              AppGlyphs.backFor(Theme.of(context).platform),
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.title2
                  .of(context)
                  .toBrandHeavy
                  .copyWith(color: look.text),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quiet caption in capitals over a card of rows.
class _Section extends StatelessWidget {
  const _Section({
    required this.look,
    required this.title,
    required this.children,
  });

  final HomeLook look;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .toJetBrainsMono
                .copyWith(color: look.muted, letterSpacing: 1.4),
          ),
        ),
        _Card(look: look, children: children),
        const SizedBox(height: 20),
      ],
    );
  }
}

/// A surface card with a hairline, as the subscription card on the home.
class _Card extends StatelessWidget {
  const _Card({required this.look, required this.children});

  final HomeLook look;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: look.card,
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(22),
          side: BorderSide(color: look.edge),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(children: children),
      ),
    );
  }
}

/// The glyph in a small square with a green hairline, as a server's code.
class _GlyphTag extends StatelessWidget {
  const _GlyphTag({required this.look, required this.glyph});

  final HomeLook look;
  final Glyph glyph;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(11),
          side: BorderSide(color: look.accent.withValues(alpha: 0.25)),
        ),
      ),
      child: GlyphIcon(glyph, size: 18, color: look.icon),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.look,
    required this.glyph,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.external = false,
    required this.onTap,
  });

  final HomeLook look;
  final Glyph glyph;
  final String title;
  final String? subtitle;

  /// The current choice, on the right.
  final String? value;
  final Widget? trailing;

  /// Opens outside the app: an arrow out instead of a chevron.
  final bool external;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        customBorder: AppShape.all(16),
        mouseCursor: clickableCursor,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              _GlyphTag(look: look, glyph: glyph),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyle.subheadline
                          .of(context)
                          .toBrandBold
                          .copyWith(color: look.text),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: AppTextStyle.footnote
                            .of(context)
                            .toBrandMedium
                            .copyWith(color: look.muted),
                      ),
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .toBrand
                        .copyWith(color: look.accent),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              trailing ??
                  GlyphIcon(
                    external
                        ? AppGlyphs.openExternal
                        : AppGlyphs.chevronForward,
                    size: 18,
                    color: look.muted,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageRow extends ConsumerWidget {
  const _LanguageRow({required this.look});

  final HomeLook look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final current = getLocaleForString(
      ref.watch(appSettingProvider.select((state) => state.locale)),
    );
    String name(Locale? locale) =>
        locale == null ? appLocalizations.defaultText : locale.label;
    return _Row(
      key: const Key('settings-language'),
      look: look,
      glyph: AppGlyphs.language,
      title: appLocalizations.language,
      value: name(current),
      onTap: () async {
        // The pick lands once the sheet is gone, when this row may be too.
        final settings = ref.read(appSettingProvider.notifier);
        final options = <Locale?>[
          null,
          ...AppLocalizations.delegate.supportedLocales,
        ];
        final picked = await showModalBottomSheet<(Locale?,)>(
          context: context,
          backgroundColor: look.dark ? BrandColors.surface : look.card,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (sheetContext) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  for (final locale in options)
                    ListTile(
                      key: Key('settings-language-${locale ?? 'default'}'),
                      shape: AppShape.all(16),
                      title: Text(
                        name(locale),
                        style: AppTextStyle.body
                            .of(sheetContext)
                            .toBrandMedium
                            .copyWith(color: look.text),
                      ),
                      trailing: locale == current
                          ? GlyphIcon(
                              AppGlyphs.check,
                              size: 20,
                              color: look.accent,
                            )
                          : null,
                      onTap: () => Navigator.of(sheetContext).pop((locale,)),
                    ),
                ],
              ),
            ),
          ),
        );
        if (picked == null) return;
        settings.update(
          (state) => state.copyWith(locale: picked.$1?.toString()),
        );
      },
    );
  }
}

/// Auto, light or dark, right on the card: three taps instead of a page.
class _ThemeModeRow extends ConsumerWidget {
  const _ThemeModeRow({required this.look});

  final HomeLook look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final mode = ref.watch(
      themeSettingProvider.select((state) => state.themeMode),
    );
    final modes = [
      (ThemeMode.system, appLocalizations.auto),
      (ThemeMode.light, appLocalizations.light),
      (ThemeMode.dark, appLocalizations.dark),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _GlyphTag(look: look, glyph: AppGlyphs.sun),
              const SizedBox(width: 12),
              Text(
                appLocalizations.theme,
                style: AppTextStyle.subheadline
                    .of(context)
                    .toBrandBold
                    .copyWith(color: look.text),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DecoratedBox(
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: AppRadius.all(14),
                side: BorderSide(color: look.edge),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Row(
                children: [
                  for (final (value, label) in modes)
                    Expanded(
                      child: _Segment(
                        key: Key('settings-theme-${value.name}'),
                        look: look,
                        label: label,
                        selected: value == mode,
                        onTap: () => ref
                            .read(themeSettingProvider.notifier)
                            .update(
                              (state) => state.copyWith(themeMode: value),
                            ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.look,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final HomeLook look;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: AppShape.all(11),
          mouseCursor: clickableCursor,
          onTap: onTap,
          child: AnimatedContainer(
            duration: context.motionDuration(const Duration(milliseconds: 180)),
            height: 38,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: selected ? look.accent.withValues(alpha: 0.14) : null,
              shape: RoundedSuperellipseBorder(
                borderRadius: AppRadius.all(11),
                side: BorderSide(
                  color: selected
                      ? look.accent.withValues(alpha: 0.35)
                      : Colors.transparent,
                ),
              ),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context, emphasized: true)
                  .toBrand
                  .copyWith(color: selected ? look.accent : look.muted),
            ),
          ),
        ),
      ),
    );
  }
}
