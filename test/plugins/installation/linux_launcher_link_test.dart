@TestOn('linux')
library;

/// `uninstall` removes the `~/.local/bin/<binary>` symlink the Linux install
/// script created (issue #42, U42-1 to U42-4), and only that symlink.
///
/// HOME is injected (`UninstallCommand.home`) so a test never looks at the
/// real one; the install directory and the real `LinuxPlatformOps` are all in
/// a temp directory.
import 'dart:io';

import 'package:modular_cli_sdk/modular_cli_sdk.dart';
import 'package:modular_cli_sdk/testing.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Directory installDir;
  late Directory home;
  late String linkPath;

  setUp(() {
    root = Directory.systemTemp.createTempSync('mcs_linux_link_');
    installDir = Directory(p.join(root.path, '.cx'))..createSync();
    File(p.join(installDir.path, 'bin', 'cx'))
      ..createSync(recursive: true)
      ..writeAsStringSync('#!/bin/sh\n');
    home = Directory(p.join(root.path, 'home'))..createSync();
    Directory(p.join(home.path, '.local', 'bin')).createSync(recursive: true);
    linkPath = p.join(home.path, '.local', 'bin', 'cx');
  });

  tearDown(() => root.deleteSync(recursive: true));

  UninstallCommand uninstall() => UninstallCommand(
    UninstallInput(installDir: installDir.path),
    config: const CliInstallationConfig(
      repository: 'ccisnedev/calculatrix',
      executable: 'cx',
      assets: {'linux': 'cx-linux.tar.gz'},
    ),
    platformOps: LinuxPlatformOps(
      binaryName: 'cx',
      assetName: 'cx-linux.tar.gz',
    ),
    home: home.path,
  );

  Future<List<String>> plannedVerbs() async => [
    for (final p in await previewCommand(uninstall())) p.verb,
  ];

  void expectUntouched() {
    expect(
      FileSystemEntity.typeSync(linkPath, followLinks: false),
      isNot(FileSystemEntityType.notFound),
    );
  }

  test('U42-1 a symlink to <installDir>/bin/<binary> is removed by '
      '--apply', () async {
    Link(linkPath).createSync(p.join(installDir.path, 'bin', 'cx'));

    final execution = await runCommand(uninstall());

    expect(execution.failure, isNull);
    expect(
      FileSystemEntity.typeSync(linkPath, followLinks: false),
      FileSystemEntityType.notFound,
    );
    expect(installDir.existsSync(), isFalse);
  });

  test('U42-1 a relative symlink to the same file is removed too', () async {
    Link(linkPath).createSync(
      p.relative(
        p.join(installDir.path, 'bin', 'cx'),
        from: p.dirname(linkPath),
      ),
    );

    await runCommand(uninstall());

    expect(
      FileSystemEntity.typeSync(linkPath, followLinks: false),
      FileSystemEntityType.notFound,
    );
  });

  test(
    'U42-2 a regular file is left untouched and uninstall succeeds',
    () async {
      File(linkPath).writeAsStringSync('mine');

      final execution = await runCommand(uninstall());

      expect(execution.failure, isNull);
      expect(File(linkPath).readAsStringSync(), 'mine');
      expect(installDir.existsSync(), isFalse);
    },
  );

  test('U42-2 a symlink to anything else is left untouched and uninstall '
      'succeeds', () async {
    final other = File(p.join(root.path, 'other', 'cx'))
      ..createSync(recursive: true);
    Link(linkPath).createSync(other.path);

    final execution = await runCommand(uninstall());

    expect(execution.failure, isNull);
    expect(Link(linkPath).targetSync(), other.path);
    expectUntouched();
  });

  test('U42-3 a missing link is not an error', () async {
    final execution = await runCommand(uninstall());

    expect(execution.failure, isNull);
    expect(installDir.existsSync(), isFalse);
  });

  group('U42-4 the plan lists the removal when, and only when, it applies', () {
    test('ours: listed, as its own step before the deletion', () async {
      Link(linkPath).createSync(p.join(installDir.path, 'bin', 'cx'));

      expect(await plannedVerbs(), ['unset', 'unlink', 'delete']);
      final previews = await previewCommand(uninstall());
      expect(previews[1].target, linkPath);
    });

    test('a regular file: not listed', () async {
      File(linkPath).writeAsStringSync('mine');
      expect(await plannedVerbs(), ['unset', 'delete']);
    });

    test('a symlink elsewhere: not listed', () async {
      Link(linkPath).createSync(p.join(root.path, 'elsewhere'));
      expect(await plannedVerbs(), ['unset', 'delete']);
    });

    test('missing: not listed', () async {
      expect(await plannedVerbs(), ['unset', 'delete']);
    });

    test('--plan and --apply agree', () async {
      Link(linkPath).createSync(p.join(installDir.path, 'bin', 'cx'));
      final command = uninstall();

      final planned = [for (final p in await previewCommand(command)) p.verb];
      final done = [
        for (final o in (await runCommand(command)).outcomes) o.verb,
      ];

      expect(done, planned);
    });
  });
}
