/// `uninstall` says what it does (issue #61): where the deletion is deferred
/// it is a `schedule`, not a `delete`, and a rename that fails stops it.
library;

import 'dart:io';

import 'package:modular_cli_sdk/modular_cli_sdk.dart';
import 'package:modular_cli_sdk/testing.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'installation_doubles.dart';

UninstallCommand _uninstall(FakePlatformOps ops, {String dir = '/fake/dir'}) =>
    UninstallCommand(
      UninstallInput(installDir: dir),
      config: const CliInstallationConfig(
        repository: 'ccisnedev/calculatrix',
        executable: 'cx',
        assets: {'linux': 'cx-linux', 'windows': 'cx-windows.exe'},
      ),
      platformOps: ops,
    );

void main() {
  group('U61-1 the deletion step is honest about being deferred', () {
    test('deferred: the plan previews "schedule"', () async {
      final previews = await previewCommand(
        _uninstall(FakePlatformOps(defersDeletion: true)),
      );

      expect(previews.map((p) => p.verb).toList(), ['unset', 'schedule']);
      expect(previews.last.target, '/fake/dir');
    });

    test('deferred: the outcome says "schedule" and the text says it will '
        'be removed', () async {
      final command = _uninstall(FakePlatformOps(defersDeletion: true));
      final execution = await runCommand(command);

      expect(execution.outcomes.map((o) => o.verb).toList(), [
        'unset',
        'schedule',
      ]);
      expect(
        command.describe(execution).toText(),
        'Uninstall scheduled: /fake/dir will be removed after this process '
        'exits. Restart your terminal to apply PATH changes.',
      );
    });

    test('immediate (Linux): still "delete" and "Uninstalled. ..."', () async {
      final command = _uninstall(FakePlatformOps());

      final previews = await previewCommand(command);
      expect(previews.map((p) => p.verb).toList(), ['unset', 'delete']);

      final execution = await runCommand(command);
      expect(execution.outcomes.last.verb, 'delete');
      expect(
        command.describe(execution).toText(),
        'Uninstalled. Restart your terminal to apply PATH changes.',
      );
    });

    test('deferred or not, plan and outcome use the same verb', () async {
      for (final defers in [true, false]) {
        final command = _uninstall(FakePlatformOps(defersDeletion: defers));
        final planned = (await previewCommand(command)).map((p) => p.verb);
        final done = (await runCommand(command)).outcomes.map((o) => o.verb);
        expect(done.toList(), planned.toList());
      }
    });
  });

  test('U42-5 on Windows the plan has no symlink step', () async {
    final previews = await previewCommand(
      _uninstall(FakePlatformOps(defersDeletion: true)),
    );

    expect(previews.map((p) => p.verb), isNot(contains('unlink')));
  }, testOn: 'windows');

  test('a preUninstallStep outcome is still reported as extra', () async {
    final command = UninstallCommand(
      UninstallInput(installDir: p.join(Directory.systemTemp.path, 'x')),
      config: CliInstallationConfig(
        repository: 'ccisnedev/calculatrix',
        executable: 'cx',
        assets: const {'linux': 'cx-linux', 'windows': 'cx-windows.exe'},
        preUninstallSteps: (dir, ops) => [_Custom()],
      ),
      platformOps: FakePlatformOps(defersDeletion: true),
    );

    final output = await applyCommand(command);

    expect(output.extra.map((e) => e['verb']), ['custom']);
  });
}

class _Custom implements Step {
  @override
  Preview preview() => Preview(verb: 'custom', target: 't');

  @override
  Future<Outcome> perform(StepContext context) async =>
      Outcome(verb: 'custom', target: 't');
}
