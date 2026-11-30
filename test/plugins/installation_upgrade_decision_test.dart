/// The upgrade decision (issue #62): whether `upgrade` has anything to do is a
/// semver comparison on both lookup paths, and the doctor `release` check
/// agrees with it.
library;

import 'dart:io';

import 'package:modular_cli_sdk/modular_cli_sdk.dart';
import 'package:modular_cli_sdk/testing.dart';
import 'package:test/test.dart';

import '../doubles.dart';
import 'installation_doubles.dart';

final String _asset = Platform.isWindows ? 'cx-windows.exe' : 'cx-linux';

CliInstallationConfig _config({String? tagPrefix}) => CliInstallationConfig(
  repository: 'ccisnedev/calculatrix',
  tagPrefix: tagPrefix,
  executable: 'cx',
  assets: const {'linux': 'cx-linux', 'windows': 'cx-windows.exe'},
);

CliRelease _release(String tag) => CliRelease(
  tagName: tag,
  assets: [CliReleaseAsset(name: _asset, downloadUrl: 'https://dl/asset')],
);

UpgradeCommand _upgrade({
  required String current,
  required String tag,
  String? tagPrefix,
}) => UpgradeCommand(
  UpgradeInput(installDir: '/fake/dir'),
  config: _config(tagPrefix: tagPrefix),
  currentVersion: current,
  releaseSource: FakeReleaseSource(releases: [_release(tag)]),
  platformOps: FakePlatformOps(),
  progress: MemorySink(),
  runningExecutable: '/fake/dir/bin/never-touched',
);

Future<Object?> _stepsError(UpgradeCommand command) async {
  try {
    await command.steps();
  } on Object catch (e) {
    return e;
  }
  return null;
}

void main() {
  group('U62-1 without a tagPrefix the decision compares semver', () {
    test('current 0.14.3 against latest v0.14.2: no steps, exit 0, and the '
        'plan says why', () async {
      final command = _upgrade(current: '0.14.3', tag: 'v0.14.2');

      expect(await previewCommand(command), isEmpty);
      expect(
        command.nothingToDo,
        'Current version 0.14.3 is newer than the latest release 0.14.2.',
      );

      final output = await applyCommand(command);
      expect(output.upgraded, isFalse);
      expect(output.exitCode, ExitCode.ok);
    });

    test('--plan through the CLI reports nothing to do for an ahead '
        'version', () async {
      final plugin = InstallationPlugin(
        config: _config(),
        releaseSource: FakeReleaseSource(releases: [_release('v0.14.2')]),
        platformOps: FakePlatformOps(),
      );
      final cli =
          ModularCli(suggestionDistance: 2, name: 'cx', version: '0.14.3')
            ..plugin(const DoctorPlugin())
            ..plugin(plugin);

      final out = MemorySink();
      final code = await cli.run(['upgrade', '--plan'], stdout: out);

      expect(code, ExitCode.ok);
      expect(out.output, contains('is newer than the latest release'));
    });
  });

  group('U62-2 equal and behind are unchanged', () {
    for (final prefix in [null, 'cli-v']) {
      final label = prefix == null ? 'no tagPrefix' : 'tagPrefix';
      final tag = prefix ?? 'v';

      test('$label: equal versions mean nothing to do', () async {
        final command = _upgrade(
          current: '1.2.3',
          tag: '${tag}1.2.3',
          tagPrefix: prefix,
        );

        expect(await previewCommand(command), isEmpty);
        expect(command.nothingToDo, 'Already on the latest version');
      });

      test('$label: behind means one replace step', () async {
        final previews = await previewCommand(
          _upgrade(current: '1.2.3', tag: '${tag}1.10.0', tagPrefix: prefix),
        );

        expect(previews.map((p) => p.verb).toList(), ['replace']);
      });
    }

    test('a bare tag with no v prefix still compares', () async {
      final previews = await previewCommand(
        _upgrade(current: '1.2.3', tag: '1.2.4'),
      );

      expect(previews.map((p) => p.verb).toList(), ['replace']);
    });
  });

  group('U62-3 a version that does not parse fails release-lookup-failed', () {
    for (final prefix in [null, 'cli-v']) {
      final label = prefix == null ? 'no tagPrefix' : 'tagPrefix';
      final tag = prefix ?? 'v';

      test('$label: an unparseable latest tag', () async {
        final error = await _stepsError(
          _upgrade(current: '1.0.0', tag: '${tag}nightly', tagPrefix: prefix),
        );

        expect(
          error,
          isA<CommandException>()
              .having((e) => e.id, 'id', 'release-lookup-failed')
              .having((e) => e.exitCode, 'exitCode', ExitCode.apiError),
        );
      });

      test('$label: an unparseable current version', () async {
        final error = await _stepsError(
          _upgrade(current: 'dev', tag: '${tag}1.0.0', tagPrefix: prefix),
        );

        expect(
          error,
          isA<CommandException>()
              .having((e) => e.id, 'id', 'release-lookup-failed')
              .having((e) => e.exitCode, 'exitCode', 2),
        );
      });
    }
  });

  group('U62-4 doctor and upgrade --plan agree', () {
    // current, latest tag, whether upgrade has a step, doctor status text
    final table = <(String, String, bool, String)>[
      ('0.14.3', 'v0.14.2', false, 'ok'),
      ('0.14.2', 'v0.14.2', false, 'ok'),
      ('0.14.1', 'v0.14.2', true, 'warning'),
    ];

    for (final (current, tag, hasStep, status) in table) {
      for (final prefix in [null, 'cli-v']) {
        final label = prefix == null ? 'no tagPrefix' : 'tagPrefix';
        final fullTag = prefix == null ? tag : tag.replaceFirst('v', prefix);

        test('$label: current $current, latest $fullTag', () async {
          final steps = await previewCommand(
            _upgrade(current: current, tag: fullTag, tagPrefix: prefix),
          );
          expect(steps.isNotEmpty, hasStep);

          final plugin = InstallationPlugin(
            config: _config(tagPrefix: prefix),
            releaseSource: FakeReleaseSource(releases: [_release(fullTag)]),
            platformOps: FakePlatformOps(),
          );
          final cli =
              ModularCli(suggestionDistance: 2, name: 'cx', version: current)
                ..plugin(const DoctorPlugin())
                ..plugin(plugin);
          final out = MemorySink();
          await cli.run(['doctor'], stdout: out);
          final line = out.output
              .split('\n')
              .firstWhere((l) => l.contains('release'));

          expect(line, contains(status));
          if (current == '0.14.3') {
            expect(line, contains('is newer than the latest release'));
          }
        });
      }
    }
  });

  test('U62-5 the ahead reason reads exactly as agreed', () async {
    final command = _upgrade(current: '2.0.0', tag: 'v1.9.9');
    await command.steps();

    expect(
      command.nothingToDo,
      'Current version 2.0.0 is newer than the latest release 1.9.9.',
    );
  });
}
