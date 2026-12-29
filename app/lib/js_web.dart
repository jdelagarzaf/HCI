import 'dart:convert';
import 'dart:js_interop';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

@JS('relook')
external JSPromise<JSString> _relook(String fn, String args);
@JS('relookOn')
external set _relookOn(JSFunction f);

String? lsGet(String k) => web.window.localStorage.getItem(k);
void lsSet(String k, String v) {
  try {
    web.window.localStorage.setItem(k, v);
  } catch (_) {} // private mode / quota: keep working in memory
}

/// Clockwise quarter turns that keep the app upright on a phone held sideways.
int giri() => !web.window.matchMedia('(pointer: coarse)').matches ? 0 : switch (web.window.screen.orientation.angle) { 90 => 3, 270 => 1, _ => 0 };

/// Calls web/relook.js.
Future<String> js(String fn, [List<Object?> args = const []]) async => (await _relook(fn, jsonEncode(args)).toDart).toDart;

/// Messages from the desktop shell (3D room, home screen).
void onHost(void Function(Map) f) => _relookOn = ((String s) => f(jsonDecode(s))).toJS;

/// A raw DOM element (video/canvas) inside the Flutter scene.
Widget dom(String tag, String id, {String style = ''}) => HtmlElementView.fromTagName(
      key: ValueKey(id),
      tagName: tag,
      onElementCreated: (e) {
        final h = e as web.HTMLElement;
        h.id = id;
        h.style.cssText = 'width:100%;height:100%;object-fit:cover;pointer-events:none;$style';
        if (tag == 'video') {
          for (final a in ['playsinline', 'muted', 'autoplay']) {
            h.setAttribute(a, '');
          }
          (h as web.HTMLVideoElement).muted = true;
        }
      },
    );
