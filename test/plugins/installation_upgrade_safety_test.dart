/// `upgrade --apply` never leaves a broken installation (issue #63): the
/// archive is extracted and verified in a staging directory first, and the
/// running executable is put back if anything fails after it was moved aside.
///
/// Everything here runs against real files in a temp directory. The running
/// executable is a stand-in inside it, never `Platform.resolvedExecutable`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:modular_cli_sdk/modular_cli_sdk.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../doubles.dart';
import 'installation_doubles.dart';

/// Relative path to base64 of the content, for every file under [dir].
Map<String, String> _listing(Directory dir) => {
  for (final e in dir.listSync(recursive: true).whereType<File>())
    p.relative(e.path, from: dir.path): base64.encode(e.readAsBytesSync()),
};

void main() {
  late Directory root;
  late Directory installDir;
  late File exe;

  setUp(() {
    root = Directory.systemTemp.createTempSync('sdk_upgrade_safety_');
    installDir = Directory(p.join(root.path, 'install'))..createSync();
    exe = File(p.join(installDir.path, 'bin', 'cx'))
      ..createSync(recursive: true)
      ..writeAsStringSync('the outgoing binary');
    File(p.join(installDir.path, 'assets', 'old.txt'))
      ..createSync(recursive: true)
      ..writeAsStringSync('old asset');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  ReplaceInstallation step(
    FakePlatformOps ops, {
    bool verifyAfterInstall = true,
  }) => ReplaceInstallation(
    platformOps: ops,
    installDir: installDir.path,
    from: '1.0.0',
    to: '2.0.0',
    asset: 'cx.zip',
    downloadUrl: 'https://example.invalid/cx.zip',
    verifyAfterInstall: verifyAfterInstall,
    downloader: (url, destination) async =>
        File(destination).writeAsStringSync('an archive'),
    progress: MemorySink(),
    runningExecutable: exe.path,
  );

  Future<Object?> failureOf(ReplaceInstallation s) async {
    try {
      await s.perform(StepContext(const {}));
    } on Object catch (e) {
      return e;
    }
    return null;
  }

  Matcher upgradeFailed() => isA<CommandException>()
      .having((e) => e.id, 'id', 'upgrade-failed')
      .having((e) => e.exitCode, 'exitCode', isNot(ExitCode.ok));

  /// Makes copying the staged tree over [installDir] fail: `assets` is a file
  /// in the installation and a directory in the staged tree.
  FakePlatformOps blockCopy() {
    Directory(p.join(installDir.path, 'assets')).deleteSync(recursive: true);
    File(p.join(installDir.path, 'assets')).writeAsStringSync('in the way');
    return FakePlatformOps(
      stagedFiles: {'bin/cx': 'the new binary', 'assets/new.txt': 'x'},
    );
  }

  group('U63-2 a failed extraction or a binary-less archive changes '
      'nothing', () {
    test('extraction fails', () async {
      final before = _listing(installDir);

      final error = await failureOf(
        step(FakePlatformOps(expandArchiveError: Exception('corrupt zip'))),
      );

      expect(error, upgradeFailed());
      expect(_listing(installDir), before);
    });

    test('the archive has no bin/<binaryName>', () async {
      final before = _listing(installDir);

      final error = await failureOf(
        step(FakePlatformOps(stagedFiles: {'assets/new.txt': 'x'})),
      );

      expect(error, upgradeFailed());
      expect((error as CommandException).message, contains('bin'));
      expect(_listing(installDir), before);
    });
  });

  group('U63-3 verification runs against the staged binary', () {
    test('a staged binary that exits 3 fails the upgrade and installDir is '
        'unchanged', () async {
      final before = _listing(installDir);
      String? verifiedDir;
      var existedThere = false;
      final ops = FakePlatformOps(
        postInstallResult: ProcessResult(0, 3, '', 'boom'),
        onRunPostInstall: (dir) {
          verifiedDir = dir;
          existedThere = File(p.join(dir, 'bin', 'cx')).existsSync();
        },
      );

      final error = await failureOf(step(ops));

      expect(error, upgradeFailed());
      expect((error as CommandException).message, contains('3'));
      expect(verifiedDir, isNot(installDir.path));
      expect(existedThere, isTrue);
      expect(_listing(installDir), before);
    });

    test('a staged binary that cannot even start fails the same way', () async {
      final before = _listing(installDir);

      final error = await failureOf(
        step(FakePlatformOps(runPostInstallError: Exception('no such file'))),
      );

      expect(error, upgradeFailed());
      expect(_listing(installDir), before);
    });

    test(
      'verifyAfterInstall: false skips it, and the upgrade goes through',
      () async {
        final ops = FakePlatformOps(
          postInstallResult: ProcessResult(0, 3, '', 'boom'),
        );

        await step(
          ops,
          verifyAfterInstall: false,
        ).perform(StepContext(const {}));

        expect(ops.calls.any((c) => c.startsWith('runPostInstall')), isFalse);
        expect(exe.readAsStringSync(), 'the new binary');
      },
    );
  });

  group(
    'U63-2/3 end to end on Windows: a real zip, a real staged binary',
    () {
      void seedRunning() => File(
        p.join(installDir.path, 'bin', 'cx.cmd'),
      ).writeAsStringSync('@exit /b 0\r\n');

      Future<Object?> upgradeWith(String stagedScript) async {
        final archive = Archive()
          ..addFile(ArchiveFile.bytes('bin/cx.cmd', utf8.encode(stagedScript)))
          ..addFile(ArchiveFile.bytes('assets/new.txt', utf8.encode('x')));
        final zip = ZipEncoder().encode(archive);
        final running = File(p.join(installDir.path, 'bin', 'cx.cmd'));
        return failureOf(
          ReplaceInstallation(
            platformOps: WindowsPlatformOps(
              binaryName: 'cx.cmd',
              assetName: 'cx.zip',
              currentExecutable: running.path,
            ),
            installDir: installDir.path,
            from: '1.0.0',
            to: '2.0.0',
            asset: 'cx.zip',
            downloadUrl: 'https://example.invalid/cx.zip',
            downloader: (url, destination) async =>
                File(destination).writeAsBytesSync(zip),
            progress: MemorySink(),
            runningExecutable: running.path,
          ),
        );
      }

      test('a staged binary that exits 3: upgrade-failed, installDir '
          'unchanged', () async {
        seedRunning();
        final before = _listing(installDir);

        final error = await upgradeWith('@exit /b 3\r\n');

        expect(error, upgradeFailed());
        expect(_listing(installDir)['bin\\cx.cmd'], before['bin\\cx.cmd']);
        expect(
          File(p.join(installDir.path, 'assets', 'new.txt')).existsSync(),
          isFalse,
        );
      });

      test('a staged binary that exits 0: installed', () async {
        seedRunning();
        final error = await upgradeWith('@exit /b 0\r\n');

        expect(error, isNull);
        expect(
          File(p.join(installDir.path, 'assets', 'new.txt')).existsSync(),
          isTrue,
        );
        expect(
          File(p.join(installDir.path, 'bin', 'cx.cmd.bak')).existsSync(),
          isFalse,
        );
      });
    },
    testOn: 'windows',
  );

  group('U63-4 a failure after the executable moved restores it', () {
    test('the original bytes are back at bin/<binaryName> and the error says '
        'so', () async {
      final error = await failureOf(step(blockCopy()));

      expect(error, upgradeFailed());
      expect(
        (error as CommandException).message,
        contains('previous version 1.0.0 was restored'),
      );
      expect(exe.readAsStringSync(), 'the outgoing binary');
      expect(File('${exe.path}.bak').existsSync(), isFalse);
    });
  });

  group('U63-5 the backup goes only once the installation succeeded', () {
    test('success installs the new tree and leaves no .bak', () async {
      final ops = FakePlatformOps(
        stagedFiles: {'bin/cx': 'the new binary', 'assets/new.txt': 'x'},
      );

      await step(ops).perform(StepContext(const {}));

      expect(exe.readAsStringSync(), 'the new binary');
      expect(
        File(p.join(installDir.path, 'assets', 'new.txt')).readAsStringSync(),
        'x',
      );
      expect(File('${exe.path}.bak').existsSync(), isFalse);
    });

    test('a failure keeps the backup until it has been put back', () async {
      await failureOf(step(blockCopy()));

      // Had the backup been deleted first, there would be nothing to restore.
      expect(exe.readAsStringSync(), 'the outgoing binary');
    });
  });

  group('U63-6 a failed upgrade does not claim anything else', () {
    test('stdout carries neither "Already on the latest version" nor '
        '"Upgraded", and the exit is non-zero with upgrade-failed', () async {
      final plugin = _HarnessPlugin(
        UpgradeCommand(
          UpgradeInput(installDir: installDir.path),
          config: CliInstallationConfig(
            repository: 'ccisnedev/calculatrix',
            executable: 'cx',
            assets: {Platform.operatingSystem: 'cx.zip'},
          ),
          currentVersion: '1.0.0',
          releaseSource: FakeReleaseSource(
            releases: [
              CliRelease(
                tagName: 'v2.0.0',
                assets: [
                  CliReleaseAsset(
                    name: 'cx.zip',
                    downloadUrl: 'https://example.invalid/cx.zip',
                  ),
                ],
              ),
            ],
          ),
          platformOps: FakePlatformOps(
            expandArchiveError: Exception('corrupt zip'),
          ),
          downloader: (url, destination) async =>
              File(destination).writeAsStringSync('an archive'),
          progress: MemorySink(),
          runningExecutable: exe.path,
        ),
      );
      final cli = ModularCli(
        suggestionDistance: 2,
        name: 'cx',
        version: '1.0.0',
      )..plugin(plugin);

      final out = MemorySink();
      final err = MemorySink();
      final code = await cli.run(
        ['upgrade', '--apply', '--autoapprove'],
        stdout: out,
        stderr: err,
      );

      expect(code, isNot(ExitCode.ok));
      expect(out.output, isNot(contains('Already on the latest version')));
      expect(out.output, isNot(contains('Upgraded')));
      expect(err.output, contains('upgrade-failed'));
    });

    test('a successful upgrade still says Upgraded', () {
      final output = UpgradeOutput(
        previousVersion: '1.0.0',
        newVersion: '2.0.0',
        upgraded: true,
      );
      expect(output.toText(), contains('✓ Upgraded: 1.0.0 → 2.0.0'));
    });
  });
}

/// Registers one pre-built [UpgradeCommand], so the whole `--apply` flow can
/// run through [ModularCli] with every seam of the command injected, which
/// `InstallationPlugin` itself does not expose.
class _HarnessPlugin implements CliPlugin {
  _HarnessPlugin(this.command);

  final UpgradeCommand command;

  @override
  CliPluginManifest get manifest => CliPluginManifest(
    id: 'test.upgrade_harness',
    displayName: 'Upgrade harness',
    version: '1.0.0',
    hostApiVersion: '^$cliPluginHostApiVersion',
  );

  @override
  void setup(CliPluginHost host) {
    host.registerCommand<UpgradeInput, UpgradeOutput>(
      'upgrade',
      (req) => command,
      globals: true,
      description: 'Upgrade',
    );
  }
}
