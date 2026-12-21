import 'dart:io';
import 'package:path_provider/path_provider.dart';

Future<File> _local() async {
  final directory = await getApplicationDocumentsDirectory();
  return File('${directory.path}/bluediary.json');
}

Future<String> readDiary() async {
  final file = await _local();
  if (!await file.exists()) return 'null';
  return file.readAsString();
}

Future<void> writeDiary(String json) async {
  final file = await _local();
  final temp = await File('${file.path}.tmp').writeAsString(json, flush: true);
  await temp.rename(file.path);
}
