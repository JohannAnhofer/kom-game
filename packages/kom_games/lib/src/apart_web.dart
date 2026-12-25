/// Im Browser gibt es keine Isolates.
const bool canRunApart = false;

Future<R> runApart<J, R>(R Function(J) work, J job) =>
    throw UnsupportedError('Im Browser gibt es keine Isolates');
