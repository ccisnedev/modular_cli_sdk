/// Issue #59: the plan is always shown under `--apply`, once, before any step
/// runs, and it is the same plan `--plan` prints.
library;

import 'dart:convert';
import 'dart:io';

import 'package:modular_cli_sdk/modular_cli_sdk.dart';
import 'package:modular_cli_sdk/testing.dart' as testing;
import 'package:test/test.dart';

import 'doubles.dart';

/// Records, at the moment it runs, how much had been written to stderr.
class _WatchedStep extends FakeStep {
  _WatchedStep(this.err, this.seenWhenPerformed)
    : super(verb: 'create', target: 'a.txt');

  final MemorySink err;
  final List<String> seenWhenPerformed;

  @override
  Future<Outcome> perform(StepContext context) {
    seenWhenPerformed.add(err.output);
    return super.perform(context);
  }
}

class _WatchedCommand extends TouchCommand {
  _WatchedCommand(this.err, this.seen) : super(TouchInput());

  final MemorySink err;
  final List<String> seen;

  @override
  Future<List<Step>> steps() async => [_WatchedStep(err, seen)];
}

ModularCli _cli(
  Command<TouchInput, TouchOutput> command, {
  Approver? approver,
}) => ModularCli(approver: approver, suggestionDistance: 2)
  ..command<TouchInput, TouchOutput>(
    'touch',
    (req) => command,
    globals: true,
    contract: CliContract.none,
  );

int _count(String haystack, String needle) =>
    needle.allMatches(haystack).length;

const _planLine = 'create   a.txt';

void main() {
  late String planText;
  late Map<String, dynamic> planJson;

  setUp(() async {
    final doc = await testing.planOf(
      TouchCommand(TouchInput()),
      route: 'touch',
    );
    planText = doc.text;
    planJson = doc.toJson();
  });

  group('text mode', () {
    test('U59-1 --plan prints the plan once, on stdout', () async {
      final out = MemorySink();
      final err = MemorySink();
      await _cli(
        TouchCommand(TouchInput()),
      ).run(['touch', '--plan'], stdout: out, stderr: err);

      expect(_count(out.output, planText), 1);
      expect(err.output, isEmpty);
    });

    test(
      'U59-1 interactive --apply writes the plan to stderr exactly once',
      () async {
        final out = MemorySink();
        final err = MemorySink();
        String? asked;
        final code = await _cli(
          TouchCommand(TouchInput()),
          approver: (plan) async {
            asked = plan;
            return true;
          },
        ).run(['touch', '--apply'], stdout: out, stderr: err);

        expect(code, ExitCode.ok);
        expect(_count(err.output, planText), 1);
        expect(out.output, isNot(contains(_planLine)));
        // The Approver still receives the same text (U59-2: typedef unchanged).
        expect(asked, planText);
      },
    );

    test(
      'U59-1 --apply --autoapprove writes the plan to stderr exactly once',
      () async {
        final out = MemorySink();
        final err = MemorySink();
        await _cli(
          TouchCommand(TouchInput()),
        ).run(['touch', '--apply', '--autoapprove'], stdout: out, stderr: err);

        expect(_count(err.output, planText), 1);
        expect(out.output, isNot(contains(_planLine)));
      },
    );

    test('U59-1 the plan is written before any step runs', () async {
      final err = MemorySink();
      final seen = <String>[];
      await _cli(_WatchedCommand(err, seen)).run(
        ['touch', '--apply', '--autoapprove'],
        stdout: MemorySink(),
        stderr: err,
      );

      expect(seen, hasLength(1));
      expect(_count(seen.single, planText), 1);
    });

    test('U59-1 the plan is identical across the three modes', () async {
      final planOut = MemorySink();
      await _cli(
        TouchCommand(TouchInput()),
      ).run(['touch', '--plan'], stdout: planOut);

      final interactive = MemorySink();
      await _cli(
        TouchCommand(TouchInput()),
        approver: (_) async => true,
      ).run(['touch', '--apply'], stdout: MemorySink(), stderr: interactive);

      final auto = MemorySink();
      await _cli(TouchCommand(TouchInput())).run(
        ['touch', '--apply', '--autoapprove'],
        stdout: MemorySink(),
        stderr: auto,
      );

      expect(planOut.output, startsWith(planText));
      expect(interactive.output.trim(), planText);
      expect(auto.output.trim(), planText);
    });

    test('U59-1 a refused approval still shows the plan, once', () async {
      final err = MemorySink();
      await _cli(
        TouchCommand(TouchInput()),
        approver: (_) async => false,
      ).run(['touch', '--apply'], stdout: MemorySink(), stderr: err);

      expect(_count(err.output, planText), 1);
    });

    test('U59-4 --quiet does not hide the plan under --apply', () async {
      final err = MemorySink();
      await _cli(TouchCommand(TouchInput())).run(
        ['touch', '--apply', '--autoapprove', '--quiet'],
        stdout: MemorySink(),
        stderr: err,
      );

      expect(_count(err.output, planText), 1);
    });

    test('U59-5 --plan output is byte-for-byte what it was', () async {
      final out = MemorySink();
      await _cli(
        TouchCommand(TouchInput()),
      ).run(['touch', '--plan'], stdout: out);

      expect(
        out.output,
        '$planText\n\n'
        'Nothing was changed. Re-run with --apply to carry this out, or\n'
        '`--apply --autoapprove` where nobody is at the keyboard.\n',
      );
    });

    test('U59-1 a plan that changes nothing is unchanged', () async {
      final out = MemorySink();
      final err = MemorySink();
      await _cli(
        TouchCommand(TouchInput(), targets: const []),
      ).run(['touch', '--apply'], stdout: out, stderr: err);

      expect(err.output, isEmpty);
      expect(out.output, contains('Nothing to apply'));
    });
  });

  group('--json', () {
    test('U59-3 --plan carries the plan as JSON on stdout', () async {
      final out = MemorySink();
      final err = MemorySink();
      await _cli(
        TouchCommand(TouchInput()),
      ).run(['touch', '--plan', '--json'], stdout: out, stderr: err);

      final doc = jsonDecode(out.output) as Map<String, dynamic>;
      expect(doc['route'], planJson['route']);
      expect(doc['steps'], planJson['steps']);
      expect(err.output, isEmpty);
    });

    for (final mode in ['interactive', 'autoapprove']) {
      test('U59-3 $mode --apply: no plan text, result carries plan', () async {
        final out = MemorySink();
        final err = MemorySink();
        final args = mode == 'interactive'
            ? ['touch', '--apply', '--json']
            : ['touch', '--apply', '--autoapprove', '--json'];
        await _cli(
          TouchCommand(TouchInput()),
          approver: mode == 'interactive' ? (_) async => true : null,
        ).run(args, stdout: out, stderr: err);

        expect(err.output, isEmpty);
        expect(out.output, isNot(contains('Plan —')));
        final doc = jsonDecode(out.output) as Map<String, dynamic>;
        expect(doc['plan'], planJson);
        expect(doc['touched'], ['a.txt']);
      });
    }

    test('U59-3 the plan is identical across the modes', () async {
      final planOut = MemorySink();
      await _cli(
        TouchCommand(TouchInput()),
      ).run(['touch', '--plan', '--json'], stdout: planOut);
      final fromPlan = jsonDecode(planOut.output) as Map<String, dynamic>;

      final auto = MemorySink();
      await _cli(
        TouchCommand(TouchInput()),
      ).run(['touch', '--apply', '--autoapprove', '--json'], stdout: auto);
      final fromAuto =
          (jsonDecode(auto.output) as Map<String, dynamic>)['plan'];

      expect(fromAuto, {
        'route': fromPlan['route'],
        'steps': fromPlan['steps'],
      });
    });

    test('U59-3 a failed step: the envelope details carry the plan', () async {
      final err = MemorySink();
      await _cli(
        TouchCommand(TouchInput(), error: StateError('disk full')),
      ).run(
        ['touch', '--apply', '--autoapprove', '--json'],
        stdout: MemorySink(),
        stderr: err,
      );

      final error =
          (jsonDecode(err.output) as Map<String, dynamic>)['error']
              as Map<String, dynamic>;
      expect(error['id'], 'step-failed');
      expect((error['details'] as Map)['plan'], planJson);
      expect(err.output, isNot(contains('Plan —')));
    });

    test('U59-3 a refused approval: the details carry the plan', () async {
      final err = MemorySink();
      await _cli(
        TouchCommand(TouchInput()),
        approver: (_) async => false,
      ).run(['touch', '--apply', '--json'], stdout: MemorySink(), stderr: err);

      final error =
          (jsonDecode(err.output) as Map<String, dynamic>)['error']
              as Map<String, dynamic>;
      expect(error['id'], 'approval-refused');
      expect((error['details'] as Map)['plan'], planJson);
      expect((error['details'] as Map)['reason'], isNotNull);
    });
  });

  group('ConsoleApprover', () {
    test('U59-2 only asks: it does not print the plan', () async {
      final sink = MemorySink();
      final approved = await ConsoleApprover(
        out: sink,
        hasTerminal: () => true,
        readLine: () => 'y',
      ).call(planText);

      expect(approved, isTrue);
      expect(sink.output, isNot(contains(_planLine)));
      expect(sink.output, contains('Apply this plan?'));
    });

    test('U59-2 with no terminal it refuses without printing the plan', () {
      final sink = MemorySink();
      expect(
        () =>
            ConsoleApprover(out: sink, hasTerminal: () => false).call(planText),
        throwsA(isA<NoApproverAvailable>()),
      );
      expect(sink.output, isNot(contains(_planLine)));
    });

    test('U59-1 no terminal: the SDK still shows the plan once', () async {
      final err = MemorySink();
      final code = await _cli(
        TouchCommand(TouchInput()),
        approver: ConsoleApprover(out: err, hasTerminal: () => false).call,
      ).run(['touch', '--apply'], stdout: MemorySink(), stderr: err);

      expect(code, ExitCode.genericError);
      expect(_count(err.output, planText), 1);
      expect(err.output, contains('--autoapprove'));
    });
  });

  group('testing.dart and README', () {
    test('U59-6 planOf exposes the command PlanDocument', () async {
      final doc = await testing.planOf(
        TouchCommand(TouchInput()),
        route: 'touch',
      );
      expect(doc, isA<PlanDocument>());
      expect(doc.text, contains(_planLine));
      expect(doc.toJson()['route'], 'touch');
    });

    test('U59-6 the README states the plan is always shown', () {
      final readme = File('README.md').readAsStringSync();
      expect(readme, contains('The plan is always shown'));
      expect(readme, contains('including with `--autoapprove`'));
    });
  });
}
