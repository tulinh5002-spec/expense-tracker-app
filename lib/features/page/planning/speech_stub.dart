bool supported() => false;
void stop() {}
Future<String> listen() async => throw UnsupportedError('Speech');

void cancel() {}
