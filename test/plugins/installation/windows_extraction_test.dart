/// `WindowsPlatformOps.expandArchive` is pure Dart (issue #63, U63-1): no
/// PowerShell, so nothing in the process environment can break it.
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:modular_cli_sdk/modular_cli_sdk.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// A real zip with nested `bin/` and `assets/` directories.
List<int> _zip(Map<String, String> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    final bytes = utf8.encode(entry.value);
    archive.addFile(ArchiveFile.bytes(entry.key, bytes));
  }
  return ZipEncoder().encode(archive);
}

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('sdk_extract_'));
  tearDown(() => root.deleteSync(recursive: true));

  File writeZip(Map<String, String> files) =>
      File(p.join(root.path, 'cx.zip'))..writeAsBytesSync(_zip(files));

  test('U63-1 nothing in lib/ shells out to Expand-Archive', () {
    final offenders = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            f.readAsStringSync().contains('Expand-Archive'))
          f.path,
    ];

    expect(offenders, isEmpty);
  });

  test('U63-1 extracts nested bin/ and assets/ with the right bytes', () async {
    final zip = writeZip({
      'bin/cx.exe': 'binary',
      'assets/deep/nested/a.txt': 'asset',
      'assets/b.txt': 'b',
    });
    final dest = Directory(p.join(root.path, 'out'))..createSync();

    await WindowsPlatformOps(
      binaryName: 'cx.exe',
      assetName: 'cx.zip',
      currentExecutable: p.join(root.path, 'never'),
    ).expandArchive(zip.path, dest.path);

    expect(
      File(p.join(dest.path, 'bin', 'cx.exe')).readAsStringSync(),
      'binary',
    );
    expect(
      File(
        p.join(dest.path, 'assets', 'deep', 'nested', 'a.txt'),
      ).readAsStringSync(),
      'asset',
    );
    expect(File(p.join(dest.path, 'assets', 'b.txt')).readAsStringSync(), 'b');
  });

  test('U63-1 works with PSModulePath set to the PowerShell 7 module '
      'directory', () async {
    final zip = writeZip({'bin/cx.exe': 'binary', 'assets/a.txt': 'a'});
    final dest = Directory(p.join(root.path, 'out'))..createSync();

    final result = await Process.run(
      Platform.resolvedExecutable,
      [
        'run',
        'test/plugins/installation/support/expand_archive_probe.dart',
        zip.path,
        dest.path,
      ],
      environment: {'PSModulePath': r'C:\Program Files\PowerShell\7\Modules'},
    );

    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(File(p.join(dest.path, 'bin', 'cx.exe')).existsSync(), isTrue);
    expect(File(p.join(dest.path, 'assets', 'a.txt')).existsSync(), isTrue);
  });

  test('U63-2 a corrupt zip is an error, not a silent success', () async {
    final zip = File(p.join(root.path, 'cx.zip'))
      ..writeAsStringSync('this is not a zip');
    final dest = Directory(p.join(root.path, 'out'))..createSync();

    await expectLater(
      WindowsPlatformOps(
        binaryName: 'cx.exe',
        assetName: 'cx.zip',
        currentExecutable: p.join(root.path, 'never'),
      ).expandArchive(zip.path, dest.path),
      throwsA(anything),
    );
  });

  test('an entry that climbs out of the destination is refused', () async {
    final zip = writeZip({'../escaped.txt': 'x'});
    final dest = Directory(p.join(root.path, 'out'))..createSync();

    await expectLater(
      WindowsPlatformOps(
        binaryName: 'cx.exe',
        assetName: 'cx.zip',
        currentExecutable: p.join(root.path, 'never'),
      ).expandArchive(zip.path, dest.path),
      throwsA(anything),
    );
    expect(File(p.join(root.path, 'escaped.txt')).existsSync(), isFalse);
  });
}
