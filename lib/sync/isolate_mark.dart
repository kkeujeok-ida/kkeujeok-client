import 'dart:async';
import 'dart:isolate';
import 'dart:math';
import 'dart:ui' show IsolateNameServer;

/// Names this isolate, so another isolate of the same process can ask whether
/// it still runs. Closing the app from the recents list ends the UI isolate
/// but often not the process: a process id alone cannot tell.
class IsolateMark {
  static final _port = RawReceivePort((Object? m) {
    // An isolate that was busy too long was taken for dead: back again.
    self;
    if (m is SendPort) m.send(true);
  })..keepIsolateAlive = false;
  static final _random = Random.secure();
  static final String _self = List.generate(
    16,
    (_) => _random.nextInt(16).toRadixString(16),
  ).join();

  static String _name(String mark) => 'kkeujeok-isolate-$mark';

  /// This isolate's mark, registered (again when another isolate took it for
  /// dead and removed it).
  static String get self {
    if (IsolateNameServer.lookupPortByName(_name(_self)) == null) {
      IsolateNameServer.registerPortWithName(_port.sendPort, _name(_self));
    }
    return _self;
  }

  /// Whether the isolate that wrote [mark] in this process still answers.
  /// It is asked twice: a frozen process may wake up past the first timeout.
  static Future<bool> alive(
    String mark, {
    Duration wait = const Duration(seconds: 3),
  }) async {
    if (mark == _self) return true;
    for (var i = 0; i < 2; i++) {
      final port = IsolateNameServer.lookupPortByName(_name(mark));
      if (port == null) return false;
      final answer = ReceivePort();
      try {
        port.send(answer.sendPort);
        await answer.first.timeout(wait);
        return true;
      } on TimeoutException {
        // Asked once more, then taken for dead.
      } finally {
        answer.close();
      }
    }
    IsolateNameServer.removePortNameMapping(_name(mark));
    return false;
  }
}
