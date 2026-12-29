import 'dart:io';

import 'package:path/path.dart' as p;

/// The name setup.dart gives a Windows or Linux pre-release's executable.
const preExecutableName = 'FlClashXPre';

bool isPreExecutable(String executable) {
  final context = executable.contains(r'\') ? p.windows : p.posix;
  return context.basenameWithoutExtension(executable) == preExecutableName;
}

final bool isPreDesktopApp =
    (Platform.isWindows || Platform.isLinux) &&
    isPreExecutable(Platform.resolvedExecutable);

/// vnxMATRIX: служба Windows-версии, своя, чтобы не занять службу FlClashX,
/// если он стоит на том же компьютере. setup.dart переименовывает в неё
/// FlClashXHelperService.exe при упаковке; то же имя в services/helper.
const vnxWindowsHelperService = 'vnxMATRIXHelperService';

String helperServiceFor({required bool pre, bool? windows}) => pre
    ? 'FlClashXPreHelperService'
    : (windows ?? Platform.isWindows)
    ? vnxWindowsHelperService
    : 'FlClashXHelperService';

String helperPortKeyFor(String service) =>
    'SYSTEM\\CurrentControlSet\\Services\\$service\\Runtime';

String helperSocketPathFor({required bool pre}) =>
    '/run/${pre ? 'flclashx-pre' : 'flclashx'}/helper.sock';

String helperUnitPathFor({required bool pre}) =>
    '/etc/systemd/system/${pre ? 'flclashx-pre-helper' : 'flclashx-helper'}.service';
