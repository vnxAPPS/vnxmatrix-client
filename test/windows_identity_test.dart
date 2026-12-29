// vnxMATRIX: Windows-версия не должна задевать FlClashX на том же компьютере.
// Установщик FlClashX закрывает FlClashX.exe, останавливает и удаляет службу
// FlClashXHelperService и предлагает удалить %APPDATA%\com.follow\clashx.
// Если бы наш установщик унаследовал эти имена, он сделал бы то же самое
// с чужой программой.
import 'dart:io';

import 'package:fl_clash/common/desktop_channel.dart';
import 'package:test/test.dart';

import '../setup.dart' as setup;

void main() {
  final template = File(
    'windows/packaging/exe/inno_setup.iss',
  ).readAsStringSync();
  final config = <String, String>{};
  for (final line in File(
    'windows/packaging/exe/make_config.yaml',
  ).readAsLinesSync()) {
    final match = RegExp(r'^(\w+): (.+)$').firstMatch(line);
    if (match != null) config[match[1]!] = match[2]!;
  }

  String render() => setup.renderInnoSetup(
    template,
    config: config,
    version: '0.5.13',
    arch: 'amd64',
    sourceDir: r'C:\build',
    outputDir: r'C:\dist',
    outputBaseName: 'FlClashX-windows-amd64-setup',
    rootDir: r'C:\repo',
    identity: setup.windowsIdentityOf('stable'),
  );

  group('vnxMATRIX for Windows', () {
    test('keeps its own installer id, name and publisher', () {
      expect(config['app_id'], '1E89F706-1B37-4D56-A036-6CB998291BC3');
      expect(config['display_name'], 'vnxMATRIX');
      expect(config['publisher'], 'vnxAPPS');
      expect(setup.windowsIdentityOf('stable'), same(setup.vnxWindowsDesktop));
      expect(setup.windowsIdentityOf('dev'), same(setup.vnxWindowsDesktop));
      expect(setup.windowsIdentityOf('pre'), same(setup.preDesktop));
    });

    test(
      'installs apart from FlClashX and leaves its app, Helper and data',
      () {
        final script = render();
        expect(script, contains('AppId=1E89F706-1B37-4D56-A036-6CB998291BC3'));
        expect(script, contains('AppName=vnxMATRIX'));
        expect(script, contains(r'DefaultDirName={autopf}\vnxMATRIX'));
        expect(script, contains("HelperService = 'vnxMATRIXHelperService';"));
        expect(script, contains("KillProcess('vnxMATRIX.exe');"));
        expect(script, contains(r'{userappdata}\vnxAPPS\vnxMATRIX'));
        expect(script, contains('AdoptLegacy = False;'));
        expect(script, isNot(contains('D915C0D1-2F5B-4676-97D5-6D55F3EF45A4')));
        expect(script, isNot(contains("KillProcess('FlClashX.exe')")));
        expect(
          script,
          isNot(contains("HelperService = 'FlClashXHelperService'")),
        );
        expect(script, isNot(contains(r'com.follow\clashx')));
        expect(
          RegExp(r'\{\{([A-Z_]+)\}\}').allMatches(script).map((m) => m[1]),
          everyElement('NAME'),
        );
      },
    );

    test('renames the app and Helper in the staged bundle', () {
      final dir = Directory.systemTemp.createTempSync('vnx_bundle');
      addTearDown(() => dir.deleteSync(recursive: true));
      for (final name in ['FlClashX.exe', 'FlClashXHelperService.exe']) {
        File('${dir.path}/$name').writeAsStringSync('x');
      }
      setup.renameForChannel(dir.path, setup.vnxWindowsDesktop, ext: '.exe');
      expect(File('${dir.path}/vnxMATRIX.exe').existsSync(), isTrue);
      expect(
        File('${dir.path}/vnxMATRIXHelperService.exe').existsSync(),
        isTrue,
      );
      expect(File('${dir.path}/FlClashX.exe').existsSync(), isFalse);
    });

    test('the app, the Helper and the data folder agree on the names', () {
      expect(
        helperServiceFor(pre: false, windows: true),
        setup.vnxWindowsDesktop.helper,
      );
      expect(
        helperServiceFor(pre: false, windows: false),
        'FlClashXHelperService',
      );
      expect(
        File('services/helper/src/service/identity.rs').readAsStringSync(),
        contains(
          '#[cfg(windows)]\nconst STABLE_HELPER: &str = '
          '"${setup.vnxWindowsDesktop.helper}";',
        ),
      );
      final resource = File('windows/runner/Runner.rc').readAsStringSync();
      final parts = setup.vnxWindowsDesktop.windowsDataDir.split(r'\');
      expect(resource, contains('VALUE "CompanyName", "${parts[0]}"'));
      expect(resource, contains('VALUE "ProductName", "${parts[1]}"'));
    });
  });
}
