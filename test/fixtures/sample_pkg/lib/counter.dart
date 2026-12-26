import 'generated.g.dart';

class Counter {
  int _n = 0;
  int get value => _n;

  void inc() {
    _n += step;
  }

  void dec() {
    _n -= step;
  }

  void reset() {
    _n = 0;
  }
}

int neverCalled(int x) {
  final y = x * 2;
  return y + 1;
}
