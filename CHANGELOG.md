# Changelog
All notable changes to this project will be documented in this file.

The format loosely follows [Keep a Changelog](https://keepachangelog.com/)
and the project adheres to [Semantic Versioning](https://semver.org/).

## 0.12.0

Issues [#63](https://github.com/ccisnedev/modular_cli_sdk/issues/63),
[#62](https://github.com/ccisnedev/modular_cli_sdk/issues/62),
[#61](https://github.com/ccisnedev/modular_cli_sdk/issues/61) and
[#42](https://github.com/ccisnedev/modular_cli_sdk/issues/42).

### Changed

- **`upgrade --apply` cannot leave a broken installation
  ([#63](https://github.com/ccisnedev/modular_cli_sdk/issues/63)).** The
  archive is extracted into a staging directory, `bin/<binary>` must be in
  it, and `verifyAfterInstall` runs the **staged** binary: a non-zero exit is
  a failure, not only a failure to start. Only then is the running
  executable moved aside to `<exe>.bak` and the staged tree copied over the
  installation. If anything fails after that, the executable is put back and
  the error says the previous version was restored. `<exe>.bak` is deleted
  only after success (a locked one is still left for the next upgrade).
  Every failure is a `CommandException` with id `upgrade-failed` and a
  non-zero exit code. The executable is now moved aside on Linux too.
  Not covered: if copying into the installation fails halfway, `assets/` may
  be left mixed; only the executable is restored
- **A failed upgrade no longer prints `Already on the latest version`**
  (nor `✓ Upgraded`): the failure case of `UpgradeOutput` (new `failed`
  field) says the upgrade did not complete, and the error follows
- **Windows archive extraction is pure Dart**, through the new `archive`
  dependency. `powershell Expand-Archive` is gone: launched from PowerShell 7,
  it inherited a `PSModulePath` it could not load and failed silently with
  exit code 0. An archive that is not a zip, or has an entry outside the
  destination, is an error
- **`upgrade` without a `tagPrefix` compares semver**
  ([#62](https://github.com/ccisnedev/modular_cli_sdk/issues/62)), like the
  `tagPrefix` path always did, instead of only checking that the versions
  differ: a current version ahead of the latest release (a downgrade) is
  nothing to do, with the reason `Current version X is newer than the latest
  release Y.` A version that does not parse as semver, on either side, is
  `release-lookup-failed` (exit 2) on both paths. The doctor `release` check
  and `upgrade --plan` decide through the same function and agree
- **Windows `uninstall` says what it does**
  ([#61](https://github.com/ccisnedev/modular_cli_sdk/issues/61)). The
  deletion step is `schedule`, in the plan and in the outcome, and the text
  reads `Uninstall scheduled: <dir> will be removed after this process
  exits. Restart your terminal to apply PATH changes.` (the JSON result
  gains `"scheduled": true`). Linux is unchanged: `delete` and
  `Uninstalled. ...`. The cleanup script has a unique path per run, and an
  executable that exists but cannot be renamed aside fails the step with
  `uninstall-failed` (no script is started; the message says PATH was
  already updated and the installation was left in place)
- **Linux `uninstall` removes the PATH symlink**
  ([#42](https://github.com/ccisnedev/modular_cli_sdk/issues/42)):
  `~/.local/bin/<binary>`, if and only if it is a symlink to
  `<installDir>/bin/<binary>`, shown in the plan as its own `unlink` step
  and only when it applies. A regular file or a link to anything else is left
  alone, and a missing link is not an error. `UninstallCommand` takes an
  optional `home` for tests

### For custom `PlatformOps` implementations

- `PlatformOps` has a new member, `bool get defersDeletion`: true when
  `scheduleDeletion` only schedules the removal for after the process exits
  (Windows), false when the directory is gone by the time it returns
  (Linux). A class that `implements PlatformOps` must add it
- `expandArchive` is now asked to extract into a staging directory, not into
  the installation, and `runPostInstall` is run against that staging
  directory
- `WindowsPlatformOps` gains an optional `launchScript` (a seam for tests)

## 0.11.0

Issue [#52](https://github.com/macss-dev/modular_cli_sdk/issues/52).

### Changed

- **A hint line instead of the whole catalog on errors.** In text mode, a
  rejection with neither a contract nor completions (an unknown command with
  no route continuing it, or an option error where the root is ambiguous)
  now prints the error line, one empty line and `Run "<name> --help" to see
  every command.` (`Run with --help to see every command.` when the CLI has no
  name) instead of the whole catalog. The contract of a command one flag
  away, the narrowed catalog of a prefix, JSON errors, exit codes and the
  help epilog are unchanged

## 0.10.0

Issue [#50](https://github.com/macss-dev/modular_cli_sdk/issues/50).

### Added

- **Help epilog.** `ModularCli(helpEpilog: ...)` gives free text, once, that
  is printed after the full catalog: `help`, root `--help` / `-h`, a bare
  invocation with no root route or shortcut, and `printHelp`. `help --json`
  and `--help --json` gain an `epilog` key. Module help, focused help, a
  narrowed catalog and errors never carry it. Trailing whitespace is
  removed; a value empty after trimming throws `ArgumentError`. Left `null`
  (the default), every output is byte-identical to 0.9.0

## 0.9.0

Issue [#47](https://github.com/macss-dev/modular_cli_sdk/issues/47).

### Changed

- **Root `--help` and `-h` answer as `help`.** An invocation made only of
  `--help` / `-h` and the output flags (`--json`, `--quiet`) now prints the
  command catalog: the same text and the same `--json` shape as the `help`
  query, exit 0. Before, it printed the contract of the root (an empty
  banner, or the root shortcut's contract). A route's own `--help` is
  unchanged, a registered root route still runs on a bare invocation but
  its `--help` is the catalog too, and a badly typed supplied value still beats `--help`
- **Root `--version` answers as `version`.** `x --version` prints exactly
  what the CLI's own `version` route prints, `--json` included. The SDK has
  no built-in `version` query, so a CLI without a `version` route or
  shortcut still gets `unknown-option`, as before. Only the long form is
  reserved: `-v` stays free
- **The catalog shows root shortcuts.** A shortcut registered at the root
  (`cx <program>` for `eval rpn`) is now listed under `Shortcuts:` with its
  target, has a second usage line, and appears under `shortcuts` in
  `help --json`. Named shortcuts stay out of the catalog

### Breaking

- `--version` is reserved at the root. A CLI that declares its own `--version`
  option on a root route or root shortcut (one with no literal word before
  its first positional) now fails at registration with an `ArgumentError`.
  Rename the option or register the route under a word

## 0.8.4

Issue [#38](https://github.com/macss-dev/modular_cli_sdk/issues/38).

### Fixed

- **Usage lines never named the program.** `ModularCli(name: 'cx')` stored
  the name in `hostMetadata`, but `HelpRenderer` had no way to receive it,
  so `cx --help` printed a root listing with no usage line at all, and
  every command's own usage line read `Usage: math add ...` instead of
  `Usage: cx math add ...`, in both help and a rejection's own contract
  help (unknown option, misplaced option, missing operand). `HelpRenderer`
  now takes an optional `programName`, threaded from `ModularCli.name`
  through every place it builds help text; root help gains a
  `Usage: cx <command> [options]` line, and every command usage line is
  prefixed with the name. With no name given, output stays byte-identical
  to 0.8.3

## 0.8.3

Issue [#44](https://github.com/macss-dev/modular_cli_sdk/issues/44).

### Fixed

- **A release lookup no longer keeps the process alive for about 15 s.**
  `HttpCliReleaseSource` created an `http.Client` it never closed, so after
  `doctor`, `upgrade` or `uninstall` printed their result the keep-alive
  connection to `api.github.com` held the Dart VM open until
  `HttpClient.idleTimeout` expired. A client the source creates is now
  closed when each lookup returns or fails. A client passed in with
  `client:` still belongs to the caller and is never closed

### Added

- `HttpCliReleaseSource(newClient: ...)`: how the source creates the
  client each lookup owns. Defaults to `http.Client.new`

## 0.8.2

Issue [#40](https://github.com/macss-dev/modular_cli_sdk/issues/40).

### Fixed

- **`LinuxPlatformOps.scheduleDeletion` no longer spawns a detached `rm -rf`
  and returns as soon as it started.** `uninstall` could report success, or
  swallow a real deletion error such as a permission problem, before the
  directory was actually gone. It now deletes synchronously and lets a real
  failure propagate to the caller
- **`WindowsPlatformOps`'s cleanup script no longer waits `timeout /t 2`
  exactly once.** An executable still locked past that single 2 s window (a
  slow exit, antivirus, an indexer) was left behind for good. It now retries
  up to 40 times, 250 ms apart, about 10 s in total, stopping as soon as the
  directory is gone: parity with docmd's own pre-`InstallationPlugin`
  cleanup script. The loop runs in one hidden PowerShell process that reads
  the path from an environment variable, because cmd.exe has no sub-second
  sleep and `ping -n 1 -w 250` returns at once on localhost. `WindowsPlatformOps` also gains an injectable
  `currentExecutable` constructor parameter (mirroring
  `ReplaceInstallation.runningExecutable`), so this is testable against a
  real locked file instead of `Platform.resolvedExecutable`

A Linux end-to-end pass through the real `UpgradeCommand`/`UninstallCommand`
(exec bit after extraction, `upgrade --plan` touching nothing, an immediate
directory check after `uninstall`, and the `cli-v` tag prefix) surfaced no
further defect.

## 0.8.1

Issue [#35](https://github.com/macss-dev/modular_cli_sdk/issues/35).

### Changed

- **Requires `cli_router` ^0.2.1.** Options may now follow operands (GNU
  permutation): `show 1 --verbose` is accepted where 0.2.0 rejected it as
  `misplaced-option`. Setting `POSIXLY_CORRECT` in the environment restores
  strict POSIX order, and `misplaced-option` with it
- **`ModularCli.run` takes an optional `environment` map**, forwarded to
  the router, so tests can pick either ordering without touching the real
  process environment. It defaults to the process environment

- **`CliInstallationConfig.alias` is now optional.** Neither `upgrade` nor
  `uninstall` ever created or removed the alias shim to begin with (that
  remains each CLI's own install script's job, see
  [`docs/installation-parity.md`](docs/installation-parity.md)), so a CLI
  with no alias can now omit it. The only place it was referenced, the
  doctor `release` check's upgrade hint, names `executable` instead when no
  alias is configured
- **`PlatformOps` is resolved lazily.** `InstallationPlugin`,
  `UpgradeCommand` and `UninstallCommand` no longer call
  `PlatformOps.current()` at construction; it is resolved only when
  `upgrade` or `uninstall` actually runs. On an OS with no configured release
  asset, both commands now fail with a `CommandException` (id
  `platform-not-supported`, exit code `configError`), reported through the
  SDK's ordinary error envelope, instead of an uncaught `UnsupportedError`.
  Injected `PlatformOps` (as tests do) is unaffected and still bypasses this
  resolution entirely

## 0.8.0

`InstallationPlugin` shipped in 0.7.0 as a new design, built for this SDK
rather than extracted from anywhere. Issue
[#31](https://github.com/macss-dev/modular_cli_sdk/issues/31) asked for the
opposite: replace it with what macss's and inquiry's own `upgrade` and
`uninstall` commands actually do, since both already work today. See
[`docs/installation-parity.md`](docs/installation-parity.md) for the full
per-CLI comparison this replacement is built from.

### Changed (breaking)

- **`InstallationPlugin` is replaced.** `CliInstallationConfig` now takes
  `repository`, `executable`, `alias`, `assets` (a release asset name per
  `Platform.operatingSystem`), an optional `tagPrefix`, and the extension
  points `postUpgradeSteps`/`preUninstallSteps`. `upgrade` downloads and
  extracts an archive over the install directory derived from
  `Platform.resolvedExecutable`, the same as macss's and inquiry's own
  `ReplaceInstallation`; `uninstall` removes the install directory's `bin`
  from `PATH` (only if present) and schedules the directory's deletion, the
  same as their own `UnsetFromPath`/`DeleteInstallation`. Neither command
  creates or rewrites the `alias` shim; that remains each CLI's own install
  script's job
- **Doctor checks, replaced.** `InstallationPlugin` now contributes one check
  to `doctor.checks`: `release` (is a newer tagged release available; a
  warning only, including when the lookup itself fails)
- **Error surface, much smaller.** `upgrade`/`uninstall` now throw a plain
  `CommandException`, reported through the SDK's ordinary error envelope, not
  a dedicated `errorId` field. Only two ids are thrown by the plugin itself:
  `release-lookup-failed` and `asset-not-found`
- **macOS is not supported.** `PlatformOps.current()` throws
  `UnsupportedError` for macOS, the same as it does for any other OS besides
  Windows and Linux, matching macss's and inquiry's own `PlatformOps.current()`
  factories exactly
- **`upgrade`/`uninstall` no longer skip interactive approval.** Both
  commands implemented `SkipsInteractiveApproval` (added in 0.7.0), so their
  own `--apply` bypassed `ModuleBuilder`'s approval gate entirely, even
  without `--autoapprove`. Neither macss's nor inquiry's own `upgrade`/
  `uninstall` ever did this: both go through the normal approval prompt like
  any other command. `SkipsInteractiveApproval` is removed along with its
  only two users, its export from `modular_cli_sdk.dart`, and its special
  case in `ModuleBuilder`: `upgrade --apply` and `uninstall --apply` now ask
  for approval unless `--autoapprove` is given, matching both source CLIs.
  See the new Approval row in
  [`docs/installation-parity.md`](docs/installation-parity.md)

### Removed

- `CliFileSystem`, `CliPlatform`, `CliProcessLauncher` and their tests: no
  counterpart in macss's or inquiry's own upgrade/uninstall code
- The bare-executable (no archive) download path, and Windows
  symlink/hard-link handling for a bare executable: neither CLI's release
  process publishes a bare executable
- The cleanup-worker process behind the old `uninstall`, and its
  `cleanup-start-failed`/`cleanup-outcome-unknown` error ids: replaced by a
  plain `platformOps.scheduleDeletion(installDir)` call, matching what both
  CLIs already do
- `MacosPlatformOps`: an earlier draft added it, reusing `LinuxPlatformOps`'s
  behavior verbatim, but neither macss nor inquiry supports macOS, so there
  was no precedent to extract it from
- `SkipsInteractiveApproval` (the marker interface, its file, and its export):
  no command in the SDK implements it any more. See the Changed (breaking)
  entry above
- The `binary` and `alias` doctor checks, and the `environment` constructor
  parameter on `InstallationPlugin` that existed only to make them testable
  against a fake `PATH`: an earlier draft added both, but neither macss nor
  inquiry checks that its own binary or alias resolves on `PATH` (both simply
  assume it), so there was no precedent to extract them from either. See
  [issue #34](https://github.com/ccisnedev/modular_cli_sdk/issues/34) for what
  they did and how to bring them back

### Added

- `PlatformOps` (`WindowsPlatformOps`, `LinuxPlatformOps`), ported from
  macss's and inquiry's own `platform_ops.dart`: `expandArchive`,
  `getEnvVariable`/`setEnvVariable` (the persisted "User" PATH on Windows),
  `runPostInstall`, `scheduleDeletion`. Only Windows and Linux are supported

## 0.7.0

A CLI built on this SDK had no way to let another package add commands to it.
Issue [#28](https://github.com/macss-dev/modular_cli_sdk/issues/28) asked for
a plugin system and three standard plugins (`version`, `doctor` and an
installer, `upgrade` / `uninstall`) built on it.

### Added

- **`CliPlugin`, `CliPluginHost`, `ModularCli.plugin()`.** A plugin declares a
  `CliPluginManifest` (`id`, `version`, `hostApiVersion`, `requires`) and a
  `setup(CliPluginHost host)` that registers routes and reads or contributes
  to extension points. `ModularCli.plugin(...)` queues one; nothing runs until
  `run()` (or `buildPlugins()`, for a test that wants the routes without
  running) is called, once, ever, per `ModularCli`
- **Dependency ordering, not registration order.** Plugins are topologically
  sorted by `requires` before any `setup()` runs, so a plugin that contributes
  to another plugin's extension point does not have to be registered after it,
  only declared as requiring it. A cycle, a missing dependency, two plugins
  sharing an `id`, or a `hostApiVersion` constraint this host's plugin API
  (`cliPluginHostApiVersion`, currently `1.0.0`) does not satisfy all fail the
  whole build before any plugin's `setup()` runs: there is no partially built
  plugin set
- **Extension points.** `host.declareExtensionPoint<T>(id)`,
  `host.contribute<T>(id, value)`, `host.contributions<T>(id)`. Contributing to
  an undeclared id, or contributing a value of the wrong `T`, is a build-time
  `CliPluginError`: an extension point is typed, not a bag of `Object?`
- **`CliPluginError`**: one exception for every build-time plugin failure
  (`PLUGIN_DUPLICATE_ID`, `PLUGIN_DEPENDENCY_MISSING`,
  `PLUGIN_DEPENDENCY_CYCLE`, `PLUGIN_INCOMPATIBLE_HOST_API`,
  `PLUGIN_DUPLICATE_ROUTE`, `PLUGIN_EXTENSION_POINT_UNDECLARED`,
  `PLUGIN_EXTENSION_POINT_TYPE_MISMATCH`), carrying `code`, `message`,
  `pluginId` and, where relevant, `resourceId`
- **`ModularCli(name:, version:)`**: a CLI's own identity, read back by
  plugins through `CliPluginHost.metadata()`. Both or neither: a `name`
  without a `version` (or vice versa) is an `ArgumentError`, not a half
  identity a plugin might rely on
- **`VersionPlugin`**: registers `version`, printing the host's `name` and
  `version`. Reads `metadata()` at `setup()`, not inside the route handler, so
  a host missing its identity fails while the plugin set is built rather than
  on the first person who runs `version`
- **`DoctorPlugin`**: registers `doctor`, running every `CliDoctorCheck`
  contributed to `DoctorPlugin.extensionPoint` and reporting them together.
  A check answers `ok`, `warning` or `error`; `doctor`'s exit code is
  `ExitCode.configError` (78) if any check errored, `ExitCode.ok` otherwise,
  a warning is visible but never fails the run
- **`InstallationPlugin`**: configured with a `CliInstallationConfig`
  (`repository`, `tagPrefix`, `executable`, `alias`, `assets`), it registers
  `upgrade` and `uninstall` as `Command`s (so both are subject to
  `--plan`/`--apply`/`--autoapprove` like any other command in this SDK) and
  contributes three checks (`binary`, `alias`, `release`) to
  `DoctorPlugin.extensionPoint`: it `requires: ['modular_cli.doctor']`.
  `upgrade` looks up this repository's GitHub releases, keeps only tags
  starting with `tagPrefix` (so an application's own `v*` tags and the CLI's
  `cli-v*` tags coexist in one repository), picks the newest one newer than
  the host's current version, downloads the asset named for the current
  platform and installs it over whatever `executable` currently resolves to
  on `PATH`. `uninstall` removes that binary, and the `alias` too but only
  when it currently resolves to the same path, an alias pointing elsewhere,
  or missing, is left alone. Every network, filesystem and platform access
  (`CliReleaseSource`, `CliDownloader`, `CliFileSystem`, `CliPlatform`) is
  behind an injectable interface with a `Http*`/`Io*` default, so the test
  suite never downloads anything or touches a real install path

### Fixed

Review findings against issue #28, found before this release shipped.

- **Self-upgrade no longer overwrites the running executable in place.**
  `IoCliFileSystem.writeExecutable` now downloads to a temporary file beside
  the destination, sets and verifies its permissions, then replaces the
  destination the way each platform requires: `rename(2)` on POSIX (atomic,
  and never disturbs a handle a running process still has open on the old
  file, so it does not hit Linux's `ETXTBSY`), or the current target moved
  aside first on Windows, before the new file takes its name
- **PATH resolution now checks that a candidate can actually run.**
  `resolveOnPath` skips a file that exists but is not executable: the POSIX
  execute bit on Linux and macOS, `PATHEXT`-driven candidate extensions
  (`.EXE`, `.CMD`, `.BAT`, `.COM` by default) on Windows
- **`upgrade --apply` and `uninstall --apply` no longer hit the interactive
  approval prompt.** Both commands now implement `SkipsInteractiveApproval`;
  an explicit `--apply` on these routes is itself the authorization issue #28
  asks for, so `ModuleBuilder` no longer prompts, and no longer refuses for
  lack of a terminal, on either one
- **A symlinked alias is compared by canonical identity, not by path
  string.** `doctor`'s `alias` check and `uninstall` both canonicalize before
  comparing, so a valid symlink alias no longer reports as an error, and
  `uninstall` deletes the binary and a distinct alias path exactly once each,
  never the same path twice
- **`doctor`'s results are an ordered list, not a map keyed by name.** Two
  checks sharing a name (or contributed by different plugins) are both kept,
  in the order they ran; the exit code is computed from every result, not
  from whichever happened to be written last under a shared key. The `--json`
  shape is now `{"checks": [{"name", "status", "detail"}, ...]}`, per the
  issue
- **A check that throws no longer stops the rest.** `DoctorQuery.execute`
  catches a failing check, records it as an `error` naming the reason, and
  continues with the checks after it; `doctor` still exits
  `ExitCode.configError` (78) when that happens
- **Release lookup follows pagination.** `HttpCliReleaseSource.listReleases`
  keeps following the response's `Link` header (`rel="next"`) instead of
  reading only the first page of 30 releases, so a repository with more
  releases than that no longer loses the older ones a `tagPrefix` search
  might still need
- **A tag matching `tagPrefix` that does not parse as semver is surfaced,
  not skipped.** `latestTaggedRelease` now throws `CliInvalidReleaseTag`
  naming the tag; `upgrade` fails with `release-lookup-failed` and exits 1,
  and `doctor`'s `release` check reports it as a warning naming the tag,
  instead of silently treating the release as absent
- **`ModularCli.buildPlugins()` tracks success and failure separately.** A
  second `run()` (or `buildPlugins()`) after a failed build rethrows the
  stored failure instead of silently skipping validation and using a
  half-built plugin set; `.plugin()` after either a successful or a failed
  build throws `StateError`, instead of being accepted and never run
- **The topological sort breaks ties by registration order.** (Superseded by
  the Kahn's-algorithm rewrite below, which this same release also ships.)
- **Declaring an extension point a second time is rejected outright.**
  `host.declareExtensionPoint<T>(id)` now throws `CliPluginError` on any
  second declaration of the same `id`, whether or not the second `T` matches
  the first, before touching registry state; the type check on a duplicate
  id was previously skipped
- **`VersionPlugin(version: '0.8.0')` now compiles and reports that version.**
  (Superseded below: `version` is now required, not a fallback.)
- **The newer-release doctor warning names the corrective command.** The
  `release` check's warning text now reads `A newer release is available:
  <tag> (current: <version>). Run "<alias> upgrade --apply" to install it.`,
  matching what issue #28 prescribes, rather than announcing the release
  without saying what to do about it

### Fixed (second review round)

A second pass over #30 found 8 more issues, all against the same code this
release already touched.

- **A failed Windows self-replacing write no longer loses the installation.**
  `writeExecutable` used to delete the previous executable's backup before
  the final rename into place, so a rename failure left nothing at the
  destination. The backup is now kept until that rename succeeds, and
  restored from if it does not; the failure is still reported as
  `file-access-denied` naming the reason
- **`uninstall --apply` of the running executable on Windows no longer fails
  outright.** Windows will not let a running executable delete itself, but it
  will let one be renamed: the step now moves it to
  `<name>.uninstall-<pid>.old` and starts a detached process that deletes
  that file once this process exits, reporting explicitly (in both the step's
  preview and its outcome) that removal is deferred rather than immediate.
  Starting that detached process is not allowed to fail silently: if it
  cannot be started, the step fails with `file-access-denied` naming the
  file to delete by hand
- **`uninstall` no longer deletes a target before its symlinked alias.** The
  alias step is now queued before the executable's, and `delete` checks each
  path's type without following links (`FileSystemEntity.typeSync(...,
  followLinks: false)`), removing a link with `Link.delete()` rather than
  `File.delete()`, which fails on a dangling symlink on Linux
- **`upgrade` through a symlinked executable now replaces the binary, not the
  link.** The install target is resolved (`canonicalize`) before planning,
  and the resolved path, not the symlinked `PATH` entry, is what gets
  written and what the plan reports; a resolution failure is reported as
  `file-access-denied` instead of silently installing over the symlink
- **`VersionPlugin`'s version is no longer a fallback.** `version` is now a
  required constructor parameter, not an optional one read from host
  metadata when absent. A `VersionPlugin` version that disagrees with
  `ModularCli`'s own now fails at build time with `CliPluginError`
  (`PLUGIN_VERSION_MISMATCH`), rather than one silently overriding the
  other: a CLI has exactly one version
- **The topological sort is Kahn-stable, not just tie-broken.** The previous
  fix broke ties within a single plugin's own `requires` list, but a
  depth-first visit can still order two plugins with no relationship to each
  other out of registration order when they are reached through different
  paths. `orderCliPlugins` now runs Kahn's algorithm directly: on every
  round, scan every not-yet-ordered plugin, in registration order, and take
  the first whose dependencies are all already ordered. Registering `a`
  (`requires: ['c']`), `b` (independent) and `c`, in that order, now runs
  `setup()` as `b`, `c`, `a`
- **POSIX execute checks now ask "can the calling user run this," not "does
  any execute bit exist."** `resolveOnPath` used to accept a file with any
  execute bit set anywhere in its mode; it now looks up the file's owner and
  the calling process's uid/gid (via `id -u`, `id -G` and `stat`) and checks
  only the bit that actually governs this process: owner, group or other.
  Mode `0641` (owner `rw-`, group `r--`, other `--x`), owned by the calling
  user, is now correctly treated as not executable
- **A hard-linked alias is now recognized as the same file as its target.**
  `canonicalize` only resolves symlinks, so two hard-linked paths compared
  that way still read as different files. `CliFileSystem` gained `sameFile`,
  which falls back to `FileSystemEntity.identicalSync` after `canonicalize`
  disagrees, and `doctor`'s `alias` check and `uninstall` both use it in
  place of a bare `canonicalize` comparison

### Fixed (third review round)

A third pass over #30, against the same install/uninstall code.

- **`canonicalize` no longer swallows a resolution failure.**
  `IoCliFileSystem.canonicalize` used to catch every `FileSystemException`
  from resolving symlinks and return the original path unchanged, so a
  broken resolution looked identical to a successful no-op; a real symlinked
  upgrade could silently write over the symlink itself instead of its
  target once resolution started failing partway through. `canonicalize` is
  now abstract with no such default, and lets the exception through;
  `UninstallCommand.steps()` (which reaches it indirectly through
  `sameFile`) now catches that failure explicitly and reports
  `file-access-denied` instead of crashing as an unhandled exception
- **Executability is now asked of the platform, not guessed from stat
  bits.** `resolveOnPath` and `writeExecutable`'s permission verification
  used to read and interpret POSIX mode bits and uid/gid by hand; they now
  run a fixed, non-searched `test -x` (`/bin/test` on macOS, `/usr/bin/test`
  on Linux) against the candidate and trust its exit code. Any exit code
  other than 0 or 1, or the checker failing to start at all, is
  `CliExecutableCheckFailure` rather than a guess, and is reported as
  `executable-check-failed` from `upgrade`, `uninstall` and `doctor` rather
  than being reported as the file simply not being found
- **A hard-linked alias is rejected before anything changes, not rewritten.**
  An alias that is a hard link to the executable, rather than a symlink, is
  a shape this plugin will not create or update; it is now detected
  (`sameFile` true, the raw paths unequal, `canonicalize` disagreeing) and
  reported as `alias-hard-link-unsupported` in `doctor`'s `alias` check, at
  `upgrade` plan time, and again inside `InstallExecutableStep` immediately
  before the write
- **`upgrade --apply` revalidates its install target immediately before
  replacing it, not only when the plan was built.** `--apply` computes its
  own plan, asks for approval, then executes within the same run; nothing
  outside this run stops the target from changing in that window.
  `InstallExecutableStep.perform` now re-resolves `config.executable` on
  PATH and requires it still resolves to the exact target the plan showed,
  and that the target is still a regular file, immediately before writing.
  Any mismatch is reported as `install-target-changed` and nothing is
  written; `--plan` already failed with the same typed error whenever the
  target could not be resolved at all
- **Windows self-uninstall's cleanup worker is redesigned around a real
  process, not a broken Dart API.** The previous detached-process approach
  (`ProcessStartMode.detachedWithStdio`) does not work on Windows: Windows
  PowerShell's console host cannot run at all under the `DETACHED_PROCESS`
  creation flag both `.detached` and `.detachedWithStdio` use, and exits
  within milliseconds before doing anything (confirmed with `Get-Process`
  never finding the reported pid), separately from the long-standing
  `detachedWithStdio` I/O bug (dart-lang/sdk#35809). The worker is now
  launched as `cmd.exe /d /c start "" /min <powershell.exe> -EncodedCommand
  <script>` under `ProcessStartMode.normal`, the standard Windows job-object
  breakaway: `start` hands the new process off outside the calling
  `cmd.exe`'s own process tree, so it survives the launching process's exit
  instead of being killed by that process's Windows Job Object, while still
  giving PowerShell a real console. If the worker cannot be started, the
  step still fails with `cleanup-start-failed`, as before, naming the
  renamed file to delete by hand
- **The cleanup worker no longer gives `cmd.exe` a caller-supplied path to
  re-parse, and no longer leaks temporary files.** `cmd.exe` re-parses its
  own command line with its own shell grammar on top of ordinary argv
  quoting, so a `TEMP` directory containing `&`, `%`, `^` or similar could
  previously break, or inject into, the launch by way of the worker
  script's own path (`-File <script>`, built from `TEMP`). The worker's
  fixed bootstrap script is now passed whole through `-EncodedCommand`
  (Base64 UTF-16LE), so no path is ever on that command line at all: the
  only run-specific value still there is the resolved `powershell.exe`
  path, and it is checked to contain none of `cmd.exe`'s metacharacters
  before use. The payload (the parent pid, the paths to delete, the
  timeout) now travels as JSON through an environment variable instead of a
  file: Windows PowerShell 5.1's `Get-Content` decodes a file without a BOM
  using the system ANSI code page, silently corrupting a non-ASCII path,
  while an environment variable is inherited through Windows' own
  Unicode-safe environment block. The ready-marker file the worker creates
  to signal it is alive now lives inside a private, randomly named,
  exclusively created temporary directory, never directly under the shared
  system temp directory with a predictable pid/timestamp name; the launcher
  removes that directory itself once it has seen the marker or given up
  waiting for one, so nothing is left behind on success or on a startup
  failure

### Fixed (fourth review round)

A fourth pass over #30, again against the Windows cleanup worker and the
hard-link identity check.

- **The cleanup worker now distinguishes "no such parent process" from
  every other failure to retain a handle on it.** `GetProcessById` is
  wrapped in a `catch` scoped to `System.ArgumentException` only, the
  exception it throws when no process with that id exists, so that case
  alone is still treated as "the parent already exited." Any other
  failure retaining a handle, such as access denied on a protected
  process under PowerShell 5.1, is left uncaught: it stops the worker
  before the ready marker is created, so `startCleanupWorker` sees no
  marker in time and reports `cleanup-start-failed` instead of silently
  treating the two cases the same way
- **The ready marker can no longer recreate a private directory the CLI
  already gave up on.** The worker used to create its marker with
  `New-Item -Force`, which recreates a missing parent directory; a worker
  that started slowly could use it to recreate the private directory
  `IoCliProcessLauncher` had already deleted after giving up waiting,
  scheduling a deletion the CLI had already reported as failed. The
  marker is now created with `[System.IO.File]::Open(path,
  [System.IO.FileMode]::CreateNew)`, which never creates a missing parent
  and fails if the marker already exists. The remaining race is closed
  with an absolute deadline: the CLI computes an absolute
  `markerDeadlineUnixMs` (Unix epoch milliseconds, UTC) from its own
  startup timeout minus a safety margin and carries it in the payload;
  the worker refuses to create the marker past that deadline and exits,
  deleting nothing. The CLI polls for the marker often enough, well under
  that margin, that a marker the worker created in time is always
  observed before the CLI's own, later deadline runs out
- **A failure to remove the worker's private temporary directory is no
  longer discarded.** `startCleanupWorker` now returns a warning instead
  of nothing on success; if the worker confirmed ready but its own
  private directory could not then be removed, that warning names the
  directory and the error, and `uninstall`'s schedule step appends it to
  the outcome it already reports, so it reaches both the JSON result and
  the text output rather than vanishing into a swallowed catch. A
  directory-cleanup failure that coincides with a start failure is folded
  into the same `cleanup-start-failed` message instead of being reported
  separately
- **`hardLinkedAliasIssue` no longer reports "no issue" when the real
  filesystem cannot actually tell.** `IoCliFileSystem.sameFile` used to
  let `FileSystemEntity.identicalSync` throw past `canonicalize`
  succeeding, which surfaced to callers as `sameFile` returning `false`,
  identical to two genuinely different files: a hard-link alias whose
  identity could not be determined looked exactly like no alias problem
  at all. The identity check now runs through its own overridable seam,
  and a failure is left to propagate as `AliasIdentityCheckFailure`, the
  same typed error already used for a `canonicalize` failure at this
  point, both in `upgrade --plan` and again immediately before `upgrade
  --apply`'s own replace step
- **`cleanupWorkerCmdCommandLine` and `cleanupWorkerEncodedBootstrapScript`
  are no longer part of the public API.** Both were exported from the
  public barrel only so a test could reach them; they are implementation
  details of how the detached worker is launched. Removed from
  `lib/modular_cli_sdk.dart`; the one test that needs them now imports
  them from their `src` path directly
- **CI now runs on a pull request into any base branch, not only `main`.**
  The `pull_request` trigger was previously filtered to
  `branches: [main]`, so a pull request whose base is any other branch,
  including this very PR, got no CI at all. That filter is removed; the
  `push` trigger, and the existing `ubuntu-latest` / `windows-latest`
  matrix, are unchanged. (A prior review round's claim that no Windows
  runner existed in this matrix did not match the file: `windows-latest`
  was already there. macOS remains deliberately deferred, as recorded by
  the comment citing issue #15, not an oversight this round addresses.)

### Fixed (fifth review round)

A fifth pass over #30, focused on the same Windows cleanup worker.

- **The worker's claim over its own ready marker is now decided by a
  single atomic rename, not by comparing two independently read
  clocks.** An absolute deadline alone could not close the race:
  `IoCliProcessLauncher` could suspend right up to its own deadline and
  resume after it, disagreeing with a worker that had already created
  its marker in time. The worker now creates a `ready` marker and
  waits; `IoCliProcessLauncher`, if still within its own timeout,
  claims it by renaming `ready` to `accepted`; the worker, past its own
  `claimDeadlineUnixMs`, claims abandonment by renaming `ready` to
  `abandoned` with `[System.IO.File]::Move`. Exactly one of the two
  renames can ever succeed, since renaming a source that no longer
  exists always fails. The worker arms deletion only once it actually
  observes the `accepted` marker, whether while still polling for it
  or, after its own abandon rename failed, as confirmation that the
  failure really was the CLI's claim winning first. The claim is always
  attempted before either side checks its own deadline, on both sides
  of the race, so a CLI thread resuming from suspension after its own
  deadline still gets a genuine attempt at a marker the worker created
  in time. `tryClaimReadyMarker` and `pollForClaim` carry this protocol
  as pure, directly testable functions; neither is exported from the
  public barrel
- **Removing the worker's private temporary directory on a successful
  claim is now the worker's own responsibility, not
  `IoCliProcessLauncher`'s.** Removing it from the CLI side immediately
  after a successful claim would race the worker's own, still-pending,
  first look at the `accepted` marker. The worker now removes its
  private directory itself, after deleting the target paths, once it
  has confirmed the parent process exited. `IoCliProcessLauncher` still
  removes the directory itself on every path where its own claim never
  succeeds, the same as before there was a claim to make at all. This
  retires the fourth round's `startCleanupWorker` warning-on-success:
  the post-success private-directory cleanup failure it existed to
  surface can no longer happen on the CLI side, so
  `CliProcessLauncher.startCleanupWorker`, `IoCliProcessLauncher`,
  `FakeProcessLauncher` and `SelfDeleteExecutableStep` all revert to a
  plain `Future<void>`
- **The bootstrap script's own comments were removed.** With the added
  claim protocol, the commented script's Base64-encoded, UTF-16LE form
  pushed the full `cmd.exe` command line past its roughly
  8191-character limit, which surfaced as every cleanup worker test
  that launches a real process failing with "The command line is too
  long." The intent those comments carried already lives in this
  file's own Dart doc comments; the script itself does not need it
  duplicated at four times the byte cost
- **The cleanup worker now retrieves the parent process handle through
  the explicit `get_Handle()` accessor, and validates the result,
  instead of trusting the bare `.Handle` property.** Windows PowerShell
  5.1's property-getter syntax has been observed, and reproduced
  against pid 4, to return `$null` instead of throwing on an
  access-denied process, even under `$ErrorActionPreference = 'Stop'`,
  letting the worker reach the ready marker without actually holding a
  usable handle. The script now calls `$parent.get_Handle()` and checks
  the result is neither `$null` nor `[IntPtr]::Zero` before creating
  the marker, stopping the worker first instead. The equivalent test
  probe, which used the same bare property access to decide whether to
  self-skip on this machine, is fixed the same way, and now actually
  runs against pid 4 rather than reporting itself skipped

### Fixed (sixth review round)

A sixth pass over #30, adding a second phase to the same claim protocol
so that winning phase 1 is never mistaken for a completed cleanup.

- **A worker that crashes or goes silent between creating its ready
  marker and being claimed is no longer reported as `scheduled`.**
  Winning the phase 1 claim, the `ready` to `accepted` rename, used to
  be treated as success on its own, but a claimed marker with no live
  worker behind it deletes nothing. The protocol gains a second,
  independent single-winner rename: the worker, on observing `accepted`,
  arms deletion by renaming `accepted` to `armed`; `IoCliProcessLauncher`
  reports `scheduled` only once `pollForArm` has itself observed that
  `armed` marker, not merely the earlier claim. If the CLI's own ack
  deadline passes first with no `armed` marker observed, it renames
  `accepted` to `revoked` instead; a worker that loses the arming rename
  finds `revoked` and exits without touching the target paths, and the
  CLI reports `cleanup-start-failed`
- **A failed abandonment is no longer swallowed by an empty catch.**
  The worker's `abandoned` rename used to sit inside a bare `catch`
  that discarded anything other than the expected loss, so a real
  failure, such as a sharing violation, let the worker exit with its
  `ready` marker still in place, claimable by a CLI that had already
  moved on and would then report success for a worker no longer
  running. An unexpected rename failure, on either the abandon rename
  or the new arm rename, is now retried on the same poll interval until
  the worker's own ack deadline, and only then does it record a
  `failed` marker, best effort, before exiting. The worker never exits
  while `ready` or `accepted` still exists as a claimable marker.
  `tryClaimReadyMarker` and `tryRevokeAcceptedMarker` rethrow an
  unexpected failure instead of hiding it, and `pollForClaim`, on the
  CLI side, retries through the same kind of transient failure and
  rethrows only once its own deadline has passed, so the failure that
  reaches a caller is always the real typed exception, not a generic
  timeout standing in for it
- **The worker's wait on its parent process no longer has a five
  minute cap.** Once armed, the worker used to wait for the parent to
  exit for at most `cleanupWorkerParentExitTimeoutMs` before giving up
  on its own; a suspended CLI process or a long-lived host that simply
  outlived that window then left the target paths and the worker's
  private directory behind with no further attempt. That constant is
  removed. An armed worker now waits on the parent handle with no
  timeout: deletion stays armed until the parent actually exits
- **The bootstrap script's abandon and arm renames now share one
  retry-and-failure-marker helper, `Complete-Rename`, instead of each
  carrying its own copy.** Phase 2 added a second rename with the same
  retry-until-ack-deadline shape as the first, and writing it out twice
  pushed the full `cmd.exe` command line back over its roughly
  8191-character limit. Factoring the shared logic into one function
  keeps the command line well under that limit while giving both
  renames the same failure handling
- Every phase 2 state and timing is a named constant:
  `cleanupWorkerArmedMarkerFileName`, `cleanupWorkerRevokedMarkerFileName`,
  `cleanupWorkerFailedMarkerFileName` (removed in the seventh review round
  below, along with the `failed` state itself), and `cleanupWorkerAckTimeout`
  for how long `IoCliProcessLauncher` waits to observe `armed` before it
  revokes

### Fixed (seventh review round)

A seventh pass over #30, closing the one window phase 2 still left open:
a single failed revoke rename used to be reported as an ordinary
`cleanup-start-failed`, removing the worker's private directory in the
process, even though the worker could still win the arming race the
moment that failure cleared.

- **`IoCliProcessLauncher` no longer reports failure while the worker can
  still arm.** A failed revoke rename (an unexpected error such as a real
  sharing violation, not an ordinary lost race) used to be surfaced,
  after a single attempt, as `cleanup-start-failed`, and the private
  directory removed along with it. It is now retried on the same poll
  interval as every other rename in this protocol, through the new
  `pollForRevokeOrArm`, checking the `armed` marker again before each
  retry so a worker that wins mid-retry is noticed rather than revoked
  out from under it. If the failure still has not resolved either way by
  a new, separate `cleanupWorkerRevokeTimeout` deadline, `uninstall` now
  reports the new `cleanup-outcome-unknown` id instead of
  `cleanup-start-failed`, naming the renamed file and the accepted marker
  path and stating that the worker may still be alive and may still
  delete the file later. The private directory is deliberately left in
  place in that one case, since removing it while the worker might still
  be using it would only trade one race for another. Directory cleanup
  is never treated as revocation
- **The worker itself never gives up while a claimable marker still
  exists.** It used to exit with `ready` or `accepted` still present
  after a persistent rename failure, once its own ack deadline passed.
  Its only exits now are the terminal states reached by its own
  successful rename, or by observing that the CLI already claimed the
  outcome first (a `revoked` marker on the abandon side, or nothing left
  to arm on the arm side): while a claimable marker exists and its rename
  keeps failing, it keeps retrying on the poll interval with no cap of
  its own, exactly like the CLI's own unbounded wait on it
- **The `failed` marker, and the state it recorded, are removed
  entirely**, not merely left unread. With the worker never giving up on
  its own any more, nothing was ever going to write it past the point a
  CLI still watching it could read it, and its own write was a nested,
  swallowed catch this project does not add another instance of. Once
  armed, the worker has no process left to report a later failure to at
  all; see the README's `InstallationPlugin error ids` section for what
  that means and why this is accepted rather than closed with a new
  diagnostic channel
- **The worker's parent wait has a real test seam proving there is no
  cap on it**, not only a test whose own delay happened to be short. The
  existing "no cap" test never actually drove the script through a
  bounded wait; it only ever ran the real, always-unbounded script. A new
  contrast exercises a deliberately bounded stand-in, built by
  substituting the real script's own unbounded `$parent.WaitForExit()`
  for a short, self-marking bounded one, showing that stand-in does give
  up on a still-alive parent, before showing the real, unmodified script
  does not give up on the same kind of still-alive parent well past the
  same mark

### Notes

- **No archive format.** An asset is assumed to be the executable itself;
  extracting a `.tar.gz` or `.zip` release asset is not implemented, because
  neither issue #28 nor the read portions of the calculatrix spec describe
  one. A host whose releases are archives needs its own `CliDownloader` that
  unpacks before this plugin writes the result
- **A failed release lookup exits non-zero even under `--plan`.** `upgrade`
  and `uninstall` look the release up inside `steps()`, which runs before the
  framework branches on `--plan` vs `--apply`, so `release-lookup-failed` is
  reported and the run exits `ExitCode.genericError` (1) whichever flag was
  given, rather than `--plan` silently showing nothing
- **A step failure stops the run at that step; nothing already done is rolled
  back**, matching `preview_executor`'s existing contract for every command in
  this SDK. `upgrade`'s failure output distinguishes a download that never
  produced bytes (`download-failed`) from a download that succeeded but could
  not be written (`file-access-denied`), and names which steps completed
- `dart analyze` is clean except for the expected `invalid_dependency`
  warning on the local path dependency on `cli_router`

## 0.6.0

Built against `cli_router: { path: ../cli_router-0.2.0 }`. The constraint
must become `cli_router: ^0.2.0` once that release is published to pub.dev.
This entry is written against the API `cli_router` 0.2.0 carries as of commit
`0f28e32`: `abbr` is required on every `OptionSpec`, `mount()` requires equal
`globalOptions` on both routers, and a bare `--` after an operand is
rejected. No bug or missing API was found in it while building this one.

### Added

- **`CliPositional`**: a declared positional argument (`.string`, `.integer`,
  `.number`), distinct from `CliParam` because it has no `--name`, no
  abbreviation and no repeatability. Renders in help and is enforced exactly
  like an option. `required` is a mandatory, no-default `bool`: a route
  pattern's trailing `[<name>]` segment is declared with `required: false`,
  and registration cross-checks the contract's positionals against the
  pattern's: a missing, extra, misnamed, duplicated, or wrongly-required/
  optional positional declaration is an `ArgumentError` at registration time,
  not a silent pass-through at dispatch
- **`ModularCli.shortcut(pattern, {target, globals, contract, description})`**:
  a declared route that runs another route's handler under a narrower
  contract (issue #27 section 4), dispatched through the shortcut's *own*
  contract, never the target's. `target` names the route it dispatches to by
  its router pattern (e.g. `'eval rpn'`) and must match exactly one
  registered route; registration fails with an `ArgumentError` if `target` is
  not registered, or if it is ambiguous (matches more than one route). A
  shortcut never declares its own positionals: they are derived from
  `target`'s own declaration, by name, and rebound to whichever cardinality
  `pattern` itself gives them: declaring one directly in `contract` is an
  `ArgumentError`. `contract` is required, with no default, like every other
  registration call on this SDK (`CliContract.none` for a shortcut that
  declares nothing itself; issue #27's own example now reads
  `shortcut('<program>', target: 'eval rpn', globals: false, contract:
  CliContract.none)`). When `target` is a `Command`, `contract` gains
  `ChangeFlags.params` regardless, the same way `command()` itself always
  gains them, so a shortcut to a command still demands `--plan` or `--apply`
  exactly as the target does, instead of `cli_router` rejecting either as an
  undeclared option. Like every other registration call, `globals` has no
  default: a shortcut states explicitly whether the SDK's global options
  (`--plan`, `--apply`, `--json`, and so on) are accepted on it
- **`CommandCatalog.suggest(word, {required maxDistance})`** (issue #27
  section 6):
  the closest word in the catalog's route vocabulary to `word`, by
  restricted edit distance (Levenshtein plus one adjacent-transposition
  operation, i.e. Damerau-Levenshtein limited to non-overlapping
  transpositions), `<= maxDistance`; ties are broken by catalog registration
  order; returns `null` when nothing is within range. Wired into
  `unknownCommand` and `incomplete` rejections, so `commands shwo power`
  suggests `show`. `maxDistance` is required, with no default: the catalog
  has no distance of its own to fall back to, and `ModularCli` (the usual
  caller) always threads its own configured `suggestionDistance` through
  explicitly
- **`CliContract`**: the full declared shape of a route's arguments:
  `options` (`CliParam`), `positionals` (`CliPositional`) and `constraints`
  (`CliConstraint`), replacing the bare `List<CliParam>? params`.
  `CliContract.none` declares nothing; `withOptions()` returns a copy with
  extra options appended (how the SDK adds `--plan`/`--apply`/`--autoapprove`
  to a command's own contract without mutating it)
- **`CliConstraint`, `ExactlyOne`, `MutuallyExclusive`**: cross-field rules
  checked once every option has been read and defaulted, over the set of
  option names actually *present* on the invocation (a `DeclaredDefault` does
  not count as present)
- **`DeclaredDefault<T>`**: a default value wrapped with a required `reason`,
  so a default is never silent; help renders `default: <value>` from it
- **`--help` wins over enforcement.** `<command> --help` on an otherwise
  invalid or incomplete invocation now always renders that command's contract
  and exits `0`, instead of failing enforcement first. Concretely: an
  invocation the router classifies as `incomplete`, `missingArgument` or
  `missingRequiredOption` is help-eligible; `--help` short-circuits it
- **A half-typed route says so specifically.** `math` (where only `math add`
  is registered), `api graphql` (a route prefix, not a module) and a route hit
  with an unrelated bad option before its own contract could be resolved are
  now all reported as `'<what you typed>' is not a complete command`, instead
  of the router's generic `incomplete command` / `does not continue this
  command` wording, whenever no contract names the exact invocation but at
  least one registered route continues it
- **Exit codes `dataError` (65, `EX_DATAERR`) and `configError` (78,
  `EX_CONFIG`)**, alongside the existing eight (`ExitCode.all` now has 10
  entries)
- `test/cli_positional_test.dart`, `test/cli_contract_test.dart`: dedicated
  coverage for the two new declaration types

### Changed (BREAKING)

- **`params: List<CliParam>?` is gone; every route declares `contract:
  CliContract` instead.** `command(...)` / `query(...)` on both `ModularCli`
  and `ModuleBuilder` take `contract` (defaulting to `CliContract.none`), not
  `params`. A positional argument, previously undeclarable, is now a
  `CliPositional` inside the same contract a route's options live in
- **`Input.schemaFields` and `Output.schemaFields` are removed.** They were
  reserved surface that predated `CliContract`; a route's `Input` now exposes
  its contract as a `static final contract`, read by the registration call,
  not by an interface member every `Input`/`Output` had to carry
- **A positional can be optional.** A route pattern's trailing `[<name>]`
  segment is declared with a `CliPositional(required: false)`; help renders
  `Usage: eval rpn [options] [<program>]`, with the bracket and the
  "required"/"optional" facet both taken from the pattern and the
  declaration, not hand-rolled
- **Every error, under `--json`, is now one shape, nested under `"error"`.**
  Previously a router-level rejection (unknown command, missing required
  option, …) surfaced as `{"error": "<raw human-readable message>", "kind":
  ..., "contract": ...}`, a different shape from `CommandException.toJson()`,
  and carried a `kind` field and an `isRetryable` flag. Both are now:
  `{"error": {"id": "<kebab-case-id>", "message": "<text>", "exitCode":
  <int>, "contract": ..., "details": {...}}}`. `contract` and `details` are
  only present when they apply, and there is no `kind` and no `isRetryable`.
  A router rejection's `id` comes from a fixed table (documented in
  README.md's "Error handling" section): `unknown-command`,
  `incomplete-command`, `missing-argument`, `extra-argument`,
  `unknown-option`, `misplaced-option`, `missing-required-option`,
  `repeated-option`, `invalid-short-option`, `missing-value`,
  `unexpected-value`. An SDK-enforced contract violation (a required option
  missing, the wrong type, an allow-list mismatch, a failed `CliConstraint`)
  raises a `CommandException` with `id: 'validation-failed'`, a twelfth id
  not in that table, since it is not a router rejection. A `--json` caller
  now has one error vocabulary and one place to look for it, regardless of
  whether the rejection came from `cli_router`, the SDK's own enforcement, or
  a handler's own `CommandException`
- **`CommandException.code` is renamed to `id`, and validated.** `id` is
  `required`, kebab-case (`^[a-z0-9]+(-[a-z0-9]+)*$`), and throws
  `ArgumentError` at construction otherwise; `exitCode` is now `required`
  with no default. `details` (`Map<String, dynamic>?`, optional, free-form)
  replaces the old fixed field set, so a domain error (calculatrix's, for
  example) can carry `token`/`position` through it. `isRetryable` is
  removed entirely; nothing in either CLI built on this SDK read it
- **`help --json`'s `route` and `kind` keys**: `kind` is the route's
  `CommandKind` (`"query"` / `"command"`); a JSON consumer keying off the
  wrong field will find one missing rather than silently reading the other's
  value
- **The generated `Usage:` line orders options before positionals**:
  `Usage: notes write [options] <name>`, not `<name> [options]`, because
  `cli_router`'s grammar requires every option to precede the first
  positional on the actual command line (an option can never follow an
  operand); the old order documented an invocation the router would reject
- **`CliParam`'s `abbr` and `defaultValue` are required on every factory
  (`.string`, `.integer`, `.number`, `.flag`, `.enumeration`), but stay
  nullable.** Previously both were optional parameters that silently
  defaulted to `null`/absent, so a call site could not tell "no abbreviation,
  on purpose" from "I forgot the abbreviation." Every call site now writes
  `abbr: null` or `defaultValue: null` explicitly when it means that
- **`contract` is required, with no default, on `query()` and `command()`**
  (`ModularCli` and `ModuleBuilder` alike). `CliContract.none` remains
  available and is one explicit keystroke away; what is gone is a route
  silently getting an empty contract because `contract:` was left off
- **`ModularCli(...)` requires `suggestionDistance`, with no default.** The
  "did you mean" suggestion introduced in this release (`CommandCatalog.
  suggest`) needs a distance threshold from somewhere; leaving it defaulted
  would mean most call sites never think about it. Every construction now
  passes one explicitly (this SDK's own example and tests use `2`)

### Fixed

- **The SDK no longer parses `CliRejection.message` with regexes to recover
  typed data; it reads `cli_router` 0.2.0's own typed fields instead.**
  `_withSuggestion` used an unanchored `RegExp("'([^']*)'")` over the
  router's message to find the offending argv token for "Did you mean"
  suggestions, and `_missingPositionalName` parsed the message again to
  recover the missing positional's name for `_applicableContractFor`. Both
  broke silently if the router's wording ever changed, and the suggestion
  regex additionally truncated its match at the first closing quote, so an
  offending token containing an apostrophe (e.g. `s'how`) was extracted as
  only its prefix, too short to suggest anything close. `_withSuggestion`
  now takes `CliRejection.token` directly, and `_applicableContractFor`
  reads `CliRejection.argument` directly; `_missingPositionalPattern` and
  `_missingPositionalName` are deleted. `rejection.message` is still read
  once, for display, never parsed
- **A `--apply`'s approval refusal and a step failure are now structured
  errors, under `--json` too.** `_carryOut()` previously wrote a refused
  approval as a plain success-shaped object via `writeObject` and a step
  failure as a raw `! <message>` line on stderr, bypassing the structured
  error envelope entirely. Both now go through `CliOutput.writeError`: a
  refusal is `id: 'approval-refused'` with the refusal reason carried as a
  `details.reason`; a step failure reuses the thrown `CommandException`'s
  own `id` and `exitCode` when the step threw one directly, or is wrapped
  under a fixed `id: 'step-failed'` otherwise. The exit code `_carryOut`
  returns is now always the written exception's own `exitCode`, not a
  separate computation that could drift from it
- **No SDK code path writes an error to stderr directly any more; `run()`
  alone renders it, exactly once, after the whole dispatch has finished.**
  Every place that used to call `stderr.writeln(...)` (a middleware's own
  catch, `CliOutput.writeError`, a rejection handled inside `ModularCli`)
  now records its `CommandException` into an invocation-local outcome kept
  as a `Zone` value, created fresh by `run()` for that one invocation and
  threaded automatically across every `await`, instead of an instance field
  a concurrent `run()` call on the same `ModularCli` could clobber. `run()`
  decides once, after the whole chain returns: exit code `0` discards
  whatever was recorded and renders nothing (a handler that recovers from a
  middleware's failure and still succeeds no longer leaves a stale error
  behind); a nonzero exit code renders the most recently recorded error,
  in the `--json` or text mode the request actually used. The former
  per-middleware error-boundary field, `_pendingMiddlewareError`, is gone
  along with the patch-by-patch fixes layered on it: an inner middleware's
  construction-time throw, escalated by an outer middleware into a fresh
  throw of its own, no longer writes two concatenated JSON documents to
  stderr, and two invocations to the same `ModularCli` running concurrently
  no longer risk one seeing the other's recorded error
- **A rejection under a mounted shortcut is now attributed to the right
  contract, or explicitly reported as ambiguous, never guessed.** The
  shortcut lookup used to be a single map from a route's bare pattern to its
  contract, which broke as soon as a shortcut was itself mounted under a
  prefix: the router's own rejection reports the mounted route, not the bare
  one, so the lookup missed and `--help` fell through to the catalog instead
  of the shortcut's own contract. There are now two maps, built at
  registration time: an exact map from a shortcut's full mounted router
  pattern to its one contract (registering two shortcuts under the same
  mounted pattern is a registration-time error, not a silent overwrite), and
  a prefix map from a mounted literal prefix to every shortcut contract that
  starts with it. A lookup uses the exact map first when the rejection
  itself carries a resolved route; otherwise it falls back to the prefix
  candidates. Exactly one candidate validates against it as before. Several
  shortcuts sharing a prefix can no longer be attributed to just one of
  them, so `--help` no longer wins by picking arbitrarily; the router's own
  rejection error is reported instead, exactly as if no shortcut existed.
  `--help` on a resolved mounted shortcut now also renders the mounted route
  in its usage line, not the bare pattern the shortcut was declared with
- **A constraint (`ExactlyOne`, `MutuallyExclusive`) now counts a bound
  positional by name, the same as an option.** Previously only option
  presence was checked, so `eval rpn '1 2 +'` (the positional alone) ran
  unconstrained while `eval rpn --stdin '1 2 +'` was correctly rejected by
  `ExactlyOne(['program', 'file', 'stdin'])`; both are rejected now, and
  supplying both a flag and the positional is caught as the two-members-
  present violation it always was
- **Every occurrence of a repeatable option is validated**, not just the
  first (`repeat --count 1 --count bad` is now a validation failure instead
  of silently accepting the first value and ignoring the rest)
- **A `DeclaredDefault` is checked against its own declaration.** An
  enumeration's default that is not one of its `values` is an
  `ArgumentError` at registration time; a `mustExist`-constrained path's
  default is validated before dispatch exactly like a value the caller
  supplied, instead of bypassing the filesystem check because nothing was
  typed
- **A route is identified consistently by the router's `CliRoute`** (its
  pattern and literal words) everywhere the SDK looks one up. Previously the
  catalog derived a route's identity from its own contract-formatted string
  (`eval rpn [<program>]` → name `eval rpn []`), which diverged from what the
  router reports (`eval rpn`) and broke `help eval rpn`, the module-help
  fallback shown for `eval rpn --help` alongside a missing required option,
  and the `contract`/`details` fields of a JSON error for any route with a
  positional segment
- **The "is not a complete command" rewrite only applies to an actual
  `incomplete` rejection.** `eval --json --bogus` previously kept the kind
  `unknownOption` but relabelled the message as "'eval' is not a complete
  command"; every rejection kind other than `incomplete` now keeps the
  router's own message, even when it occurs under a prefix that is itself
  incomplete
- **`cli.module('', (m) { ... })` no longer throws.** Mounting a prefix
  requires exactly one literal word in `cli_router`'s grammar, so an
  empty-name module's routes are registered directly on the root router
  instead of being mounted
- **The catalog's handler map is keyed by route, not by bare name.** Two
  routes that share a leading word but differ in arity (`show` and `show
  <id>`) previously collided in a name-keyed map, so registering both left
  only one dispatchable; each is now keyed by its own `CliRoute` and both
  dispatch correctly
- **`repeat --count bad --help` is now a validation failure, not a help
  screen.** `--help` short-circuiting enforcement (see above) was only meant
  to apply when the invocation is *incomplete*, not when a supplied value is
  outright invalid; `--count bad` is a validation failure regardless of
  `--help`, so it no longer exits `0`
- **`globals: false` on a route now omits the SDK's global options
  (`--plan`, `--apply`, `--json`, `--autoapprove`, …) from that route's own
  focused help**, not just from enforcement. Previously a route that
  declined the global options still had them listed in `<command> --help`,
  which documented flags the route would then reject
- **A wildcard positional's usage line renders its own `*`.** `batch *`'s
  generated `Usage:` line previously dropped the trailing `*`, documenting
  an invocation (`batch`, no arguments) that the route does not actually
  accept
- **What `run()` renders now always corresponds to the final dispatch
  attempt, never a superseded one.** A middleware that retries by calling
  `next` more than once (`ModuleBuilder._mount()`'s own handler never lets a
  thrown `CommandException` propagate past its boundary, so a retry decides
  from the plain, already-converted exit code) could leave an earlier
  attempt's recorded error behind: attempt one throws, attempt two then
  either succeeds outright with its own nonzero `Output.exitCode` or throws
  a different error of its own, and nothing overwrote what attempt one had
  already recorded. Both boundaries a retry can call more than once,
  `ModularCli.use()`'s own wrapper and `ModuleBuilder._mount()`'s handler,
  now clear the recorded outcome at the start of every dispatch attempt, so
  a superseded attempt's error cannot outlive it
- **A name-only catalog route match no longer silently overrides a deeper
  shortcut the invocation positionally matches further.** An ordinary route
  (`s`, no positionals) and a shortcut (`s <id> <sub>`) can share the same
  literal prefix; a rejection that never resolved a specific route looked
  the prefix up against the catalog first, so the shallower, unrelated
  route's contract won even when the invocation was actually reaching for
  the deeper shortcut, letting a badly typed value on the shortcut's own
  option pass validation under the catalog route's more permissive one. The
  applicable contract is now chosen from the router's own rejection, by
  name, not by guessing from how many positionals each candidate declares
  (a comparison that itself picked a winner even when the router made no
  actual routing progress toward one candidate over the other, see below);
  a catalog route and a shortcut that both remain viable at the same
  rejected positional are reported as the router's own rejection, the same
  as any other ambiguous case, rather than guessed
- **`run()` no longer throws `StateError` when a middleware legitimately
  remaps a nonzero result to a different exit code.** A handler's own
  thrown `CommandException` can carry one exit code while an outer
  middleware, having awaited `next(req)`, deliberately returns a different
  one of its own (a `notFound` turned into a `genericError` further up the
  chain, say); `run()` previously treated that mismatch as an invariant
  violation. The process exit code returned through the pipeline is now
  authoritative: the rendered envelope keeps the recorded error's own `id`,
  `message` and any extras, but its own `exitCode` field is stamped with the
  exit code `run()` is actually about to return, whatever the recorded
  error's own `exitCode` was
- **A middleware's own error, recorded before it calls `next(req)`, no
  longer gets erased by the reset that starts the downstream dispatch it
  calls into.** The per-attempt reset a retry needs (see above) reset the
  same recorded-outcome slot a middleware itself had just written to,
  before `next` even ran, so a middleware that records its own error,
  awaits `next(req)`, and returns nonzero rendered nothing at all whenever
  the downstream attempt recorded no error of its own. The recorded outcome
  is now a stack of frames, one per nested dispatch level: entering
  `next()` pushes a fresh frame for that attempt, and returning from it
  folds the frame back, overwriting the enclosing level's own error only
  when the downstream attempt actually recorded one of its own, and
  restoring the enclosing middleware's own pre-`next()` baseline otherwise.
  A retry that calls `next()` more than once keeps this correct across every
  attempt: only the true baseline, captured once before the first attempt,
  is ever restored, never a previous, already-superseded attempt's own
  merged-in error
- **An unresolved rejection's applicable contract is now chosen only from
  actual routing progress.** The positional-depth comparison above (a
  catalog route's and a shortcut's total positional counts) could still
  pick a winner even when the router itself never got far enough to prefer
  one candidate over the other: a catalog route `s <id> *` and a shortcut
  `s <id> <sub> [<tail>]` both declare a positional named `id`, so
  `s --json --a bad --help` (missing `<id>` entirely) resolved to the
  shortcut's contract purely because it has more positionals overall, and
  rendered a successful `--help` answer under the wrong one. Resolution now
  matches candidates by the exact positional name the router's own
  rejection names as missing (sound because `cli_router` itself refuses to
  register two routes that disagree on the name of a positional they share
  a trie slot with); when more than one candidate still declares that name,
  the router's own rejection is kept unchanged, never resolved to a guess
- **A middleware's own recorded error and its latest downstream attempt's
  outcome are now two independent slots, not one shared value.** A
  middleware that awaits a first `next()` attempt, records its own error
  after that attempt fails, then awaits a second, silent retry, previously
  lost its own recording: the retry's clean baseline overwrote it even
  though nothing new was ever recorded during the retry itself. Each
  middleware wrapper now tracks its own recording and its latest completed
  downstream attempt separately, each stamped with a monotonically
  increasing sequence number bumped on every recording anywhere in the
  invocation, and renders whichever of the two is strictly more recent
  after every attempt and once the middleware itself returns
- **Calling `next()` again before a middleware's previous `next()` call has
  completed is now a `StateError` naming the middleware's route, not a
  silent race.** Two overlapping downstream attempts from the same
  middleware invocation shared one frame stack with no way to tell which
  attempt a given push or pop belonged to; this is a programming error, not
  a retry pattern this SDK supports, so it is now rejected outright rather
  than merged through a heuristic. Frames stay correctly isolated across
  separate, unrelated `run()` calls made concurrently, as before
- **`--help` resolution for an unresolved rejection now considers every
  registered candidate sharing a name, not just the first one found, and
  decides ambiguity only after filtering by the missing positional.** Two
  distinct routes can share the exact same words-only name when one is a
  strict prefix of the other's positionals (`s` and `s <id> <sub>` are both
  named `s`); the catalog lookup `_applicableContractFor` used previously
  returned only the first one registered, and a shortcut lookup sharing the
  same prefix separately declared more than one candidate ambiguous before
  ever checking whether only one of them still declares the positional the
  rejection is actually missing. Both catalog and shortcut candidates
  sharing a name or prefix are now collected into one list first; zero or
  more than one candidate left after filtering by the missing positional's
  name is reported as the router's own rejection, exactly one resolves.
  `--help` on a rejection resolved this way to a single shortcut now
  renders that shortcut's own contract, not a fallback catalog listing, the
  same as an ordinary resolved route already does

### Notes

- `dart analyze` is clean except for the expected `invalid_dependency`
  warning on the intentional local path dependency on `cli_router`
- Every invocation in this README, the example app and the test suite that
  exercises a route with a positional now places its options before the
  positional, per the grammar rule above

## 0.5.0

> Prepared as two releases and shipped as one. The version here was raised to
> 0.5.0 once and the release never went out, so the last version on pub.dev is
> **0.4.1** and everything below is what changed since it. The first half of
> this entry was written as 0.5.1 before that was noticed; there is no 0.5.1,
> and never was.

### Added

- **`ExplainsNothingToDo` — a command can say why its plan is empty.** The
  change further down — no longer calling `describe` for an empty plan — was
  right, and it made a gap visible that had been there all along: the framework can report *that*
  nothing would change, and only the command knows *why*.

  The two CLIs built on this SDK had four such messages between them —
  `Already on the latest version`, `Latest release is a prerelease —
  skipping.`, `No AI coding host found on this machine — nothing deployed.
  Supported: … Pass --host <host> to install into one anyway.` and `No
  supported assistant found in your home directory.` Each states what a caller
  can act on. `nothing would change` states a fact and withholds it.

  ```dart
  class UpgradeCommand
      implements Command<UpgradeInput, UpgradeOutput>, ExplainsNothingToDo {
    @override
    String? get nothingToDo => _reason;  // set while building steps
  }
  ```

  Read once, immediately after `steps()` — which is where a command works this
  out. It reaches `--plan` and `--apply` alike, because both render the same
  `PlanDocument`, and `--json` carries it as `nothingToDo` on the plan and as
  `reason` on the answer.

  **Opt-in, and deliberately not a member of `Command`.** Most commands cannot
  produce an empty plan, and adding a member to an interface every host
  `implements` would have broken all 23 existing commands and taxed every future
  one with `=> null`. Both hosts were checked against this release without a
  single change: `dart analyze --fatal-infos` clean on each.

### Fixed

- **`--plan` no longer tells you to re-run an `--apply` that would do nothing.**
  An empty plan ended with `Re-run with --apply to carry this out`, which invites
  a second identical run to go and find the same nothing. It now says
  `Nothing to carry out, so --apply would do nothing either.` A plan with steps
  is unchanged.

- **An empty plan was mute under `--plan` too**, and always had been — that path
  never called `describe`, so on that side the silence long predates the change
  below. Both paths now show the command's reason when it gives one.

### Fixed — the empty plan

- **`--apply` no longer asks about a plan that changes nothing.** A command
  whose `steps()` came out empty still went through the approver, so a person
  was shown `nothing would change` and then asked `Apply this plan? [y/N]`
  about it. Worse where there was no terminal to answer: `--apply` refused with
  `NoApproverAvailable` and exited non-zero, failing an invocation that had
  nothing to do.

  An empty plan is now reported and the run ends `0` — the caller asked for a
  state and the state is already the one asked for. The answer is the new
  framework-produced `NothingToDoOutput`, alongside `PlanOutput` and
  `DeclinedOutput`; under `--json` it carries the plan plus
  `"applied": false, "reason": "nothing would change"`.

  This also short-circuits `--apply --autoapprove`, so both invocations answer
  the same way.

### Changed — BREAKING

- **Narrowly, but really.** A command that builds no steps no longer has
  `describe` called with an empty `Execution`. That path used to work under
  `--apply --autoapprove`, so a host could be relying on it — and the exit code
  it returned is now `0` whatever that `Output` said. A command that reported
  "already up to date" through `describe`, or that failed the run from an empty
  execution, will find the SDK answering for it instead.

  Hence 0.5.0 rather than 0.4.2: the surface only grew, but the behaviour of a
  reachable path changed, and an exit code that silently turns into `0` is
  exactly the kind of change a caller deserves to be told about by the version
  number. A host that implements `ExplainsNothingToDo` gets a better answer
  back than the one it lost — see above.

## 0.4.1

### Added

- **`package:modular_cli_sdk/testing.dart`** — `previewCommand`, `runCommand`
  and `applyCommand`, which drive one `Command` exactly as `ModuleBuilder`
  does. A carence found the first time a real CLI was migrated: a command has
  no `execute()` to call any more, so a test that holds one command has to
  build its steps and run them — which is what the framework does, and what
  every host would otherwise hand-roll.

  Hand-rolling it is the hazard. A host's own copy is a second description of
  the same lifecycle with nothing keeping the two in agreement, so the day the
  framework changes, that suite stays green while testing a flow the CLI no
  longer takes. That is the dry-run flag again, in the test suite. Two of the
  library's own tests pin the agreement: `applyCommand` produces what
  `--apply --autoapprove` produces, and `previewCommand` produces what `--plan`
  lists.

  `applyCommand` returns the command's own `O`, not `Output`, so a test asserts
  on its fields without casting.

### Notes

- **`PreviewExecutor` is still not exported from `modular_cli_sdk.dart`**, and
  now the library says why. The engine publishes it because the engine's
  consumer is a framework; this library's consumer is a command author, for
  whom the same class is a way to run steps with no plan shown, no approval
  taken and no check that what happened is what was announced. Narrowing the
  surface for a different audience is what the re-export is for. `testing.dart`
  exports it, because a test standing in for the framework legitimately needs it

## 0.4.0

A CLI built on this SDK could not say which of its routes change things, and had
no way to show what a change would do before doing it. Both are now the SDK's
job. See [ADR 0002](docs/adr/0002-a-command-previews-through-a-separate-method.md).

### Added

- **`Query<I, O>`** — a route that reads and answers. `validate()` and
  `execute()`, which is exactly what `Command` was until now
- **`Command<I, O>`** — a route that changes something, as an ordered list of
  steps: `validate()`, `steps()` and `describe(Execution)`. A step states its
  intention through `preview()` and does its work through `perform()`, and the
  executor compares the two. The preview is therefore checked rather than
  trusted, which a dry-run flag threaded through the work can never be
- **`m.query(...)` / `m.command(...)`**, and the same pair on `ModularCli` for
  root routes. Which one a route is registered as decides what the framework
  does with it, so "this changes something" is a fact about the registration
  rather than a comment in the file
- **`--plan`, `--apply` and `--autoapprove`**, declared on every command and
  rejected on every query. Neither of the first two is a default: a bare
  invocation of a command is an error. `--autoapprove` on its own authorizes
  nothing and says so
- **`Approver`** — how an approval is taken, injected on `ModularCli`. The
  default asks on the terminal and **refuses rather than hangs** when there is
  no terminal to ask, naming `--autoapprove` as the way through
- **`PlanSink`** — where a plan is filed, injected on `ModularCli`. Defaults to
  nowhere: whether a project keeps plans on disk is that project's decision
- **`PlanOutput` / `DeclinedOutput`** — the framework's own answers for "nothing
  happened yet" and "you said no", so that no command has to model either
- **`CommandKind`** on every catalog entry, published by `help --json` as
  `"kind"`. Text help lists queries apart from commands when a CLI has both, and
  keeps one list when it does not
- **`example/modules/notes/`** — the example's first writing route, exercised by
  the suite through both `--plan` and `--apply`

### Changed

- **BREAKING — `Command` no longer has `execute()`.** Every existing command is
  what is now a `Query`: change `implements Command<I, O>` to
  `implements Query<I, O>` and `m.command(...)` to `m.query(...)`. Nothing else
  about a reading route changes
- **BREAKING — a command is always enforced.** Omitting `params` no longer
  leaves it undeclared; it declares that the command takes nothing but the three
  flags. Queries keep the old behaviour
- **`HelpCommand` is now `HelpQuery`**, because help changes nothing — which is
  also why `help --plan` is rejected without that having to be arranged
- **A step that acted differently from its own preview is reported on stderr**
  whatever the command chose to say, and does not stop the run: it did do
  something, and later steps may depend on it. A step that *throws* stops the
  run and fails the invocation even when the command reported what it managed

### Notes

- **The engine is [`preview_executor`](https://pub.dev/packages/preview_executor)**,
  a separate package that knows nothing about CLIs. `modular_api` has the same
  problem from the other end of the wire, so the engine belongs to neither.
  `Step`, `Preview`, `Outcome` and `Execution` are re-exported here, so a
  command author still imports one package
- **`--plan` writes a report, not an executable plan.** `--apply` never reads it
  and re-previews immediately before acting, so there is no saved plan that can
  go stale, and none of Terraform's staleness machinery is needed

## 0.3.5

### Fixed

- **The documentation no longer teaches a way of running that answers wrongly.** A compiled Dart CLI resolves `Platform.resolvedExecutable` to itself, so whatever it locates beside its own executable is found where it was installed. Run the same code through `dart run` and that path is the *Dart* binary: the CLI looks inside the Dart SDK, finds nothing, and reports a broken installation that is not broken. Nothing here said so, and `## Compile to executable` sent the binary to `build/` with nothing next to it — a layout in which the failure is guaranteed. It now teaches the layout an installed CLI has, the binary in `bin/` with `assets/` beside it

  The Quick start is deliberately unchanged. `dart run` is genuinely equivalent for a CLI that locates nothing beside itself, and forbidding it would be stricter than the truth. The limit is taught by demonstration instead

- **The roadmap said things that were not true.** It announced v0.2.0 and v0.3.0 as planned with the package already at 0.3.4, and promised a `Flag` class where `CliParam` was built, plus `CliConfig`, profiles and `cli context set` — none of which exist. It now names what shipped, and what is merely being considered carries no version number, because attaching one to something unbuilt is how it went wrong

- **The architecture document never mentioned root commands**, which shipped in 0.2.0 and which the README lists as a feature

### Added

- **`example/beside_executable.dart`** — a CLI that reads an asset from beside its own executable, so the failure above is reproducible in this repository rather than described in it. Built into `bin/` with `assets/` alongside, it answers; run from source it names the cause instead of blaming the installation
- **`test/running_from_source_test.dart`** — pins three facts: the Quick start's CLI answers the same either way, the second example answers differently, and the outputs printed in the README are the ones the commands produce. It compiles executables and is slower than the rest of the suite together
- **Continuous integration**, which this repository had never had — `ubuntu-latest` and `windows-latest`, mirroring `macss`. Nothing here had previously been demonstrated outside Windows

### Removed

- **`AGENTS.md`.** It restated the README in its own words and drifted from it. The three conventions that lived only there were carried into `docs/architecture.md` first
- **`doc/`** as a home for hand-written documentation. It is git-ignored and left to what `dart doc` generates, which the Dart package layout convention says does not belong under source control. Everything written by hand is in **`docs/`**, which is now versioned — it never had a file tracked in it before
- The pinned `modular_cli_sdk: ^0.3.0` snippet from `## Installation`, which was two releases stale, and a duplicated `dart pub add` line beside it

### Notes

- **No public API changed.** `git diff` over `lib/` for this release is empty; this is documentation, examples, tests and CI. That is why it is a PATCH

## 0.3.4

### Fixed

- **An incomplete invocation is no longer reported as an unknown command.** Typing the beginning of a registered route without reaching its end — `math` where `math add` exists — answered `unknown command 'math'` followed by the whole catalog. The name was real; what was missing was the end of it, and the user was sent looking for a typo they had not made. The error path now asks the catalog whether what was typed *continues* into any route, says so, and lists only those continuations

  The rule is stated over routes rather than modules on purpose. `api graphql` is not a module — it is the first segment of the route `api graphql compile` — so a module-only check would have left it reported as unknown. Prefix-of-a-route covers the module without an action and the half-typed route as the one case they are, and is the simpler rule of the two

  A name that begins no registered route keeps exactly the behaviour it had: it is named, and the full catalog follows. The exit code is unchanged for both, and is now pinned by a test rather than inherited

  No public API was added. The completions are rendered by narrowing what `HelpRenderer` is given rather than teaching it a new shape, which keeps it the only place help text is produced

### Notes

- This does **not** give the surface position help of its own. `api graphql --help` still renders nothing; what changes is that the error stops calling it unknown. Whether a CLI should have three levels at all is a question for the CLIs built on this SDK, not for the SDK

## 0.3.3

### Fixed

- **A command with positionals can be asked for its contract.** The router cannot match `show <id>` until the id is supplied, so `show --help` fell to the error path — the user had to provide the very argument he was asking about. A command is now *named* by its route without positional placeholders, so both `show --help` and `help show` render its contract. `show 1 --help` keeps working

### Added

- `CommandContract.name` — the route without its positional placeholders, i.e. the tokens a user types to name the command
- `CommandCatalog.forName` — lookup by that name

## 0.3.2

### Fixed

- **A command can now declare that it accepts no options, and be enforced.** `params` defaulted to `const []`, so declaring an empty contract was the same value as declaring none: a zero-argument command was indistinguishable from an undeclared one and its arguments went unchecked — `init --host foo` ran, silently doing nothing the flag implied. `params` is now nullable (`null` = declares nothing, unenforced, as before; `[]` = declares no options, and any option is rejected)

### Changed

- `ModularCli.command` / `ModuleBuilder.command` take `List<CliParam>? params` (was `List<CliParam> params = const []`). Source-compatible: omitting `params` behaves exactly as before
- `CommandContract.params` is `List<CliParam>?`, with `isDeclared` and `declaredParams` for the two readings

## 0.3.1

### Fixed

- **A registered root route owns the empty invocation.** `ModularCli` rewrote bare `<cli>` into `help` unconditionally, on the assumption that no route can serve the empty invocation. A CLI that registers one — a dashboard, a status screen, a banner — had that command silently replaced by the help. The rewrite now applies only when nothing claims the empty route; a CLI without a root route is unaffected
- **The help listing names the root route.** Having no token to type, it rendered as a description hanging off a blank column. It is now listed as `(no arguments)` — the only way it can be invoked

### Added

- The example registers a **root command**, so the bare invocation is exercised. Its absence is why no test could see either defect above

## 0.3.0

### Added

- **Command contract** — `CliParam` declares a command's parameters (kind, type, short alias, required, default, allowed values) on its `Input`, and `command(...)` accepts them via `params:` ([#7](https://github.com/macss-dev/modular_cli_sdk/issues/7))
- **Native help** — `help`, no arguments, `--help` and `-h` print the command list to **stdout** with exit **0**. Unknown or invalid usage stays on **stderr** with exit **64**. A `help` command registered by the developer overrides the built-in one
- **Focused help** — `<command> --help` renders that command's contract; `<module> --help` renders every command in the module
- **`help --json`** — the full contract catalog as JSON (`help.json`), the machine twin of the text help, through the existing `JsonCliOutput`
- **Enforcement** — the declaration governs parsing: aliases resolved, declared defaults applied, values coerced to their declared type, undeclared options and values outside `allowed` rejected with exit **7**. A rejected invocation is answered with the contract it failed to honour

### Changed

- `Input.schemaFields` is now typed `List<CliParam>?` (was `List<dynamic>?`, documented as reserved)
- Requires `cli_router: ^0.1.0`, which adds the `onNotFound` hook the SDK uses to render its own catalog on the error path, and route metadata for positionals

### Notes

- Commands that declare no `params` behave exactly as before: not described in help, not enforced

## 0.2.1

### Added

- `Output.toText()` — override for custom text formatting ([#5](https://github.com/macss-dev/modular_cli_sdk/issues/5))
  - When non-null, `TextCliOutput` uses this value directly instead of iterating `toJson()` fields
  - JSON mode is unaffected — it always uses `toJson()`
  - Non-breaking: defaults to `null`, preserving existing behavior

## 0.2.0

### Added

- `ModularCli.command<I, O>()` — register root-level commands without a module prefix
- Root commands reuse the full `Command<I, O>` lifecycle (validate → execute → format)
- Root commands honor `--json`, `--quiet`, `CommandException`, and semantic exit codes
- Example `version` root command in `example/commands/version.dart`
- 4 new integration tests for root commands

## 0.1.0

### Added

- `ModularCli` — entry point that orchestrates modules, global flags, and TTY detection
- `ModuleBuilder` — per-module command registration via `command()`
- `Command<I, O>` — abstract unit of work with `validate()` and `execute()` lifecycle
- `Input` — abstract inbound DTO (deserialize from `CliRequest` flags/params)
- `Output` — abstract outbound DTO with `toJson()` and `exitCode`
- `CommandException` — structured error with `code`, `message`, `details`, `isRetryable`
- `ExitCode` — semantic exit code constants (0, 1, 2, 4, 5, 6, 7, 64)
- `CliOutput` / `JsonCliOutput` / `TextCliOutput` — output formatting abstraction
- `--json` global flag — machine-readable JSON output
- `--quiet` / `-q` global flag — suppress informational messages
- Working example with two modules (greetings + math)
- Full test suite (unit + integration)

