// ignore_for_file: constant_identifier_names

import 'dart:io';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:material_ui/material_ui.dart';

const appName = 'vnxMATRIX';

/// Бот vnxMATRIX в Telegram: новым пользователям он сразу выдаёт пробный ключ
/// (bots/gateway в vnxVPN_system, _auto_provision_trial).
const gatewayBotUrl = 'https://t.me/vnxMATRIX_Gateway_bot';

/// Токен приложения в User-Agent. Намеренно НЕ appName: панель подписки
/// выбирает формат конфига по началу User-Agent (правило ^flclash → MIHOMO).
/// С 'vnxMATRIX/v…' приложение получило бы base64 вместо YAML у всех клиентов.
const uaAppName = 'FlClashX';
final appHelperService = helperServiceFor(pre: isPreDesktopApp);
final appSystemName = isPreDesktopApp ? '$appName Pre' : appName;
const coreManifestName = 'manifest.json';
const browserUa =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

/// Пространство имён каналов связи с нативной частью ('$packageName/service',
/// '/core', '/app'…). Двойник Components.PACKAGE_NAME в android/common и
/// обязан совпадать с ним, иначе каждый вызов падает с MissingPluginException
/// и ядро не стартует. Это НЕ имя пакета в Google Play (оно в build.gradle.kts).
const packageName = 'com.follow.clashx';
final unixSocketPath = '/tmp/FlClashSocket_${Random().nextInt(10000)}.sock';
final windowsPipeName = '\\\\.\\pipe\\FlClashCore_${_randomPipeId()}';
const helperPort = 47890;
final helperPortKey = helperPortKeyFor(appHelperService);
const helperPortValue = 'Port';
final helperSocketPath = helperSocketPathFor(pre: isPreDesktopApp);
final helperUnitPath = helperUnitPathFor(pre: isPreDesktopApp);
const helperProtocolVersionHeader = 'x-flclashx-helper-protocol';
final helperProtocolVersion = Platform.isWindows ? '8' : '6';
const maxTextScale = 1.4;
const minTextScale = 0.8;

const watchExecution = false;

const safeModeBuild = bool.fromEnvironment('SAFE_MODE');

/// CI release tag with its `-pre.N`; empty locally, where pubspec stands in.
const appVersionDefine = String.fromEnvironment('APP_VERSION');

/// The mihomo release the core was linked with, for when it cannot be asked.
const coreVersionDefine = String.fromEnvironment('CORE_VERSION');

// vnxMATRIX: 3 — the terms name vnxMATRIX and its service, so everyone who
// accepted the FlClashX terms is asked once more.
const disclaimerVersion = 3;

String _randomPipeId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

/// Depends on [context]'s text scaler, so the caller rebuilds when the system
/// font scale changes.
double systemTextScaleOf(BuildContext context) {
  MediaQuery.textScalerOf(context);
  return WidgetsBinding.instance.platformDispatcher.textScaleFactor;
}

/// How long, in milliseconds, the Core may spend on one manual delay test. It
/// spends this twice in the worst case - once queueing for a slot, once on the
/// probe itself - so the guard below has to outlast twice the longest option.
const delayTestTimeoutOptions = [500, 1000, 2000, 5000, 8000];

const defaultDelayTestTimeout = 8000;

const delayTestGuardDuration = Duration(seconds: 30);

const delayTimedOutValue = -1;

const probeTimeoutDuration = Duration(seconds: 10);

/// Outlasts the Core's one-second pick poll (`routePollInterval` in
/// core/route.go), so groups re-picking on neighbouring polls cost one route
/// check.
const probeSettleDuration = Duration(milliseconds: 1500);

/// Spans a config load, whose providers, rule sets and url-test picks land
/// over a few seconds, so an exit moving with each costs one probe more.
const probeThrottleDuration = Duration(seconds: 5);

/// Covers a start, which moves the route three times within about 150 ms
/// (`proxied`, then the listeners, then the Android TUN).
const probeMoveSettleDuration = Duration(milliseconds: 300);

const downloadTimeoutDuration = Duration(seconds: 20);

/// Far past any subscription; a larger body is refused before it fills memory.
const maxDownloadBytes = 64 << 20;

/// A healthy source answers within a second; past this the outbound is down.
const outboundIpTimeoutDuration = Duration(seconds: 6);

/// The Core may spend a method's own timeout twice, once queueing for a probe
/// slot and once on the request, before the transport is considered
/// unresponsive. [budgetFactor] covers methods that spend it more than once.
Duration coreGuardFor(int timeout, {int budgetFactor = 2}) =>
    Duration(milliseconds: timeout * budgetFactor) + const Duration(seconds: 5);

/// Kept in step with serviceSweepBudgetFactor in core/service_check.go.
const serviceSweepBudgetFactor = 6;

const coreConnectionWaitDuration = Duration(seconds: 10);

/// Keep at or below the Core's delay-test concurrency (`delayTestConcurrency`
/// in core/delay.go).
const maxConcurrentDelayTests = 32;
const maxConcurrentImports = 4;
const maxConcurrentIconLoads = 8;

const renderThrottleDuration = Duration(milliseconds: 300);
const defaultUpdateDuration = Duration(days: 1);
const MMDB = 'GEOIP.metadb';
const ASN = 'ASN.mmdb';
const GEOIP = 'GEOIP.dat';
const GEOSITE = 'GEOSITE.dat';

final double kHeaderHeight = getWindowHeaderHeight(
  isDesktop: system.isDesktop,
  isMacOS: system.isMacOS,
);
const profilesDirectoryName = 'profiles';
const providersDirectoryName = 'providers';
const proxiesProviderDirectoryName = 'proxies';
const rulesProviderDirectoryName = 'rules';

const localhost = '127.0.0.1';
const clashConfigKey = 'clash_config';
const configKey = 'config';
const systemDnsRecordKey = 'system_dns_record';
const systemProxyAppliedKey = 'system_proxy_applied';
const bootRecordKey = 'boot_record';
const appliedConfigMd5Key = 'applied_config_md5';
const defaultSystemDnsFallback = '1.1.1.1';
const repository = 'vnxAPPS/vnxmatrix-client';
const maxMobileWidth = 600;
const maxLaptopWidth = 840;
const defaultTestUrl = 'https://www.gstatic.com/generate_204';
// Outside ui/, which an older MetaCubeXD fills and a profile's own external-ui
// may have mihomo wipe on its next dashboard update.
const defaultExternalUi = 'zashboard';
const defaultExternalUiUrl =
    'https://github.com/Zephyruso/zashboard/releases/latest/download/dist-cdn-fonts.zip';

const shareLinkSchemes = {
  'hysteria',
  'hysteria2',
  'hy2',
  'hysteria2+realm',
  'hy2+realm',
  'tuic',
  'trojan',
  'vless',
  'vmess',
  'ss',
  'ssr',
  'socks',
  'socks5',
  'socks5h',
  'anytls',
  'mierus',
};

const stringListEquality = ListEquality<String>();
const intListEquality = ListEquality<int>();
const ruleListEquality = ListEquality<Rule>();
const scriptListEquality = ListEquality<Script>();
const profileListEquality = ListEquality<Profile>();
const proxyGroupsEquality = ListEquality<ProxyGroup>();
const customProxiesEquality = ListEquality<CustomProxy>();
const clashProviderListEquality = ListEquality<ClashProvider>();
const iconSetListEquality = ListEquality<IconSet>();
const hotKeyActionListEquality = ListEquality<HotKeyAction>();
const stringAndStringMapEntryListEquality =
    ListEquality<MapEntry<String, String>>();
const keyboardModifierListEquality = SetEquality<KeyboardModifier>();

const proxiesListStoreKey = PageStorageKey<String>('proxies_list');
const toolsStoreKey = PageStorageKey<String>('tools');
const profilesStoreKey = PageStorageKey<String>('profiles');

const defaultPrimaryColor = 0xFF3BE08C;

const maxLogsLength = 5000;
const maxRequestsLength = 2000;
const maxDnsQueriesLength = 3000;
const pausedMaxLogsLength = maxLogsLength * 2;
const pausedMaxRequestsLength = maxRequestsLength * 2;
const pausedMaxDnsQueriesLength = maxDnsQueriesLength * 2;

const trafficSampleLength = 30;

// iOS 27's system colors but the deeper blue of earlier iOS, in the order of the
// macOS accent colors.
const defaultPrimaryColors = [
  defaultPrimaryColor,
  0xFF007AFF,
  0xFFCB30E0,
  0xFFFF2D55,
  0xFFFF383C,
  0xFFFF8D28,
  0xFFFFCC00,
  0xFF34C759,
  0xFF8E8E93,
];

const scriptTemplate = '''
const main = (config) => {
  return config;
}''';

const backupDatabaseName = 'database.sqlite';
const configJsonName = 'config.json';
