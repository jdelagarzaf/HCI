import 'dart:convert';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'data.dart';
import 'js.dart';
import 'ui.dart';

/// Bridge with the desktop simulator (home screen, notifications, 3D room).
bool sim = false, standalone = false, ios = false;
double safeTop = 0, safeBottom = 0;
final collegato = ValueNotifier<String?>(null); // 'occhiali' | 'specchio'
String? provaId; // look currently on the avatar
void Function(String where)? apri;
VoidCallback? suCollegato;

Future<void> leggiEnv() async {
  try {
    final e = jsonDecode(await js('env'));
    sim = e['sim'];
    standalone = e['standalone'];
    ios = e['ios'];
    safeTop = sim ? 52 : e['t'] * 1.0;
    safeBottom = sim ? 18 : e['b'] * 1.0;
  } catch (_) {}
}

void invia(Map m) => js('post', [jsonEncode(m)]).ignore();

String _img(Capo c) => foto[c.id] != null ? 'data:image/webp;base64,${base64Encode(foto[c.id]!)}' : 'app/assets/assets/capi/${c.id.startsWith('u_') ? c.id.substring(2) : c.id}.webp';
Map _look(Outfit o) => {
      'id': o.id,
      'nome': o.nome,
      'img': o.immagine == null ? null : 'app/assets/assets/outfit/${o.immagine}.webp',
      'pezzi': [for (final c in app.pezzi(o)) {'id': c.id, 'nome': c.nome, 'slot': c.slot, 'pk': c.pk, 'hex': c.hex, 'img': _img(c)}],
    };

List<Outfit> _camerino(Outfit primo) {
  final l = <Outfit>[primo];
  for (final o in [...app.proposte(), ...app.looks]) {
    if (l.length < 6 && !l.any((x) => x.id == o.id) && app.pezzi(o).isNotEmpty) l.add(o);
  }
  return l;
}

List<Outfit> _inviati = [];
void collega(String device, Outfit o) {
  provaId = o.id;
  _inviati = _camerino(o);
  invia({'type': 'connect', 'device': device, 'current': o.id, 'looks': [for (final x in _inviati) _look(x)]});
}

void scollega() {
  if (collegato.value == null) return;
  collegato.value = null;
  invia({'type': 'disconnect'});
}

/// Changing the look on the phone changes the reflection straight away.
void mostra(Outfit o) {
  if (collegato.value == null || (o.id == provaId && _inviati.contains(o))) return;
  provaId = o.id;
  _inviati = _camerino(o);
  invia({'type': 'look', 'current': o.id, 'looks': [for (final x in _inviati) _look(x)]});
}

void ascolta() => onHost((m) {
      switch (m['type']) {
        case 'connected':
          collegato.value = m['device'];
          app.act(() => app.dispositivi.contains(m['device']) ? null : app.dispositivi.add(m['device']));
          suCollegato?.call();
        case 'disconnected':
          collegato.value = null;
        case 'worn':
          final o = _inviati.where((x) => x.id == m['id']).firstOrNull ?? app.look(m['id']);
          if (o == null) return;
          final undo = app.act(() {
            app.indossa(o);
            if (occasioni.contains(o.occ)) app.occ = o.occ;
          });
          apri?.call('oggi');
          toast('Outfit confermato dal camerino · Capi registrati come indossati', undo: undo);
        case 'select':
          provaId = m['id'];
        case 'open':
          apri?.call(m['where']);
      }
    });
