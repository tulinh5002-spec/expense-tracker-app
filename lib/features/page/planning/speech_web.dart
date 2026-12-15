import 'dart:js_interop';

@JS('doctorVoice.supported')
external bool supported();
@JS('doctorVoice.stop')
external void stop();
@JS('doctorVoice.listen')
external JSPromise<JSString> _listen();
Future<String> listen() async => (await _listen().toDart).toDart;

@JS('doctorVoice.cancel')
external void cancel();
