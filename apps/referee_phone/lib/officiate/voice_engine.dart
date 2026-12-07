import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

// Closed phrases measured against the spoken yellow-card example. A wider
// list dropped the team word. The model is not shipped in the app: without
// it this returns null and the watch stores nothing.
const cardGrammar =
    '["yellow card home number sixteen unsporting behaviour","yellow card home number sixteen unsporting behavior","[unk]"]';

const _modelFallback = '/tmp/forref-voice/vosk-model-small-en-us-0.15';
const _libFallback = '/tmp/forref-voice/vosk-linux-x86_64-0.3.45/libvosk.so';

String? _existingDir(String? path) =>
    path != null && path.isNotEmpty && Directory(path).existsSync()
        ? path
        : null;

String? _existingFile(String? path) =>
    path != null && path.isNotEmpty && File(path).existsSync() ? path : null;

String? closedCardModelPath() =>
    _existingDir(Platform.environment['FORREF_VOSK_MODEL']) ??
    _existingDir(_modelFallback);

String? closedCardLibraryPath() =>
    _existingFile(Platform.environment['FORREF_VOSK_LIB']) ??
    _existingFile(_libFallback);

Future<void>? _busy;

/// Words for one PCM buffer, or null when the local engine is absent.
Future<String?> readClosedCard(Int16List pcm, int rate) {
  final run = _busy ?? Future<void>.value();
  final next = run.then((_) => _recognize(pcm, rate));
  _busy = next.then((_) {}, onError: (_) {});
  return next;
}

Future<String?> _recognize(Int16List pcm, int rate) async {
  final modelPath = closedCardModelPath();
  final libPath = closedCardLibraryPath();
  if (modelPath == null || libPath == null || pcm.isEmpty) return null;
  final session = _VoskSession.open(libPath, modelPath);
  if (session == null) return null;
  return session.recognize(pcm, rate, cardGrammar);
}

class _VoskSession {
  _VoskSession(this._lib, this._model);

  static _VoskSession? _open;

  final DynamicLibrary _lib;
  final Pointer<Void> _model;

  static _VoskSession? open(String libPath, String modelPath) {
    final cached = _open;
    if (cached != null) return cached;
    try {
      final lib = DynamicLibrary.open(libPath);
      lib.lookupFunction<Void Function(Int32), void Function(int)>(
        'vosk_set_log_level',
      )(-1);
      final modelNew = lib.lookupFunction<Pointer<Void> Function(Pointer<Utf8>),
          Pointer<Void> Function(Pointer<Utf8>)>('vosk_model_new');
      final path = modelPath.toNativeUtf8();
      final model = modelNew(path);
      malloc.free(path);
      if (model == nullptr) return null;
      return _open = _VoskSession(lib, model);
    } on ArgumentError {
      return null;
    }
  }

  String? recognize(Int16List pcm, int rate, String grammar) {
    final create = _lib.lookupFunction<
        Pointer<Void> Function(Pointer<Void>, Float, Pointer<Utf8>),
        Pointer<Void> Function(Pointer<Void>, double, Pointer<Utf8>)>(
      'vosk_recognizer_new_grm',
    );
    final accept = _lib.lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Uint8>, Int32),
        int Function(Pointer<Void>, Pointer<Uint8>, int)>(
      'vosk_recognizer_accept_waveform',
    );
    final finalResult = _lib.lookupFunction<
        Pointer<Utf8> Function(Pointer<Void>),
        Pointer<Utf8> Function(Pointer<Void>)>(
      'vosk_recognizer_final_result',
    );
    final release = _lib.lookupFunction<Void Function(Pointer<Void>),
        void Function(Pointer<Void>)>('vosk_recognizer_free');
    final phrase = grammar.toNativeUtf8();
    final recognizer = create(_model, rate.toDouble(), phrase);
    malloc.free(phrase);
    if (recognizer == nullptr) return null;
    final bytes = pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.lengthInBytes);
    final data = malloc<Uint8>(bytes.length);
    try {
      data.asTypedList(bytes.length).setAll(0, bytes);
      accept(recognizer, data, bytes.length);
      final result = finalResult(recognizer);
      if (result == nullptr) return null;
      final decoded = jsonDecode(result.toDartString());
      if (decoded is! Map) return null;
      final text = decoded['text'];
      return text is String && text.trim().isNotEmpty ? text.trim() : null;
    } finally {
      malloc.free(data);
      release(recognizer);
    }
  }
}
