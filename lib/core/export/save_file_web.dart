import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Hands the text to the browser as a normal download.
Future<void> saveTextFile(String name, String text) async {
  final blob = web.Blob(
      [text.toJS].toJS, web.BlobPropertyBag(type: 'text/csv;charset=utf-8'));
  final url = web.URL.createObjectURL(blob);
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  web.document.body!.append(link);
  link.click();
  link.remove();
  // Phones may still be reading the file just after the click.
  Future.delayed(
      const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
}
