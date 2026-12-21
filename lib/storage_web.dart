import 'dart:js_interop';

@JS('diaryStorage.load')
external JSPromise<JSString> _load();
@JS('diaryStorage.save')
external JSPromise<JSBoolean> _save(JSString json);

Future<String> readDiary() async => (await _load().toDart).toDart;
Future<void> writeDiary(String json) async {
  await _save(json.toJS).toDart;
}
