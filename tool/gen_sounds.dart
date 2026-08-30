// Generates the player feedback sounds (assets/sounds/*.wav) as plain
// 16-bit PCM mono WAV files — no binary assets to hand-edit.
//
// Run: dart run tool/gen_sounds.dart
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const sampleRate = 44100;

/// One tone: [freq] Hz for [ms], linear attack/release to avoid clicks.
void tone(List<double> samples, double freq, int ms,
    {double gain = 0.75, double attackMs = 4, double releaseMs = 25}) {
  final n = (sampleRate * ms / 1000).round();
  final aN = (sampleRate * attackMs / 1000).round();
  final rN = (sampleRate * releaseMs / 1000).round();
  for (var i = 0; i < n; i++) {
    var env = gain;
    if (i < aN) env *= i / aN;
    if (i > n - rN) env *= (n - i) / rN;
    samples.add(sin(2 * pi * freq * i / sampleRate) * env);
  }
}

void silence(List<double> samples, int ms) {
  samples.addAll(List.filled((sampleRate * ms / 1000).round(), 0.0));
}

void writeWav(String path, List<double> samples) {
  final pcm = Int8List(samples.length * 2);
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    pcm[i * 2] = v & 0xff;
    pcm[i * 2 + 1] = (v >> 8) & 0xff;
  }
  final dataBytes = pcm.length;
  final fileBytes = 36 + dataBytes;
  final out = BytesBuilder();
  void ascii(String s) => out.add(s.codeUnits);
  void u32(int v) {
    final b = ByteData(4)..setUint32(0, v, Endian.little);
    out.add(b.buffer.asUint8List());
  }

  void u16(int v) {
    final b = ByteData(2)..setUint16(0, v, Endian.little);
    out.add(b.buffer.asUint8List());
  }

  ascii('RIFF');
  u32(fileBytes);
  ascii('WAVE');
  ascii('fmt ');
  u32(16);
  u16(1); // PCM
  u16(1); // mono
  u32(sampleRate);
  u32(sampleRate * 2); // byte rate
  u16(2); // block align
  u16(16); // bits per sample
  ascii('data');
  u32(dataBytes);
  out.add(pcm);
  File(path).writeAsBytesSync(out.takeBytes());
  stdout.writeln('wrote $path (${samples.length / sampleRate}s)');
}

void main() {
  Directory('assets/sounds').createSync(recursive: true);

  // Countdown tick (PRD §22: 3-2-1).
  var s = <double>[];
  tone(s, 1000, 90, gain: 0.6);
  writeWav('assets/sounds/tick.wav', s);

  // Countdown finished / exercise started.
  s = <double>[];
  tone(s, 880, 120);
  tone(s, 1320, 220);
  writeWav('assets/sounds/start.wav', s);

  // Set/exercise completed.
  s = <double>[];
  tone(s, 1046, 160);
  writeWav('assets/sounds/beep.wav', s);

  // Rest finished.
  s = <double>[];
  tone(s, 1000, 110);
  silence(s, 60);
  tone(s, 1000, 110);
  writeWav('assets/sounds/rest_end.wav', s);

  // Workout complete (ascending arpeggio).
  s = <double>[];
  tone(s, 523, 140);
  tone(s, 659, 140);
  tone(s, 784, 140);
  tone(s, 1046, 340);
  writeWav('assets/sounds/complete.wav', s);
}
