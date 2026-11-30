import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import '../../command_exception.dart';
import '../../exit_codes.dart';
import 'cli_platform_ops.dart';

/// Starts a written cleanup script. See [WindowsPlatformOps.launchScript].
typedef ScriptLauncher = Future<void> Function(String scriptPath);

/// Windows implementation of [PlatformOps].
///
/// Extracted from macss's `WindowsPlatformOps` and inquiry's, which agreed on
/// every operation: PowerShell for environment variables (archive extraction
/// is pure Dart), and a rename-aside-then-detached-script dance for deleting a
/// directory that contains the running executable.
class WindowsPlatformOps implements PlatformOps {
  WindowsPlatformOps({
    required this.binaryName,
    required this.assetName,
    this.postInstallArguments = const ['version'],
    String? currentExecutable,
    ScriptLauncher? launchScript,
  }) : currentExecutable = currentExecutable ?? Platform.resolvedExecutable,
       launchScript = launchScript ?? launchDetached;

  @override
  final String binaryName;

  @override
  final String assetName;

  final List<String> postInstallArguments;

  /// The running executable cannot be deleted from inside its own process, so
  /// the removal is handed to a script that outlives it.
  @override
  bool get defersDeletion => true;

  /// The executable [scheduleDeletion] renames aside before scheduling the
  /// directory that contains it for deletion.
  ///
  /// **Injected, and that is not optional.** `Platform.resolvedExecutable`
  /// is this CLI's own compiled binary only when a compiled binary is what
  /// is running. Under `dart test` it is the Dart VM, so a test that
  /// reached the default would rename the Dart SDK's own executable. See
  /// [ReplaceInstallation.runningExecutable] in installation_plugin.dart,
  /// which the same reasoning already applies to.
  final String currentExecutable;

  /// Starts the cleanup script once it is written. A seam for the tests: the
  /// real one ([launchDetached]) outlives this process and deletes a
  /// directory.
  final ScriptLauncher launchScript;

  /// Runs [scriptPath] with `cmd.exe`, detached from this process.
  static Future<void> launchDetached(String scriptPath) async {
    await Process.start('cmd.exe', [
      '/c',
      scriptPath,
    ], mode: ProcessStartMode.detached);
  }

  /// Pure Dart, through `package:archive`: nothing is launched, so nothing in
  /// this process's environment (PowerShell 7's `PSModulePath`, which a
  /// Windows PowerShell child inherits and cannot load, silently extracting
  /// nothing) can break it (issue #63).
  ///
  /// Throws if the archive cannot be read, or if an entry would land outside
  /// [destDir].
  @override
  Future<void> expandArchive(String archivePath, String destDir) async {
    final archive = ZipDecoder().decodeBytes(
      await File(archivePath).readAsBytes(),
    );
    // The decoder returns an empty archive for bytes that are not a zip at
    // all; an archive with nothing in it is never a release.
    if (archive.isEmpty) {
      throw FormatException('$archivePath is not a zip archive, or is empty.');
    }
    final root = p.normalize(p.absolute(destDir));
    for (final entry in archive) {
      final target = p.normalize(p.join(root, entry.name));
      if (!p.isWithin(root, target)) {
        throw FormatException(
          'Archive entry "${entry.name}" is outside the destination.',
        );
      }
      if (entry.isFile) {
        final file = File(target)..createSync(recursive: true);
        await file.writeAsBytes(entry.content);
      } else {
        Directory(target).createSync(recursive: true);
      }
    }
  }

  @override
  String? getEnvVariable(String name) {
    final result = Process.runSync('powershell', [
      '-NoProfile',
      '-Command',
      '[System.Environment]::GetEnvironmentVariable("$name", "User")',
    ]);
    if (result.exitCode != 0) return null;
    final value = (result.stdout as String).trim();
    return value.isEmpty ? null : value;
  }

  @override
  Future<void> setEnvVariable(String name, String value) async {
    Process.runSync('powershell', [
      '-NoProfile',
      '-Command',
      '[System.Environment]::SetEnvironmentVariable("$name", "$value", "User")',
    ]);
  }

  @override
  Future<ProcessResult> runPostInstall(String installDir, {Duration? timeout}) {
    final result = Process.run(
      p.join(installDir, 'bin', binaryName),
      postInstallArguments,
    );
    if (timeout == null) return result;
    return result.timeout(
      timeout,
      onTimeout: () => throw TimeoutException(
        '$binaryName did not finish within ${timeout.inSeconds}s',
      ),
    );
  }

  /// Moves the running executable aside, writes a cleanup script of its own
  /// (a path unique to this call) and starts it detached.
  ///
  /// If the executable exists and cannot be renamed, nothing is started and
  /// this throws `uninstall-failed`: the directory could not be removed, and
  /// saying it was scheduled would be a lie. An executable that is already
  /// gone (an earlier attempt renamed it) is not an error.
  @override
  Future<void> scheduleDeletion(String dir) async {
    final currentExe = File(currentExecutable);
    if (currentExe.existsSync()) {
      try {
        currentExe.renameSync('$currentExecutable.bak');
      } on FileSystemException catch (e) {
        throw CommandException(
          id: 'uninstall-failed',
          message:
              'Could not move $currentExecutable aside, so $dir was not '
              'scheduled for removal: ${e.message}. Your PATH was already '
              'updated by the previous step; the installation was left in '
              'place.',
          exitCode: ExitCode.genericError,
        );
      }
    }

    // A temp batch script, to avoid cmd.exe quoting issues: Dart escapes "
    // in Process.start args, but cmd doesn't understand \". The directory
    // is written directly into the script rather than passed as an
    // argument, for the same reason. Its path is unique to this call, so two
    // uninstalls (or one that overlaps a script still finishing) never
    // overwrite each other's.
    final scratch = Directory.systemTemp.createTempSync(
      '${binaryName}_cleanup_',
    );
    final bat = File(p.join(scratch.path, 'cleanup.cmd'));
    bat.writeAsStringSync(_cleanupScript(dir));

    await launchScript(bat.path);
  }

  /// The cleanup script [scheduleDeletion] writes and runs.
  ///
  /// Retries up to 40 times, 250 ms apart (about 10 s in total), stopping
  /// as soon as the directory is gone: parity with docmd's own
  /// pre-InstallationPlugin cleanup script (a PowerShell equivalent — see
  /// `uninstall.dart`'s `_windowsUninstallScript` before commit
  /// `7055232`), which used the same 40-attempts/250ms budget and this
  /// carries over unchanged (issue #40, defect 2). The previous version of
  /// this script waited `timeout /t 2` exactly once, so an executable still
  /// locked past that single 2 s window (a slow exit, antivirus, an
  /// indexer) was left behind for good.
  ///
  /// The loop runs in a single PowerShell process because cmd.exe has no
  /// sub-second sleep. `ping -n 1 -w 250 127.0.0.1` does not wait 250 ms
  /// (`-w` is a reply timeout and localhost replies at once), so 40 of
  /// them cost only process startup: under 1 s from a console and 7.7 to
  /// 9.5 s from a detached process. PowerShell reads the path from the
  /// `target` environment variable the script sets, never from its own
  /// command text, so no PowerShell quoting is involved, and
  /// `-LiteralPath` keeps `[`, `]` and `*` literal.
  ///
  /// [dir] is embedded directly in the script text, not passed as a
  /// argument on the command line: this is an internal cleanup script on a
  /// path the SDK itself controls, not a user-facing alias shim (the #37
  /// concerns do not apply), but the value still has to be escaped
  /// correctly for the batch language it is written in. `%` is doubled to
  /// `%%`, the standard way to write a literal percent sign in a `.cmd`
  /// file (an unescaped `%word%` is read as an environment variable
  /// reference, silently substituting whatever that variable holds, or
  /// nothing at all, in place of a real path segment). Wrapping every use
  /// of the resulting `%target%` value in double quotes is enough to make
  /// spaces, `&` and `^` literal: cmd.exe's line parser treats all three as
  /// plain characters inside a quoted string.
  static String _cleanupScript(String dir) {
    final escaped = dir.replaceAll('%', '%%');
    return '@echo off\r\n'
        'setlocal\r\n'
        'set "target=$escaped"\r\n'
        'powershell -NoProfile -NonInteractive -WindowStyle Hidden -Command "'
        r'for ($i = 0; $i -lt 40; $i++) { '
        r'Remove-Item -LiteralPath $env:target -Recurse -Force '
        '-ErrorAction SilentlyContinue; '
        r'if (-not (Test-Path -LiteralPath $env:target)) { break }; '
        'Start-Sleep -Milliseconds 250 }"\r\n'
        'del "%~f0"\r\n';
  }
}
