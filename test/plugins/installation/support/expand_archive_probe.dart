/// Child process for `windows_extraction_test.dart` (issue #63, U63-1):
/// extracts the zip given as the first argument into the directory given as
/// the second, through `WindowsPlatformOps.expandArchive`, and exits 0.
///
/// Run by the test with `PSModulePath` pointing at PowerShell 7's module
/// directory, the environment a process launched from `pwsh` inherits, and
/// the one in which the old `Expand-Archive` call failed silently.
library;

import 'package:modular_cli_sdk/modular_cli_sdk.dart';

Future<void> main(List<String> args) async {
  final ops = WindowsPlatformOps(binaryName: 'cx.exe', assetName: 'cx.zip');
  await ops.expandArchive(args[0], args[1]);
}
