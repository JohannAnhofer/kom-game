import 'dart:isolate';

const bool canRunApart = true;

/// Führt [work] mit [job] in einem eigenen Isolate aus.
Future<R> runApart<J, R>(R Function(J) work, J job) =>
    Isolate.run(() => work(job));
