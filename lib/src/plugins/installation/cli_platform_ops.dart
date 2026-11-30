import 'dart:io';

import 'linux_platform_ops.dart';
import 'windows_platform_ops.dart';

/// How long a best-effort post-install step, such as inquiry's own host
/// redeploy, may take before it is abandoned. Generous enough for a cold
/// filesystem, short enough that a stalled step reports rather than hanging
/// the terminal.
///
/// Not applied automatically: pass it as [PlatformOps.runPostInstall]'s
/// `timeout` from a step that wants it bounded. The hard-fail verification
/// this SDK runs by default (`CliInstallationConfig.verifyAfterInstall`)
/// does not, matching macss, which never bounds it.
const postInstallTimeout = Duration(seconds: 60);

/// Cross-platform abstraction for the OS-specific shell operations `upgrade`
/// and `uninstall` need: archive extraction, environment variables, running
/// the freshly installed binary, and scheduling a directory's deletion.
///
/// Extracted from macss's `targets/platform_ops.dart` and inquiry's
/// `hosts/platform_ops.dart`, which agreed on every member here. Path
/// manipulation is NOT part of this abstraction: use `package:path`.
abstract class PlatformOps {
  /// The compiled binary name for this platform (e.g. `macss.exe` or
  /// `macss`).
  String get binaryName;

  /// The release asset name for this platform (e.g. `macss-windows-x64.zip`).
  String get assetName;

  /// Extract an archive to [destDir].
  ///
  /// Windows: pure Dart (`package:archive`), no PowerShell. Linux/macOS:
  /// `tar xzf`. [ReplaceInstallation] extracts into a staging directory it
  /// owns, never straight into the installation.
  Future<void> expandArchive(String archivePath, String destDir);

  /// Read a system environment variable. Returns `null` if not set.
  String? getEnvVariable(String name);

  /// Write a system environment variable.
  ///
  /// A no-op on Linux/macOS: persistent PATH changes there are made by the
  /// install script, not at runtime.
  Future<void> setEnvVariable(String name, String value);

  /// Run the freshly installed binary at `<installDir>/bin/<binaryName>`
  /// with this configuration's post-install arguments.
  ///
  /// With no [timeout] (the default), waits for the child to finish, exactly
  /// as macss's own hard-fail verification does: there is nothing
  /// best-effort about it, so nothing here should be abandoned early. Pass
  /// [postInstallTimeout], or any other bound, for a best-effort step like
  /// inquiry's own host redeploy, which must never hang the terminal.
  ///
  /// Returns the child's result so the caller can report what actually
  /// happened: a step whose output is swallowed is indistinguishable from
  /// one that did nothing.
  Future<ProcessResult> runPostInstall(String installDir, {Duration? timeout});

  /// Schedule deletion of a directory after the current process exits.
  ///
  /// Windows: rename the running exe, spawn a detached `cmd /c` script that
  /// retries the deletion up to 40 times, 250 ms apart, so it succeeds once
  /// this process has exited. Linux/macOS: delete synchronously and throw on
  /// a real failure; a directory that is already gone is not an error.
  Future<void> scheduleDeletion(String dir);

  /// Whether [scheduleDeletion] only schedules the removal, which then
  /// happens after this process exits (Windows), as opposed to having done it
  /// by the time it returns (Linux).
  ///
  /// `uninstall` uses it to tell the truth: a deferred deletion is previewed
  /// and reported as `schedule`, not `delete`, and the result says the
  /// directory *will be* removed.
  ///
  /// New in 0.12.0: a custom [PlatformOps] implementation has to add it.
  bool get defersDeletion;

  /// Returns the implementation for the current OS, configured with
  /// [executable] (the base binary name, without a platform extension),
  /// [assets] (a release asset name per `Platform.operatingSystem`), and
  /// [postInstallArguments] (what [runPostInstall] passes to the binary).
  factory PlatformOps.current({
    required String executable,
    required Map<String, String> assets,
    List<String> postInstallArguments = const ['version'],
  }) {
    final os = Platform.operatingSystem;
    final assetName = assets[os];
    if (assetName == null) {
      throw UnsupportedError(
        'PlatformOps: no release asset configured for OS "$os". '
        'Configured platforms: ${assets.keys.join(', ')}.',
      );
    }
    if (Platform.isWindows) {
      return WindowsPlatformOps(
        binaryName: '$executable.exe',
        assetName: assetName,
        postInstallArguments: postInstallArguments,
      );
    }
    if (Platform.isLinux) {
      return LinuxPlatformOps(
        binaryName: executable,
        assetName: assetName,
        postInstallArguments: postInstallArguments,
      );
    }
    // Only Windows and Linux are supported, matching macss's and inquiry's
    // own PlatformOps.current() factories exactly: both throw for any OS
    // other than the two above, macOS included. Neither ships a macOS build,
    // so there is nothing to extract, and a shared SDK plugin should not
    // invent macOS-specific behavior no CLI depending on it actually needs.
    throw UnsupportedError('PlatformOps: unsupported OS "$os"');
  }
}
