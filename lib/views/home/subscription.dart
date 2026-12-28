import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/widgets/profile_detail.dart'
    show syncProfile;
import 'package:fl_clash/views/profiles/custom/custom.dart';
import 'package:fl_clash/views/profiles/edit.dart';
import 'package:fl_clash/views/profiles/preview.dart';
import 'package:fl_clash/views/profiles/profiles.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'look.dart';
import 'neon_button.dart';
import 'rows.dart';

/// Amber dark enough to read on the light card; the neon amber is for the
/// dark one.
const _amberOnLight = Color(0xFFA15C00);

/// One subscription in full, opened from its card on the home: how long it
/// lasts and how much traffic is left, renewal in Telegram, and what a person
/// does with a key: refresh it, show it as a QR code for another device, copy
/// or rename it, delete it. The link itself is never printed.
class VnxSubscriptionView extends ConsumerStatefulWidget {
  const VnxSubscriptionView({super.key, required this.profileId});

  final int profileId;

  @override
  ConsumerState<VnxSubscriptionView> createState() =>
      _VnxSubscriptionViewState();
}

class _VnxSubscriptionViewState extends ConsumerState<VnxSubscriptionView> {
  void _open(Widget page) => unawaited(BaseNavigator.push(context, page));

  void _renew() => unawaited(
    launchUrl(Uri.parse(gatewayBotUrl), mode: LaunchMode.externalApplication),
  );

  Future<void> _sync(Profile profile) async {
    final done = await syncProfile(ref, profile);
    if (done && mounted) {
      context.showNotifier(
        context.appLocalizations.subscriptionSynced,
        level: MessageLevel.success,
      );
    }
  }

  Future<void> _copy(Profile profile) async {
    await Clipboard.setData(ClipboardData(text: profile.url));
    if (mounted) {
      context.showNotifier(
        context.appLocalizations.copySuccess,
        level: MessageLevel.success,
      );
    }
  }

  void _showQr(Profile profile) => unawaited(
    showHomeSheet<void>(
      context: context,
      builder: (_) => _QrSheet(data: profile.url),
    ),
  );

  void _edit(Profile profile) {
    if (profile.type == ProfileType.custom) {
      _open(CustomProfileView(profileId: profile.id));
      return;
    }
    unawaited(
      showExtend<void>(
        context,
        builder: (_) => EditProfileView(profile: profile),
      ),
    );
  }

  Future<void> _delete(Profile profile) async {
    final appLocalizations = context.appLocalizations;
    final profilesAction = ref.read(profilesActionProvider.notifier);
    final users = await profilesAction.providerUsers(profile);
    if (!mounted) {
      return;
    }
    final confirmed = await dialogs.showMessage(
      title: appLocalizations.subscriptionDelete,
      message: TextSpan(
        text: users.isEmpty
            ? appLocalizations.deleteTip(profile.realLabel)
            : appLocalizations.providerInUse(
                profile.realLabel,
                users.map((item) => item.realLabel).join(', '),
              ),
      ),
      destructive: true,
      confirmText: appLocalizations.delete,
    );
    if (confirmed != true || !mounted) {
      return;
    }
    // Back to the home first: this page has nothing to show once it is gone.
    Navigator.of(context).pop();
    await profilesAction.deleteProfile(profile.id);
  }

  @override
  Widget build(BuildContext context) {
    final look = HomeLook(context);
    final appLocalizations = context.appLocalizations;
    final profile = ref.watch(
      profilesProvider.select(
        (profiles) => profiles.getProfile(widget.profileId),
      ),
    );
    if (profile == null) {
      return Scaffold(backgroundColor: look.page);
    }
    final simple = ref.watch(simpleModeProvider);
    final isUpdating = ref.watch(isUpdatingProvider(profile.updatingKey));
    final isUrl = profile.type == ProfileType.url;
    final headers = profile.headers;
    final support = switch (headers.supportUrl) {
      final url? when url.isUrl => url,
      _ => null,
    };
    final webPage = headers.webPageUrl;
    return Scaffold(
      backgroundColor: look.page,
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('vnx-subscription'),
          padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + context.bottomInset),
          children: [
            HomeHeader(
              look: look,
              title: profile.realLabel,
              backKey: const Key('subscription-back'),
            ),
            const SizedBox(height: 20),
            _Summary(look: look, profile: profile),
            if (isUrl) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  key: const Key('subscription-renew'),
                  onPressed: _renew,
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
                  icon: const GlyphIcon(AppGlyphs.send, fill: 1, size: 20),
                  label: Text(
                    appLocalizations.subscriptionRenew,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            HomeSection(
              look: look,
              title: appLocalizations.subscriptionKey,
              children: [
                if (isUrl) ...[
                  HomeRow(
                    key: const Key('subscription-sync'),
                    look: look,
                    glyph: AppGlyphs.sync,
                    title: appLocalizations.subscriptionSync,
                    subtitle: appLocalizations.subscriptionSyncDesc,
                    trailing: isUpdating
                        ? CommonCircleLoading(size: 18, color: look.accent)
                        : null,
                    onTap: isUpdating ? null : () => unawaited(_sync(profile)),
                  ),
                  HomeRow(
                    key: const Key('subscription-qr'),
                    look: look,
                    glyph: AppGlyphs.qrCode,
                    title: appLocalizations.subscriptionQr,
                    subtitle: appLocalizations.subscriptionQrDesc,
                    onTap: () => _showQr(profile),
                  ),
                  HomeRow(
                    key: const Key('subscription-copy'),
                    look: look,
                    glyph: AppGlyphs.copy,
                    title: appLocalizations.copyLink,
                    trailing: const SizedBox.shrink(),
                    onTap: () => unawaited(_copy(profile)),
                  ),
                ],
                HomeRow(
                  key: const Key('subscription-rename'),
                  look: look,
                  glyph: AppGlyphs.textShort,
                  title: appLocalizations.rename,
                  trailing: const SizedBox.shrink(),
                  onTap: () => unawaited(renameProfile(context, ref, profile)),
                ),
              ],
            ),
            if (support != null || webPage != null)
              HomeSection(
                look: look,
                title: appLocalizations.subscriptionHelp,
                children: [
                  if (support != null)
                    HomeRow(
                      key: const Key('subscription-support'),
                      look: look,
                      glyph: AppGlyphs.support,
                      title: appLocalizations.support,
                      external: true,
                      onTap: () => unawaited(dialogs.openUrl(support)),
                    ),
                  if (webPage != null)
                    HomeRow(
                      key: const Key('subscription-web-page'),
                      look: look,
                      glyph: AppGlyphs.globe,
                      title: appLocalizations.subscriptionWebPage,
                      external: true,
                      onTap: () => unawaited(dialogs.openUrl(webPage)),
                    ),
                ],
              ),
            if (!simple) ...[
              HomeFoldedCard(
                look: look,
                rowKey: const Key('subscription-experienced'),
                glyph: AppGlyphs.wrench,
                title: appLocalizations.settingsExperienced,
                rows: () => [
                  HomeRow(
                    key: const Key('subscription-edit'),
                    look: look,
                    glyph: AppGlyphs.edit,
                    title: appLocalizations.edit,
                    onTap: () => _edit(profile),
                  ),
                  HomeRow(
                    key: const Key('subscription-config'),
                    look: look,
                    glyph: AppGlyphs.eye,
                    title: appLocalizations.runtimeConfig,
                    onTap: () => _open(PreviewProfileView(profile: profile)),
                  ),
                  HomeRow(
                    key: const Key('subscription-all'),
                    look: look,
                    glyph: AppGlyphs.profiles,
                    title: appLocalizations.profiles,
                    onTap: () => _open(const ProfilesView()),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
            SizedBox(
              height: 50,
              child: TextButton.icon(
                key: const Key('subscription-delete'),
                onPressed: () => unawaited(_delete(profile)),
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: AppRadius.all(16),
                  ),
                  textStyle: AppTextStyle.subheadline.of(context).toBrandBold,
                ),
                icon: const GlyphIcon(AppGlyphs.delete, size: 18),
                label: Text(appLocalizations.subscriptionDelete),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The days left in large figures, the end date, the traffic used and when
/// the key was last refreshed; amber once three days or less remain.
class _Summary extends StatelessWidget {
  const _Summary({required this.look, required this.profile});

  final HomeLook look;
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final info = profile.type == ProfileType.url
        ? profile.subscriptionInfo
        : null;
    final now = DateTime.now();
    final expire = info?.expireDate;
    final ended = expire != null && !expire.isAfter(now);
    final warn = look.dark ? NeonConnectButton.amber : _amberOnLight;
    final date = expire == null
        ? null
        : DateFormat.yMMMMd(
            Localizations.localeOf(context).toString(),
          ).format(expire.toLocal());
    final (caption, headline, color, note) = switch (profile.type) {
      ProfileType.file => (appLocalizations.profileTypeFile, null, null, null),
      ProfileType.custom => (
        appLocalizations.profileTypeCustom,
        null,
        null,
        null,
      ),
      ProfileType.url when ended => (
        appLocalizations.profileTypeSubscription,
        appLocalizations.subscriptionEnded,
        warn,
        appLocalizations.subscriptionEndedDesc,
      ),
      ProfileType.url when expire != null => () {
        final days = math.max(0, expire.difference(now).inDays);
        return (
          appLocalizations.subscriptionLeft,
          appLocalizations.profileDaysFigure(days),
          days <= 3 ? warn : look.accent,
          appLocalizations.subscriptionUntil(date!),
        );
      }(),
      ProfileType.url => (
        appLocalizations.profileTypeSubscription,
        appLocalizations.infiniteTime,
        look.accent,
        null,
      ),
    };
    final used = info == null ? 0 : info.upload + info.download;
    final total = info?.total ?? 0;
    final usage = info?.usage;
    final mono = AppTextStyle.caption1
        .of(context, emphasized: true)
        .toJetBrainsMono
        .copyWith(color: look.muted, letterSpacing: 1.4);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: look.card,
        shape: RoundedSuperellipseBorder(
          borderRadius: AppRadius.all(22),
          side: BorderSide(
            color: ended
                ? warn.withValues(alpha: 0.5)
                : look.accent.withValues(alpha: 0.35),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(caption.toUpperCase(), style: mono),
            if (headline != null) ...[
              const SizedBox(height: 4),
              Text(
                headline,
                key: const Key('subscription-headline'),
                style: AppTextStyle.largeTitle
                    .of(context)
                    .toBrandHeavy
                    .copyWith(color: color, height: 1.1),
              ),
            ],
            if (note != null) ...[
              const SizedBox(height: 4),
              Text(
                note,
                style: AppTextStyle.subheadline
                    .of(context)
                    .toBrandMedium
                    .copyWith(color: look.muted),
              ),
            ],
            if (info != null && (total > 0 || used > 0)) ...[
              const SizedBox(height: 16),
              Text(appLocalizations.traffic.toUpperCase(), style: mono),
              const SizedBox(height: 8),
              if (usage != null) ...[
                HomeUsageBar(usage: usage, lit: !ended, look: look, height: 6),
                const SizedBox(height: 8),
              ],
              Text(
                total > 0
                    ? appLocalizations.subscriptionTrafficOf(
                        used.quota.show,
                        total.quota.show,
                      )
                    : appLocalizations.subscriptionTrafficNoLimit(
                        used.quota.show,
                      ),
                key: const Key('subscription-traffic'),
                style: AppTextStyle.subheadline
                    .of(context)
                    .toJetBrainsMono
                    .toTabular
                    .copyWith(color: look.text),
              ),
            ],
            const SizedBox(height: 14),
            Divider(height: 1, color: look.edge),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    appLocalizations.lastUpdated,
                    style: AppTextStyle.footnote
                        .of(context)
                        .toBrandMedium
                        .copyWith(color: look.muted),
                  ),
                ),
                LastUpdateTimeText(
                  lastUpdateDate: profile.lastUpdateDate,
                  style: AppTextStyle.footnote
                      .of(context)
                      .toJetBrainsMono
                      .copyWith(color: look.text),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The key as a QR code for another device, dark on white whatever the
/// theme, with a word on keeping it to oneself.
class _QrSheet extends StatelessWidget {
  const _QrSheet({required this.data});

  final String data;

  @override
  Widget build(BuildContext context) {
    final look = HomeLook(context);
    final appLocalizations = context.appLocalizations;
    final fits = QrCodeView.fits(data);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              appLocalizations.subscriptionQr,
              textAlign: TextAlign.center,
              style: AppTextStyle.title2
                  .of(context)
                  .toBrandHeavy
                  .copyWith(color: look.text),
            ),
            const SizedBox(height: 16),
            if (fits)
              // Not the QR view's own semantics: its label is the link.
              ExcludeSemantics(
                child: QrCodeView(
                  key: const Key('subscription-qr-code'),
                  data: data,
                  size: 260,
                ),
              ),
            const SizedBox(height: 16),
            Text(
              fits
                  ? appLocalizations.subscriptionQrTip
                  : appLocalizations.qrcodeTooLongTip,
              textAlign: TextAlign.center,
              style: AppTextStyle.footnote
                  .of(context)
                  .toBrandMedium
                  .copyWith(color: look.muted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
