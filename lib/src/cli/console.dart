import 'dart:io';

/// Output sink for the CLI. Tests give it string buffers.
class Console {
  Console({StringSink? out, StringSink? err, bool? isTty, bool? color})
      : out = out ?? stdout,
        err = err ?? stderr,
        isTty = isTty ?? (out == null && stdout.hasTerminal),
        color = color ??
            (out == null &&
                stdout.hasTerminal &&
                stdout.supportsAnsiEscapes &&
                !Platform.environment.containsKey('NO_COLOR'));

  final StringSink out;
  final StringSink err;
  final bool isTty;
  final bool color;

  void line(String s) => out.writeln(s);
  void error(String s) => err.writeln(s);
  void warn(String s) => err.writeln('warning: $s');

  String _c(int code, String s) => color ? '\x1B[${code}m$s\x1B[0m' : s;
  String red(String s) => _c(31, s);
  String green(String s) => _c(32, s);
  String yellow(String s) => _c(33, s);
  String bold(String s) => _c(1, s);
}
