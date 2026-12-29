// VM stand-in so the store can be unit tested without a browser.
import 'package:flutter/widgets.dart';

final Map<String, String> _ls = {};
String? lsGet(String k) => _ls[k];
void lsSet(String k, String v) => _ls[k] = v;
int giri() => 0;
Future<String> js(String fn, [List<Object?> args = const []]) => Future.error(UnsupportedError(fn));
void onHost(void Function(Map) f) {}
Widget dom(String tag, String id, {String style = ''}) => const SizedBox();
