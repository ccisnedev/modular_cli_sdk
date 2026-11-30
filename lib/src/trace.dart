import 'dart:async';
import 'dart:io' as io;

const _environmentKey = #modularCliSdkEnvironment;

/// The environment variable that asks for the stack trace of an unexpected
/// error. Anything other than `1` leaves the trace out.
const traceVariable = 'MODULAR_CLI_TRACE';

/// Runs [body] with [environment] as the environment [traceRequested] reads,
/// so a test can set or clear `MODULAR_CLI_TRACE` without touching the real
/// process environment. A null [environment] means the real one.
Future<T> runWithEnvironment<T>(
  Map<String, String>? environment,
  Future<T> Function() body,
) => runZoned(body, zoneValues: {_environmentKey: environment});

/// Whether the caller asked for stack traces: `MODULAR_CLI_TRACE=1`.
bool traceRequested() {
  final injected = Zone.current[_environmentKey] as Map<String, String>?;
  return (injected ?? io.Platform.environment)[traceVariable] == '1';
}

/// Writes [stack] to [sink] when [traceRequested]; writes nothing otherwise.
void writeTraceIfRequested(io.IOSink sink, StackTrace stack) {
  if (traceRequested()) sink.writeln(stack);
}
