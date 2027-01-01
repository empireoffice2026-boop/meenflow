import 'dart:js_interop';

import 'package:web/web.dart' as web;

const canPrint = true;

/// Opens [html] in a new tab, which prints itself. False if the browser
/// blocked the tab.
bool printHtml(String html) {
  final tab = web.window.open('', '_blank');
  if (tab == null) return false;
  tab.document.write(html.toJS);
  tab.document.close();
  return true;
}
