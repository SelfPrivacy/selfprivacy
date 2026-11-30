import 'dart:io';

Future<void> main(final List<String> arguments) async {
  final file = await File(arguments.single).open(mode: FileMode.append);
  try {
    await file.lock(FileLock.exclusive);
  } on FileSystemException {
    exitCode = 23;
  } finally {
    await file.close();
  }
}
