import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:relook/aggiungi.dart' show bozza, conColore, daControllare, linkDa, sembraDenim;
import 'package:relook/data.dart';
import 'package:relook/ia.dart';
import 'package:relook/js.dart';
import 'package:relook/seconda_vita.dart' show ideePer;
import 'package:relook/ui.dart' show foto, haImmagine, leggiFoto;

void main() {
  setUp(() => app.reset());
  test('every seeded outfit resolves and has shoes', () {
    for (final o in app.outfit) {
      expect(app.pezzi(o).length, o.capi.length, reason: o.id);
      expect(app.pezzi(o).any((c) => c.slot == 'scarpe'), true, reason: o.id);
    }
    for (final x in [...negozio, ...negozioUomo, for (final l in [...negozioLook, ...negozioLookUomo]) ...l.articoli]) {
      expect(x.url.startsWith('https://') && x.foto.startsWith('https://'), true, reason: x.id);
    }
    for (final l in [...negozioLook, ...negozioLookUomo]) {
      expect(l.articoli.fold(0.0, (a, x) => a + x.prezzo), closeTo(l.prezzo, .01), reason: l.id);
      expect(l.pezzi.every((id) => app.capo(id) != null), true, reason: l.id);
    }
    for (final p in [...negozio, ...negozioUomo]) {
      expect(app.capo(p.capo), isNotNull, reason: p.id);
    }
  });
  test('a preset whose photo shows other garments is drawn from its pieces, old saves included', () {
    final o = app.look('ser_eleg')!;
    expect(o.img, isNull);
    expect(Outfit.from({...o.toJson(), 'i': 'ser_eleg'}).img, isNull);
    expect(app.look('oggi')!.img, 'oggi');
    expect(Outfit(id: 'l_cardigan', nome: '', occ: 'Look', img: 'softblue', capi: []).img, 'softblue'); // shop looks may have no owned piece to draw
  });
  test('each occasion and dresscode has clean proposals', () {
    for (final o in occasioni) {
      for (final d in ['', ...dresscode]) {
        app.occ = o;
        app.dress = d;
        final l = app.proposte();
        expect(l, isNotEmpty, reason: '$o $d');
        expect(l.expand(app.pezzi).any((c) => c.lavare || c.deposito), false);
      }
    }
  });
  test('third wear sends to laundry, undo restores', () {
    final o = app.look('oggi')!, m = app.capo('maglione_navy')!..usi = 2;
    final v = m.volte, undo = app.act(() => app.indossa(o));
    expect(app.capo('maglione_navy')!.lavare, true);
    expect(app.confermato?.id, 'oggi');
    undo();
    expect(app.capo('maglione_navy')!.lavare, false);
    expect(app.capo('maglione_navy')!.volte, v);
    expect(app.confermato, isNull);
  });
  test('cancelling today gives the garments back as they were', () {
    final fermi = [for (final c in app.fermi) c.id];
    final m = app.capo('maglione_navy')!..usi = 2;
    final (v, u) = (m.volte, m.ultimo);
    app.act(() => app.indossa(app.look('oggi')!));
    expect(m.lavare, true);
    app.load(); // also after a reload
    app.act(() => app.annulla('oggi'));
    final c = app.capo('maglione_navy')!;
    expect((c.volte, c.usi, c.ultimo, c.lavare), (v, 2, u, false));
    expect([for (final c in app.fermi) c.id], fermi);
    expect(app.diOggi, isEmpty);
    expect(app.confermato, isNull);
  });
  test('a past day added after the confirmation survives the cancel', () {
    final ieri = DateTime.now().subtract(const Duration(days: 1)).toIso8601String().substring(0, 10);
    final m = app.capo('maglione_navy')!, v = m.volte, u = m.ultimo;
    app.indossa(app.look('oggi')!);
    app.registraPassato(ieri, ['maglione_navy']);
    app.annulla('oggi');
    expect(m.volte, v + 1);
    expect(m.fermoGiorni, lessThan(3));
    app.togliPassato(ieri);
    expect((m.volte, m.ultimo), (v, u));
  });
  test('second look of the day: replace or add', () {
    final a = Outfit(id: 'a', nome: 'A', occ: 'Serata', capi: ['maglione_navy', 'denim_indaco', 'chelsea']), b = Outfit(id: 'b', nome: 'B', occ: 'Serata', capi: ['felpa_grigia', 'denim_indaco', 'chelsea']);
    int v(String id) => app.capo(id)!.volte;
    final p = {for (final id in ['maglione_navy', 'denim_indaco', 'felpa_grigia']) id: v(id)};
    app.indossa(a);
    app.indossa(a); // twice the same look: one use
    expect(v('maglione_navy'), p['maglione_navy']! + 1);
    app.indossa(b);
    expect([for (final o in app.diOggi) o.id], ['b', 'a']);
    expect(v('denim_indaco'), p['denim_indaco']! + 1);
    app.annulla('b');
    expect(v('felpa_grigia'), p['felpa_grigia']);
    expect(v('denim_indaco'), p['denim_indaco']! + 1);
    expect(app.confermato?.id, 'a');
    app.indossa(b, sostituisci: true);
    expect([for (final o in app.diOggi) o.id], ['b']);
    expect(v('maglione_navy'), p['maglione_navy']);
    expect(v('denim_indaco'), p['denim_indaco']! + 1);
  });
  test('a saved look without one of its garments is not proposed', () {
    expect([for (final o in app.looks) if (app.manca(o).isNotEmpty) o.id], isEmpty);
    final o = app.miei.firstWhere((o) => o.capi.contains('denim_indaco'));
    app.occ = o.occ;
    app.rimuovi('denim_indaco');
    expect(app.manca(o), 'un sotto');
    final l = app.proposte();
    expect(l, isNotEmpty);
    expect(l.every((x) => app.manca(x).isEmpty), true);
    expect(app.miei, contains(o)); // still among the saved ones, to be completed
  });
  test('garments put away can be found and taken back', () {
    final c = app.capo('maglione_navy')!..deposito = true;
    expect(app.nelDeposito, [c]);
    expect(app.cerca('maglione navy'), isNot(contains(c))); // pickers for outfits
    expect(app.cerca('maglione navy', deposito: true), contains(c));
    c.deposito = false;
    expect(app.nelDeposito, isEmpty);
  });
  test('a scanned bag is not compared with hats', () {
    final l = app.simili(Capo(id: 'x', nome: 'Borsa panna', cat: 5, pk: 'bag', hex: 'e5daca'));
    expect(l, isNotEmpty);
    expect(l.any((x) => x.$1.slot == 'testa'), false);
  });
  test('similar garments: same kind first, whatever the light of the photo', () {
    List<String> s(String nome, int cat, String pk, String hex) => [for (final (c, why) in app.simili(Capo(id: 'x', nome: nome, cat: cat, pk: pk, hex: hex))) '${c.nome}: $why'];
    for (final hex in ['596574', '2b2f38', '222428', '8a9bb0']) {
      final l = s('Jeans blu', 1, 'pants', hex);
      expect(l.first, 'Jeans blu: Molto simile', reason: hex);
      expect(l.every((x) => x.contains('Jeans') || x.contains('Denim')), true, reason: '$hex $l');
    }
    expect(s('Gonna nera', 1, 'skirt', '202020').every((x) => x.startsWith('Gonna')), true);
    final sn = s('Sneakers bianche', 4, 'shoes', 'd8d1c7');
    expect(sn.first, 'Sneakers bianche: Molto simile');
    expect(sn.any((x) => x.contains('rosse') || x.contains('blu')), false);
    expect(s('Blazer nero', 0, 'jacket', '1c1c1c').any((x) => x.contains('Piumino') || x.contains('Cappotto')), false);
    expect(s('Pantaloni neri', 1, 'pants', '202020'), ['Pantaloni neri: Molto simile']);
    expect(s('Gilet blu scuro', 0, 'jacket', '22242c'), isEmpty); // not a coat, a blazer or a puffer jacket
    expect(s('Kimono nero', 0, 'jacket', '1c1c1c'), isEmpty); // a kind the app does not know
    app.capi.add(Capo(id: 'g', nome: 'Gilet navy', cat: 0, pk: 'jacket', hex: '20222c'));
    expect(s('Gilet blu scuro', 0, 'jacket', '22242c'), ['Gilet navy: Molto simile']);
    for (final x in ['Veste blu scuro', 'Panciotto blu']) {
      expect(s(x, 0, 'jacket', '22242c'), ['Gilet navy: Molto simile']); // other words for the same garment
    }
    expect(famiglia(Capo(id: 'x', nome: 'Vestito nero', cat: 6)), 'abito');
    expect(s('Gonna verde', 1, 'skirt', '288c4e'), isEmpty); // same kind, other colours: nothing to show
  });
  test('similar garments seen by the AI: only good marks for garments in the picture', () {
    final g = Capo(id: 'x', nome: 'Gilet blu scuro', cat: 0, pk: 'jacket', hex: '22242c'), l = app.candidati(g);
    expect(l.length, lessThanOrEqualTo(20));
    expect(l.every((c) => c.slot == 'fuori'), true);
    final navy = l.indexWhere((c) => c.id == 'cappotto_navy') + 1, chiaro = l.indexWhere((c) => c.id == 'bomber_ruggine') + 1;
    expect(similiDa(null, g, l), null);
    expect(similiDa({'simili': 'boh'}, g, l), null);
    expect(similiDa({'simili': []}, g, l), isEmpty);
    final r = similiDa({'simili': [{'n': navy, 'voto': 9}, {'n': '$navy', 'voto': 8}, {'n': 99, 'voto': 10}, {'n': chiaro, 'voto': 9}, 3, {'n': 1, 'voto': 3}]}, g, l)!;
    expect([for (final (c, w) in r) '${c.id} $w'], ['cappotto_navy Molto simile']);
    app.capi.add(Capo(id: 'persa', nome: 'Gilet navy', cat: 0, foto: true, hex: '22242c'));
    expect(app.candidati(g, visibile: haImmagine).any((c) => c.id == 'persa'), false); // its photo is gone: nothing to look at
  });
  test('the link of a garment page is found in what people paste', () {
    expect(linkDa('https://laagam.com/products/prague-camel-trench?variant=1'), 'https://laagam.com/products/prague-camel-trench?variant=1');
    expect(linkDa('Guarda questo capo su Zara.com: http://www.zara.com/it/x.html'), 'https://www.zara.com/it/x.html');
    expect(linkDa(' www.ecoalf.com/products/a '), 'https://www.ecoalf.com/products/a');
    expect(linkDa('trench cammello'), null);
  });
  test('proposals never share a name', () {
    for (final o in occasioni) {
      app.occ = o;
      app.dress = '';
      final n = [for (final x in app.proposte()) x.nome];
      expect(n.toSet().length, n.length, reason: '$o $n');
    }
  });
  test('persists and reloads', () {
    app.act(() => app.nome = 'Prova');
    app.nome = '';
    app.load();
    expect(app.nome, 'Prova');
  });
  test('model output is validated', () {
    expect(leggiJson('Ecco:\n```json\n{"a":1}\n```')!['a'], 1);
    expect(leggiJson('niente'), isNull);
    expect(Ia.outfitDa({'capi': ['inventato', 'maglione_panna']}), isNull);
    final o = Ia.outfitDa({'capi': ['maglione_panna', 'pantaloni_neri', 'mocassini_neri', 'inventato', 'jeans_scuri'], 'occasione': 'Boh'})!;
    expect(o.capi, ['maglione_panna', 'pantaloni_neri', 'mocassini_neri']);
    expect(occasioni, contains(o.occ));
    final b = Ia.outfitDa({'capi': ['blazer_bordeaux', 'pantaloni_panna', 'mocassini_marroni'], 'occasione': 'Ufficio'})!; // no shirt from the model
    expect(b.capi.length, 4);
    expect(b.capi.map((id) => app.capo(id)!.slot).toSet(), {'fuori', 'sopra', 'sotto', 'scarpe'});
  });

  test('colour season: only known seasons and colours get through', () {
    final a = armocromiaDa({'stagione': 'inverno', 'motivo': 'Alto contrasto.', 'colori': ['nero', 'Fucsia', 'Fucsia', 'Turchese strano'], 'evita': ['Beige', 'Nero', 3]}, ['Nero', 'Fucsia', 'Beige'])!;
    expect([a.stagione, a.si, a.no], ['Inverno', ['Nero', 'Fucsia'], ['Beige']]);
    expect(armocromiaDa({'stagione': 'nessuna'}, ['Nero']), isNull);
    expect(armocromiaDa(null, ['Nero']), isNull);
  });

  test('forecast starts from the place\'s current hour', () {
    final ore = [for (var i = 0; i < 48; i++) '2026-12-${24 + i ~/ 24}T${'${i % 24}'.padLeft(2, '0')}:00'], z = List.filled(48, 0);
    final m = Meteo.da('Milano', {
      'current': {'time': '2026-12-24T22:30', 'temperature_2m': 3.1, 'apparent_temperature': -.4, 'wind_speed_10m': 4, 'relative_humidity_2m': 80, 'weather_code': 61, 'is_day': 0},
      'hourly': {'time': ore, 'temperature_2m': [for (var i = 0; i < 48; i++) i], 'weather_code': z, 'is_day': z, 'precipitation_probability': z},
      'daily': {'time': ['2026-12-24'], 'temperature_2m_min': [1], 'temperature_2m_max': [6], 'weather_code': [3], 'precipitation_probability_max': [20]},
    });
    expect(m.ora, 3);
    expect(m.sei.map((x) => x.ora), [22, 0, 3, 6, 9, 12]);
    expect(m.sei[1].temp, 24);
  });

  test('homes: none at start, the first adopts the garments, any can be deleted', () {
    expect(app.case_, isEmpty);
    app.aggiungiCasa(Casa('Roma', '', 41.9, 12.5));
    final n = app.inCasa('Roma');
    expect(n, app.attivi.length);
    app.aggiungiCasa(Casa('Bari', '', 41.1, 16.9));
    expect([app.casa, app.inCasa('Bari')], ['Bari', 0]);
    app.eliminaCasa('Roma', 'Bari');
    expect([app.casa, app.inCasa('Bari')], ['Bari', n]);
    app.eliminaCasa('Bari', '');
    expect([app.casa, app.case_.length], ['', 0]);
  });

  test('the answers given at sign up decide the first look', () {
    for (final s in dresscode) {
      app.stili = [s];
      for (final o in ['Università', 'Ufficio', 'Serata', 'Sport']) {
        app.occ = o;
        expect(app.proposte().every((x) => x.dress == s), true, reason: '$o $s');
      }
    }
    int amati(List<String> c) {
      app.colori = c;
      return app.proposte().take(3).expand(app.pezzi).where((x) => haTinta(x.nome, 'Bordeaux')).length;
    }
    app.stili = [...dresscode];
    app.stagione = '';
    app.occ = 'Ufficio';
    expect(amati(['Bordeaux']), greaterThan(amati(['Nero'])));
    app.colori = [];
    final primi = {for (final s in ['Autunno', 'Estate', 'Inverno']) (app..stagione = s).proposte().map((o) => o.id).join()};
    expect(primi.length, greaterThan(1));
    app.posti = ['Aperitivo', 'Sport'];
    expect(app.occasioniMie.take(3), ['Aperitivo', 'Sport', 'Università']);
    expect(app.occasioniMie.toSet(), occasioni.toSet());
    app.reset();
  });

  test('proposals follow the sex chosen at sign up', () {
    app.sesso = 'Uomo';
    for (final o in occasioni) {
      app.occ = o;
      final l = [for (final x in app.proposte()) if (!x.mio) x];
      expect(l.expand(app.pezzi).any((c) => c.slot == 'abito' || c.pk == 'skirt'), false, reason: o);
    }
    app.sesso = '';
  });

  test('a man never meets the demo garments of the other profile, and nothing is lost going back', () {
    final prima = app.posseduti.length;
    app.capi.insert(0, Capo(id: 'u1', nome: 'Gonna mia', cat: 1, pk: 'skirt', foto: true));
    app.outfit.add(Outfit(id: 'm1', nome: 'Mio', occ: 'Festa', capi: ['abito_verde', 'sandali'], mio: true));
    app.act(() => app.cambiaSesso('Uomo'));
    const no = ['abito_verde', 'gonna_nera', 'decollete', 'borsa_gialla', 'top_rosa', 'blusa_panna'];
    expect([app.capo('u1') != null, app.posseduti.any((c) => c.id == 'u1'), app.looks.any((o) => o.id == 'm1')], [true, true, true]);
    expect(app.posseduti.where((c) => no.contains(c.id) || (c.cat == 6)), isEmpty);
    expect([for (final o in app.looks) if (o.id != 'm1' && app.pezzi(o).any((c) => !app.posseduti.contains(c))) o.id], isEmpty);
    for (final o in occasioni) {
      for (final d in ['', ...dresscode]) {
        app.occ = o;
        app.dress = d;
        final l = [for (final x in app.proposte()) if (x.id != 'm1') x];
        expect(l, isNotEmpty, reason: '$o $d');
        expect(l.expand(app.pezzi).every(app.posseduti.contains), true, reason: '$o $d');
      }
    }
    expect(app.indossati, isNotEmpty);
    expect(app.indossati.expand((x) => app.pezzi(x.$2)).every(app.posseduti.contains), true);
    expect(app.capiShop.any((p) => negozio.contains(p)) || app.lookShop.any((p) => negozioLook.contains(p)), false);
    expect([app.tagliePant, app.taglieScarpe, app.capo('chelsea')!.taglia, app.capo('jeans_blu')!.taglia], ['48', '43', '43', '48']);
    app.load(); // the choice survives a restart
    expect(app.posseduti.any((c) => c.id == 'abito_verde'), false);
    app.cambiaSesso('Donna');
    expect([app.posseduti.length, app.tagliePant, app.capo('chelsea')!.taglia], [prima + 1, '42', '39']);
    expect(app.looks.any((o) => o.id.startsWith('uomo_')) || app.capiShop.any(negozioUomo.contains), false);
  });
  test('Shopping proposes nothing already in the wardrobe, and is never empty', () {
    for (final (s, n) in [('Donna', 6), ('Uomo', 5), ('Altro', 11)]) {
      app.cambiaSesso(s);
      expect(app.nuoviShop.length, n, reason: s);
      expect(app.nuoviShop.every((p) => p.nuovo), true, reason: s);
    }
    app.cambiaSesso('Donna');
    app.act(() => app.capi.removeWhere((c) => c.id == 'borsa_gialla'));
    expect(app.nuoviShop.map((p) => p.id), contains('p_borsa')); // no longer owned: worth proposing again
  });
  test('past uses count once, survive a restart and can be taken back in any order', () {
    final c = app.capo('trench')!..ultimo = DateTime(2026, 1, 1).millisecondsSinceEpoch, volte = c.volte, prima = c.ultimo;
    app.act(() => app.registraPassato('2026-03-10', ['trench']));
    app.act(() => app.registraPassato('2026-03-20', ['trench', 'jeans_blu']));
    app.act(() => app.registraPassato('2026-03-20', ['trench'])); // same day twice
    app.load();
    expect([app.capo('trench')!.volte, app.giorniPassati.map((x) => x.$1).toList()], [volte + 2, ['2026-03-20', '2026-03-10']]);
    expect(app.capo('trench')!.ultimo, DateTime(2026, 3, 20, 12).millisecondsSinceEpoch);
    app.act(() => app.registraPassato('2025-02-01', ['trench'])); // older than the last use: it must not go back
    expect(app.capo('trench')!.ultimo, DateTime(2026, 3, 20, 12).millisecondsSinceEpoch);
    for (final g in ['2026-03-10', '2026-03-20', '2025-02-01']) {
      app.act(() => app.togliPassato(g));
    }
    expect([app.capo('trench')!.volte, app.capo('trench')!.ultimo, app.passati.length], [volte, prima, 0]);
  });
  test('a save from before the men looks gets them once', () {
    app.act(() => app.sesso = 'Uomo');
    final v = jsonDecode(lsGet('relook.v1')!) as Map..remove('mu')..['outfit'] = [for (final o in app.outfit) if (!o.id.startsWith('uomo_')) o.toJson()];
    lsSet('relook.v1', jsonEncode(v));
    app.load();
    expect(app.looks.where((o) => o.id.startsWith('uomo_')).length, 10);
    app.act(() => app.outfit.removeWhere((o) => o.id.startsWith('uomo_')));
    app.load();
    expect(app.looks.where((o) => o.id.startsWith('uomo_')), isEmpty);
  });
  test('a wished garment is not owned, also when an older save kept it as a favourite', () {
    final n = app.posseduti.length, a = app.attivi.length, p = app.usatiPct;
    app.act(() => app.capi.add(Capo(id: 'u9', nome: 'Desiderato', cat: 0, foto: true, salvato: true, tag: ['Desiderio'])));
    app.load();
    expect([app.posseduti.length, app.attivi.length, app.usatiPct], [n, a, p]);
    expect(app.desiderati.map((c) => c.id), ['u9']);
    expect([app.desiderati.first.salvato, app.desiderati.first.deposito], [false, true]);
  });

  test('a garment given away waits in the wardrobe, out of proposals, until confirmed or cancelled', () {
    app.act(() => app.capo('maglione_navy')!..attesa = 'regalo'..aChi = 'a tua sorella');
    app.load();
    expect(app.inAttesa.map((c) => [c.id, c.aChi]), [['maglione_navy', 'a tua sorella']]);
    expect([app.attivi.any((c) => c.id == 'maglione_navy'), app.fermi.any((c) => c.id == 'maglione_navy')], [true, false]);
    for (final o in occasioni) {
      app.occ = o;
      expect(app.proposte().expand((x) => x.capi).contains('maglione_navy'), false, reason: o);
    }
    app.act(() => app.capo('maglione_navy')!..attesa = ''..aChi = '');
    expect([app.inAttesa.length, app.fermi.any((c) => c.id == 'maglione_navy')], [0, true]);
  });

  test('a second look can replace the first, and undo removes both', () {
    final n = app.indossati.length, u = app.act(() => app.indossa(app.look('oggi')!));
    app.indossa(app.look('lezione')!, sostituisci: true);
    expect(app.indossati.length, n + 1);
    expect(app.indossati.first.$2.id, 'lezione');
    u();
    expect(app.indossati.length, n);
  });
  test('age is saved, and a save from before it existed keeps its garments', () {
    app.act(() => app.eta = '25-34');
    app.eta = '';
    app.load();
    expect(app.eta, '25-34');
    final vecchio = jsonDecode(lsGet('relook.v1')!) as Map..remove('eta')..['nome'] = 'Vecchio';
    lsSet('relook.v1', jsonEncode(vecchio));
    app.load();
    expect([app.nome, app.eta, app.capi.length], ['Vecchio', '', 111]);
  });
  test('demo wardrobe can be left out and taken back without touching own garments or the account', () {
    app.nome = 'Ada';
    app.aggiungiCasa(Casa('Roma', '', 41.9, 12.5));
    app.capi.insert(0, Capo(id: 'u1', nome: 'Mio', cat: 2, foto: true, casa: 'Roma'));
    app.togliEsempio();
    expect([app.capi.length, app.outfit.length, app.esempio, app.proposte().length], [1, 0, false, 0]);
    app.caricaEsempio();
    app.caricaEsempio();
    expect([app.capi.length, app.inCasa('Roma'), app.nome, app.capo('u1')?.nome], [112, 112, 'Ada', 'Mio']);
    expect(app.outfit.map((o) => o.id).toSet().length, app.outfit.length);
  });
  test('scan draft: photo model first, then closest catalogue garment, unknown types ignored', () {
    final m = {'cat': 1, 'pk': 'pants', 'n': 0, 'hex': '112233', 'col': 'blu', 'label': ''};
    final a = bozza(m, {'tipo': 'Gonna', 'nome': 'Gonna blu', 'occasioni': ['Serata', 'Boh']});
    expect([a.cat, a.pk, a.nome, a.occ], [1, 'skirt', 'Gonna blu', ['Serata']]);
    final i = Store.capiEsempio().indexWhere((c) => c.cat == 1), e = Store.capiEsempio()[i], b = bozza({...m, 'n': i}, {'tipo': 'nessuno', 'nome': 'nessuno'});
    expect(b.nome, isNot('nessuno'));
    expect([b.pk, b.stag, b.occ, b.dress], ['pants', e.stag, e.occ, e.dress]);
  });
  test('reuse ideas: broken answers are dropped, every kind of garment has its own fallback', () {
    expect(riusoDa(null), null);
    expect(riusoDa({'idee': 'boh'}), null);
    expect(riusoDa({'idee': [{'titolo': 'Vuota', 'passi': []}, {'passi': ['x']}, 3]}), null);
    final r = riusoDa({'consiglio': ' Tienilo. ', 'idee': [{'titolo': 'Borsa', 'info': '1 ora', 'passi': ['1. Taglia', 4, 'Cuci']}]})!;
    expect([r.consiglio, r.idee.single.$1, r.idee.single.$3.join('|')], ['Tienilo.', 'Borsa', 'Taglia|Cuci']);
    for (var i = 0; i < categorie.length; i++) {
      final c = Store.capiEsempio().firstWhere((c) => c.cat == i);
      expect(ideePer(c).length, 3);
    }
    expect(ideePer(Store.capiEsempio().firstWhere((c) => c.cat == 4)).any((x) => x.$1.contains('Gilet')), false);
  });
  test('denim is told by name or by the closest catalogue garment of the same kind', () {
    final j = Store.capiEsempio().indexWhere((c) => c.cat == 1 && c.nome.contains('Jeans'));
    expect(sembraDenim({'n': -1}, {'tipo': 'pantaloni', 'nome': 'Jeans chiari'}), true);
    expect(sembraDenim({'n': j}, {'tipo': 'pantaloni', 'nome': 'Pantaloni blu'}), true);
    expect(sembraDenim({'n': j}, {'tipo': 'borsa', 'nome': 'Borsa blu'}), false);
    expect(sembraDenim({}, {'tipo': 'pantaloni', 'nome': 'Pantaloni neri'}), false);
  });
  test('a hand is not a garment, however sure the device is', () {
    const m = {'bg': true, 'dubbio': false}, mano = {'tipo': 'nessuno'}, capo = {'tipo': 'Maglione'};
    expect(daControllare(m, mano, null, true), null);
    expect(daControllare(m, capo, null, true), false);
    expect(daControllare(m, null, null, true), true); // asked, no answer
    expect(daControllare(m, null, null, false), false); // Relook AI switched off: the device decides
    expect(daControllare(m, null, 'buio', true), null);
    expect(daControllare({...m, 'certo': true}, mano, null, true), false);
  });
  test('recognised garments get a name that agrees with the colour', () {
    expect(conColore('Camicia', 'azzurro'), 'Camicia azzurra');
    expect(conColore('Scarpe', 'bianco'), 'Scarpe bianche');
    expect(conColore('Pantaloni', 'grigio'), 'Pantaloni grigi');
    expect(conColore('Pantaloni', 'marrone'), 'Pantaloni marroni');
    expect(conColore('Maglione', 'panna'), 'Maglione panna');
  });

  test('the AI gets the past as notes and always the JSON reminder', () {
    final r = Ia.richiesta('cambia colori', [['ai', 'Ciao!'], ['io', 'cena'], ['ai', 'Abito nero.']]);
    expect(r, 'Richieste precedenti: cena\nUltima proposta, da non ripetere: Abito nero.\nNuova richiesta: cambia colori\nRispondi solo con il JSON.');
    expect(Ia.richiesta('cena', [['ai', 'Ciao!']]), 'Nuova richiesta: cena\nRispondi solo con il JSON.');
  });
  test('favourite colours match garment names, plurals included', () {
    expect(haTinta('Mocassini neri', 'Nero'), isTrue);
    expect(haTinta('Sneakers rosse', 'Rosso'), isTrue);
    expect(haTinta('Blusa panna', 'Blu'), isFalse);
    expect(tinte.length % 4, 0);
    expect(tinte.keys, containsAll(['Bordeaux', 'Panna', 'Denim', 'Nero', 'Bianco', 'Verde oliva', 'Cammello', 'Rosa', 'Giallo'])); // already saved by users
  });

  group('sign-up answers', () {
    List<Outfit> oggi(String occ, {List<String> stili = const [], List<String> colori = const []}) {
      app.reset();
      app.posti = [occ];
      app.stili = [...stili];
      app.colori = [...colori];
      app.applicaQuestionario();
      return app.proposte();
    }

    test('nothing is chosen on the user\'s behalf', () {
      expect([app.stili, app.colori, app.posti, app.stagione], [[], [], [], '']);
    });
    test('Oggi opens on the main place, or on the one that fits the age', () {
      app.posti = ['Aperitivo', 'Ufficio'];
      app.applicaQuestionario();
      expect(app.occ, 'Aperitivo');
      expect(app.occasioniMie.take(2), ['Aperitivo', 'Ufficio']);
      expect(app.occasioniMie.toSet(), occasioni.toSet());
      app.posti = [];
      app.eta = '35-44';
      app.applicaQuestionario();
      expect(app.occ, 'Ufficio');
      app.eta = '18-24';
      app.applicaQuestionario();
      expect(app.occ, 'Università');
    });
    test('the default outfit has the chosen style, everywhere and for everyone', () {
      for (final s in ['Donna', 'Uomo']) {
        for (final o in occasioni) {
          for (final d in dresscode) {
            app.reset();
            app.cambiaSesso(s);
            app.posti = [o];
            app.stili = [d];
            app.applicaQuestionario();
            final l = app.proposte();
            expect(l, isNotEmpty, reason: '$s $o $d');
            expect(l.every((x) => x.dress == d), true, reason: '$s $o $d');
          }
        }
      }
    });
    test('favourite colours change the default outfit and show in it', () {
      var cambiati = 0, con = 0, casi = 0, troppi = 0;
      for (final o in occasioni) {
        final neutro = oggi(o).first;
        for (final k in ['Bordeaux', 'Verde', 'Nero', 'Azzurro']) {
          final x = oggi(o, colori: [k]).first;
          casi++;
          if (x.capi.join() != neutro.capi.join()) cambiati++;
          final n = app.pezzi(x).where((c) => app.gusto(c) >= 2).length;
          if (n > 0) con++;
          if (n > 3) troppi++;
        }
      }
      expect(con / casi, greaterThan(.8), reason: '$con/$casi');
      expect(troppi, 0); // an accent, not a uniform
      expect(cambiati / casi, greaterThan(.4), reason: '$cambiati/$casi');
    });
    test('style pictures follow sex and age, with garments that fit the style and the profile', () {
      final viste = <String>{};
      for (final s in ['Donna', 'Uomo', 'Altro']) {
        app.cambiaSesso(s);
        for (final e in ['', ...fasceEta]) {
          app.eta = e;
          for (final d in dresscode) {
            final l = app.esempioStile(d);
            expect(l.map((c) => c.slot).toSet(), containsAll(['scarpe', l.any((c) => c.slot == 'abito') ? 'abito' : 'sotto']), reason: '$s $e $d');
            expect(l.map((c) => c.slot).toSet().length, l.length, reason: '$s $e $d');
            expect(s == 'Uomo' && !l.every((c) => app.posseduti.any((x) => x.id == c.id)), false, reason: '$s $e $d');
            expect([for (final c in l) if (!c.dress.contains(d)) c.id], isEmpty, reason: '$s $e $d');
            viste.add('$s ${l.map((c) => c.id)}');
          }
        }
      }
      expect(viste.length, 36); // 3 profiles, 3 age groups, 4 styles
    });
    test('every proposed garment really has the dresscode of its look', () {
      for (final s in ['Donna', 'Uomo']) {
        for (final o in occasioni) {
          for (final d in dresscode) {
            app.reset();
            app.cambiaSesso(s);
            app.occ = o;
            app.stili = [d];
            for (final x in app.proposte()) {
              // shoes and trousers of a ready casual look may be smarter, never the opposite
              if (d != 'Casual') expect([for (final c in app.pezzi(x)) if (!c.dress.contains(d)) c.id], isEmpty, reason: '$s $o $d ${x.id}');
            }
          }
        }
      }
    });
    test('an older save gets the corrected dresscodes, not over the user\'s changes', () {
      app.capo('denim_indaco')!.dress = ['Casual', 'Elegante'];
      app.capo('chelsea')!.dress = ['Formale']; // changed by the user
      app.look('aperitivo')!.capi = ['abito_verde', 'texani'];
      app.look('spo_eleg')!.capi = ['tshirt_bianca', 'chino_beige', 'sneakers_bianche']; // changed by the user
      app.save();
      lsSet('relook.v1', jsonEncode((jsonDecode(lsGet('relook.v1')!) as Map)..remove('dc')));
      app.load();
      expect([app.capo('denim_indaco')!.dress, app.capo('chelsea')!.dress], [['Casual'], ['Formale']]);
      expect([app.look('aperitivo')!.capi.last, app.look('spo_eleg')!.capi.first], ['sandali', 'tshirt_bianca']);
    });
    test('age changes what Oggi proposes', () {
      Set<String> con(String e) {
        app.reset();
        app.cambiaSesso('Donna');
        app.eta = e;
        app.stili = ['Casual'];
        return {for (final o in ['Aperitivo', 'Festa', 'Viaggio', 'Casa']) (app..occ = o).proposte().first.capi.join()};
      }
      expect(con('18-24'), isNot(con('55 o più')));
    });
    test('proposals do not change between one rebuild and the next', () {
      for (final o in occasioni) {
        final a = [for (final x in oggi(o, stili: ['Elegante', 'Casual'], colori: ['Blu'])) x.id];
        expect([for (final x in app.proposte()) x.id], a, reason: o);
      }
    });
    test('feeling the cold brings warmer clothes', () {
      double caldi(int f) {
        app.reset();
        app.freddo = f;
        final c = [for (final o in occasioni) ...(app..occ = o).proposte().expand(app.pezzi)];
        return c.where((x) => x.stag.contains('Inverno')).length / c.length;
      }
      expect(caldi(0), greaterThan(caldi(4)));
    });
    test('sizes reach the demo garments, colours reach Shopping', () {
      app.taglieTop = 'S · M';
      app.tagliePant = '38';
      app.taglieScarpe = '37';
      app.applicaQuestionario();
      expect([app.capo('trench')!.taglia, app.capo('jeans_blu')!.taglia, app.capo('chelsea')!.taglia, app.capo('borsa_gialla')!.taglia], ['S', '38', '37', 'Unica']);
      app.colori = ['Bordeaux'];
      expect(app.nuoviShop.first.id, 'p_sciarpa');
    });
  });

  test('stato AI: tutto, in parte, senza', () {
    Map d({int cr = 0, int ri = 0, int fo = 0}) => {'crediti': {'usati': cr, 'tetto': 10000}, 'richieste': {'usati': ri, 'tetto': 450}, 'foto': {'usati': fo, 'tetto': 40, 'costo': 107}, 'ritagli': {'usati': 0, 'tetto': 5000}};
    expect(statoIa(d(), true, true).tutto, true);
    expect(statoIa(d(cr: 9950), true, true).manca.single, contains('raddrizzate')); // not enough left for one photo
    expect(statoIa(d(ri: 450), true, true).titolo, contains('in parte'));
    expect(statoIa(d(cr: 10000), true, true).titolo, startsWith('Senza AI'));
    expect(statoIa(d(), false, true).titolo, startsWith('Senza AI'));
  });

  test('AI starts on, also after the old reset, and stays off when switched off', () {
    (bool, bool) dopo(String salvato) {
      lsSet('relook.ia', salvato);
      Ia.load();
      return (Ia.attiva, Ia.foto);
    }

    expect(dopo('{}'), (true, true));
    expect(dopo('{"url":"","foto":false}'), (true, true)); // left by the old "Riparti da zero"
    expect(dopo('{"url":"","foto":true}'), (false, true)); // switched off by hand
    expect(dopo('{"url":"https://relook-ai.pages.dev/v1","foto":false}'), (true, false));
    Ia.set(false, false);
    Ia.load();
    expect((Ia.attiva, Ia.foto), (false, false));
    Ia.set(true, true);
  });

  test('one broken stored photo hides no other, and a newer one is kept', () {
    foto.clear();
    foto['nuova'] = base64Decode('AQID');
    leggiFoto(jsonEncode({'rotta': 'data:image/webp;base64,%%', 'vuota': 'data:image/webp;base64,', 'nulla': null, 'buona': 'data:image/webp;base64,BAUG', 'nuova': 'data:image/webp;base64,BAUG'}));
    expect(foto, {'nuova': [1, 2, 3], 'buona': [4, 5, 6]});
    foto.clear();
  });
}
