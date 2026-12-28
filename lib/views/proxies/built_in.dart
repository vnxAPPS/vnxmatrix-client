import 'package:fl_clash/models/models.dart';

/// vnxMATRIX: mihomo's own outbounds, which a panel's template may list among
/// the servers: DIRECT sends traffic past the VPN, REJECT drops it. No VPN app
/// shows them as servers, so the server lists leave them out, unless one is a
/// group's current choice, so a person sees why nothing is protected.
const _builtInOutboundTypes = {
  'direct',
  'reject',
  'rejectdrop',
  'pass',
  'compatible',
  'dns',
};

bool isBuiltInOutbound(Proxy proxy) =>
    _builtInOutboundTypes.contains(proxy.type.toLowerCase());

/// The group as a list of servers. A group of nothing but these outbounds
/// stays whole: it chooses what happens to some traffic, and these are its
/// choices.
Group withoutBuiltInOutbounds(Group group, {String? selected}) {
  final current = selected ?? group.now;
  final servers = [
    for (final proxy in group.all)
      if (!isBuiltInOutbound(proxy) || proxy.name == current) proxy,
  ];
  if (servers.length == group.all.length || servers.every(isBuiltInOutbound)) {
    return group;
  }
  return group.copyWith(all: servers);
}

List<Group> withoutBuiltInOutboundsIn(List<Group> groups) => [
  for (final group in groups) withoutBuiltInOutbounds(group),
];
