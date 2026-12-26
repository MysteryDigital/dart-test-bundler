import '../cli/console.dart';
import 'json_events.dart';
import 'result_collector.dart';

enum Verbosity { quiet, normal, verbose }

class ProgressPrinter {
  ProgressPrinter(this.console, this.verbosity, this.collector);
  final Console console;
  final Verbosity verbosity;
  final ResultCollector collector;
  var _liveWritten = false;

  void onEvent(TestEvent e) {
    switch (e) {
      case TestStartEvent() when verbosity == Verbosity.verbose:
        console.line('start: ${e.name}');
      case PrintEvent() when verbosity == Verbosity.verbose:
        console.line(
            'print [${collector.testName(e.testId) ?? e.testId}]: ${e.message}');
      case TestDoneEvent() when !e.hidden:
        if (verbosity == Verbosity.verbose) {
          console.line(
              'done: ${collector.testName(e.testId)} -> ${e.skipped ? 'skipped' : e.result}');
        } else if (verbosity == Verbosity.normal && console.isTty) {
          final r = collector.result;
          console.out.write('\r+${r.passed} ~${r.skipped} -${r.failed}');
          _liveWritten = true;
        }
      default:
    }
  }

  /// Ends the live counter line.
  void finish() {
    if (_liveWritten) console.out.write('\r\x1B[K');
  }
}
