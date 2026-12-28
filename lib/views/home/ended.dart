import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/dashboard/widgets/profile_detail.dart'
    show syncProfile;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Why a subscription no longer serves: its time is up, or its traffic.
enum SubscriptionEnd { expired, traffic }

/// What ended for [profile], if anything. Only a panel's subscription
/// knows its term and traffic; a file or a custom profile never ends.
SubscriptionEnd? subscriptionEndOf(Profile? profile, {DateTime? now}) {
  if (profile == null || profile.type != ProfileType.url) {
    return null;
  }
  final info = profile.subscriptionInfo;
  if (info == null) {
    return null;
  }
  final expire = info.expireDate;
  if (expire != null && !expire.isAfter(now ?? DateTime.now())) {
    return SubscriptionEnd.expired;
  }
  if (info.total > 0 && info.upload + info.download >= info.total) {
    return SubscriptionEnd.traffic;
  }
  return null;
}

enum _EndedChoice { renew, sync, connect }

/// The connect button's tap. Turning off goes straight through. Turning on
/// with an ended subscription asks first: renew in Telegram, refresh a key
/// already renewed, or connect anyway. The last is always there, so a term
/// the app has wrong never locks anybody out.
Future<void> toggleRunningOrExplainEnded(
  BuildContext context,
  WidgetRef ref, {
  Future<void> Function()? renew,
}) async {
  final toggle = ref.read(commonActionProvider.notifier).toggleRunning;
  if (ref.read(isStartProvider)) {
    toggle();
    return;
  }
  final profile = ref.read(currentProfileProvider);
  final end = subscriptionEndOf(profile);
  if (profile == null || end == null) {
    toggle();
    return;
  }
  final choice = await dialogs.showCommonDialog<_EndedChoice>(
    context: context,
    child: _EndedDialog(end: end),
  );
  switch (choice) {
    case _EndedChoice.renew:
      await (renew ??
          () => launchUrl(
            Uri.parse(gatewayBotUrl),
            mode: LaunchMode.externalApplication,
          ))();
    case _EndedChoice.sync:
      final done = await syncProfile(ref, profile);
      if (done && context.mounted) {
        context.showNotifier(
          context.appLocalizations.subscriptionSynced,
          level: MessageLevel.success,
        );
      }
    case _EndedChoice.connect:
      toggle();
    case null:
      break;
  }
}

class _EndedDialog extends StatelessWidget {
  const _EndedDialog({required this.end});

  final SubscriptionEnd end;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    void choose(_EndedChoice choice) => Navigator.of(context).pop(choice);
    return CommonDialog(
      key: const Key('subscription-ended-dialog'),
      title: switch (end) {
        SubscriptionEnd.expired => appLocalizations.subscriptionEndedTitle,
        SubscriptionEnd.traffic => appLocalizations.subscriptionTrafficEnded,
      },
      // The first action ends the stack, the last one is the filled default.
      actions: [
        TextButton(
          key: const Key('subscription-ended-connect'),
          onPressed: () => choose(_EndedChoice.connect),
          child: Text(appLocalizations.subscriptionConnectAnyway),
        ),
        TextButton(
          key: const Key('subscription-ended-sync'),
          onPressed: () => choose(_EndedChoice.sync),
          child: Text(appLocalizations.subscriptionSync),
        ),
        TextButton(
          key: const Key('subscription-ended-renew'),
          onPressed: () => choose(_EndedChoice.renew),
          child: Text(appLocalizations.subscriptionRenew),
        ),
      ],
      child: Text(switch (end) {
        SubscriptionEnd.expired => appLocalizations.subscriptionEndedTip,
        SubscriptionEnd.traffic => appLocalizations.subscriptionTrafficEndedTip,
      }),
    );
  }
}
