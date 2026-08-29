/// Fake monotonic clock for deterministic state-machine tests.
class FakeClock {
  Duration _t = Duration.zero;

  Duration call() => _t;

  void advance(Duration d) => _t += d;
}
