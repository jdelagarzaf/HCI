import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relook/aggiungi.dart';
import 'package:relook/crea.dart';
import 'package:relook/data.dart';
import 'package:relook/guardaroba.dart';
import 'package:relook/home.dart';
import 'package:relook/ia.dart';
import 'package:relook/icons.dart';
import 'package:relook/main.dart';
import 'package:relook/meteo.dart';
import 'package:relook/onboarding.dart';
import 'package:relook/ponte.dart' show collegato, idCollegato, suRifiuto;
import 'package:relook/profilo.dart';
import 'package:relook/prova.dart';
import 'package:relook/seconda_vita.dart';
import 'package:relook/shopping.dart';
import 'package:relook/ui.dart';

const _vuoti = ['Oggi', 'Guardaroba', 'Shopping', 'ScegliCapi', 'CreaOccasione', 'MieiOutfit', 'ChatAI', 'Categoria', 'CambioStagione', 'Deposito', 'CapiFermi', 'DaLavare', 'ScegliDaLavare', 'Salvati', 'CentroNotifiche', 'Profilo', 'Case_', 'OutfitIndossati', 'Preferenze', 'Privacy', 'Setup', 'Aggiungi', 'Verifica'];

/// Every page must lay out on a phone, with and without a home, without a single framework error.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final f = FontLoader('DM Sans'); // the real font: the test one is far wider and overflows where phones do not
    for (final w in [400, 500, 600, 700]) {
      f.addFont(rootBundle.load('assets/fonts/DMSans-$w.ttf'));
    }
    await f.load();
  });
  dettaglio = (c) => const SizedBox();
  apriProfilo = () {};
  final pagine = <String, Widget Function()>{
    'Oggi': () => const Oggi(), 'Guardaroba': () => const Guardaroba(), 'Shopping': () => const Shopping(),
    'Composto': () => Composto(app.proposte().first), 'ModificaManuale': () => ModificaManuale(app.proposte().first),
    'IlTuoOutfit': () => IlTuoOutfit(app.proposte().first), 'DettaglioOutfit': () => DettaglioOutfit(app.looks.first.id),
    'ScegliCapi': () => const ScegliCapi('Serata', 'Casual'), 'CreaOccasione': () => const CreaOccasione(), 'MieiOutfit': () => const MieiOutfit(), 'ChatAI': () => const ChatAI(),
    'ScegliProva': () => ScegliProva(app.proposte().first), 'Categoria': () => const Categoria(0),
    'DettaglioCapo': () => DettaglioCapo(app.capo('trench')!), 'ModificaCapo': () => ModificaCapo(app.capo('trench')!), 'CapoAggiunto': () => CapoAggiunto(app.capo('trench')!, () {}),
    'CambioStagione': () => const CambioStagione(), 'Deposito': () => const Deposito(), 'CapiFermi': () => const CapiFermi(), 'DaLavare': () => const DaLavare(), 'ScegliDaLavare': () => const ScegliDaLavare(), 'Salvati': () => const Salvati(),
    'Riuso': () => Riuso(app.capo('trench')!), 'Vendi': () => Vendi(app.capo('trench')!), 'Regala': () => Regala(app.capo('trench')!), 'Dona': () => Dona(app.capo('trench')!), 'InAttesa': () { app.capo('trench')!..attesa = 'dono'..aChi = 'a Caritas'; return const InAttesa(); },
    'Profilo': () => const Profilo(), 'Case_': () => const Case_(), 'OutfitIndossati': () => const OutfitIndossati(), 'AggiungiPassato': () => const AggiungiPassato(), 'Preferenze': () => const Preferenze(), 'Armocromia': () => const Armocromia(),
    'ScopriStagione': () => const ScopriStagione(), 'Dispositivi': () => const Dispositivi(), 'Notifiche': () => const Notifiche(), 'CentroNotifiche': () => const CentroNotifiche(), 'Privacy': () => const Privacy(), 'Aiuto': () => const Aiuto(),
    'UsoIa': () => const UsoIa(dati: {'crediti': {'usati': 6616, 'tetto': 10000}, 'richieste': {'usati': 450, 'tetto': 450}, 'foto': {'usati': 3, 'tetto': 40}, 'ritagli': {'usati': 28, 'tetto': 5000}, 'giorni': [{'giorno': '2026-12-28', 'crediti': 0}, {'giorno': '2026-12-29', 'crediti': 6616}]}), 'PaginaMeteo': () => const PaginaMeteo(), 'Benvenuto': () => const Benvenuto(), 'Accesso': () => const Accesso(nuovo: true), 'Setup': () => const Setup(), 'CaricaCapi': () => const CaricaCapi(),
    'Aggiungi': () => const Aggiungi(), 'Verifica': () => const Verifica(), 'Simili': () => Simili(Capo(id: 'x', nome: 'Jeans blu', cat: 1, pk: 'pants', hex: '596574'), 'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7'),
  };
  for (final MapEntry(key: nome, value: f) in pagine.entries) {
    for (final (casa, vuoto) in [(false, false), (true, false), if (_vuoti.contains(nome)) (true, true)]) {
      testWidgets('$nome ${casa ? 'with a home' : 'without homes'}${vuoto ? ', empty wardrobe' : ''}', (w) async {
        w.view.physicalSize = const Size(402, 874);
        w.view.devicePixelRatio = 1;
        addTearDown(w.view.reset);
        app.reset();
        if (casa) app.aggiungiCasa(Casa('Torino', 'Piemonte', 45.07, 7.69));
        if (vuoto) app.togliEsempio();
        await w.pumpWidget(MaterialApp(navigatorKey: nav, home: Material(child: f())));
        for (var i = 0; i < 4; i++) {
          await w.pump(const Duration(milliseconds: 500));
          expect(w.takeException(), isNull);
        }
        await w.pumpWidget(const SizedBox());
        await w.pump(const Duration(seconds: 20));
        w.takeException();
      });
    }
  }

  testWidgets('after a possible purchase the suggested looks open, with the garment that is not owned', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    app.reset();
    final c = app.capo('trench')!, n = app.capi.length;
    app.capi.remove(c);
    const px = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: Abbinamenti(c, px)));
    await w.pump(const Duration(seconds: 1));
    expect(app.capi.length, n - 1);
    await w.tap(find.byIcon(L.chevronRight).first);
    await w.pump();
    await w.pump(const Duration(seconds: 1));
    expect(w.takeException(), isNull);
    expect((find.text('Prova il look').evaluate().length, find.text('Da comprare').evaluate().length), (1, 1));
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 5));
    expect(app.capo('trench'), isNull);
    w.takeException();
  });
  testWidgets('the plus button opens and closes one menu', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    for (final aperti in [1, 0, 1, 0]) {
      menuPiu(0);
      await w.pumpAndSettle();
      expect(find.text('Scatta una foto'), findsNWidgets(aperti));
    }
  });
  testWidgets('a look worn from the glasses or the mirror comes on screen at once', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    app.reset();
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Material(child: Oggi())));
    await w.pump(const Duration(seconds: 1));
    String visto() => w.widgetList<OutfitView>(find.byType(OutfitView).hitTestable()).single.o.id;
    final prima = visto(), stessa = app.proposte().last, altra = app.looks.firstWhere((o) => o.occ != app.occ);
    for (final o in [stessa, app.proposte()[1], altra]) { // same occasion twice, then another one
      app.act(() {
        app.indossa(o);
        app.occ = o.occ;
      });
      await w.pump();
      await w.pump(const Duration(seconds: 1));
      expect(visto(), o.id);
      expect(find.text('Confermato · Annulla'), findsOneWidget);
    }
    expect(stessa.id, isNot(prima));
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 20));
  });

  testWidgets('devices can be added with a name, connected one by one and removed', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    app.reset();
    Future<void> attendi() async {
      await w.pump();
      await w.pump(const Duration(seconds: 1));
      await w.pump(const Duration(seconds: 1));
    }

    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Dispositivi()));
    await attendi();
    expect(find.text('Collega'), findsNWidgets(2));
    await w.tap(find.text('Aggiungi dispositivo'));
    await attendi();
    await w.tap(find.descendant(of: find.byType(Scelta), matching: find.text('Smart Mirror')));
    await w.enterText(find.byType(TextField), 'Specchio in camera');
    await w.tap(find.text('Aggiungi'));
    await attendi();
    expect([for (final d in app.dispositivi) (d.tipo, d.nome)], [('occhiali', 'Occhiali see-through'), ('specchio', 'Smart Mirror'), ('specchio', 'Specchio in camera')]);
    app.load(); // stays after a restart
    expect(app.dispositivi.length, 3);
    collegato.value = 'specchio';
    idCollegato.value = app.dispositivi.last.id;
    await attendi();
    expect(find.text('Collegato · Scollega'), findsOneWidget); // the other mirror is not shown as connected
    for (final n in ['Specchio in camera', 'Smart Mirror', 'Occhiali see-through']) {
      await w.tap(find.byWidgetPredicate((x) => x is Tondo && x.label == 'Rimuovi $n'));
      await attendi();
      await w.tap(find.text('Rimuovi'));
      await attendi();
      expect(app.dispositivi.any((d) => d.nome == n), false);
      expect(collegato.value, isNull);
    }
    expect(find.textContaining('Non hai dispositivi'), findsOneWidget);
    app.load();
    expect(app.dispositivi, isEmpty); // the initial ones do not come back
    expect([app.aggiungiDispositivo('occhiali', '').nome, app.aggiungiDispositivo('occhiali', ' ').nome], ['Occhiali see-through', 'Occhiali see-through 2']);
    app.dispositivi.clear();
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: ScegliProva(app.proposte().first)));
    await attendi();
    expect(find.text('Aggiungi dispositivo'), findsOneWidget);
    expect(w.takeException(), isNull);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 20));
    app.reset();
  });

  testWidgets('every size is in sight at sign up, without scrolling', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    w.view.padding = const FakeViewPadding(top: 52, bottom: 18);
    addTearDown(w.view.reset);
    app.reset();
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Material(child: Setup())));
    for (var i = 0; i < 6; i++) {
      await w.tap(find.text('Continua'));
      await w.pump(const Duration(milliseconds: 700));
      await w.pump(const Duration(milliseconds: 700));
    }
    expect(find.text('Le tue taglie'), findsOneWidget);
    expect(find.byType(Scelta).hitTestable(), findsNWidgets(8 + 11 + 14));
    expect(w.getBottomLeft(find.text('47')).dy, lessThan(w.getTopLeft(find.widgetWithText(Btn, 'Continua')).dy));
    await w.tap(find.text('XXS'));
    await w.tap(find.text('3XL'));
    await w.tap(find.text('47'));
    await w.pump(const Duration(seconds: 1));
    expect([app.taglieTop, app.taglieScarpe], ['XXS · M · 3XL', '39 · 47']);
    expect(w.takeException(), isNull);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 20));
    app.reset();
  });

  testWidgets('a refusal on the glasses or the mirror closes the waiting page once', (w) async {
    app.reset();
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Material(child: Text('base'))));
    nav.currentState!.push(MaterialPageRoute(builder: (_) => Material(child: Connessione('specchio', app.looks.first))));
    await w.pump();
    await w.pump(const Duration(seconds: 1));
    expect(find.text('Connessione in corso'), findsOneWidget);
    suRifiuto!();
    expect(suRifiuto, isNull);
    await w.pump();
    await w.pump(const Duration(seconds: 1));
    expect(find.text('Connessione in corso'), findsNothing);
    expect(find.text('base'), findsOneWidget);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 20));
  });

  testWidgets('sign up: age and an empty wardrobe can be chosen, back and changed', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    app.reset();
    Future<void> tocca(String s) async {
      await w.tap(find.text(s));
      await w.pump(const Duration(milliseconds: 700));
      await w.pump(const Duration(milliseconds: 700));
    }
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Material(child: Setup())));
    await w.pump(const Duration(seconds: 1));
    await tocca('25-34');
    await tocca('Continua');
    await tocca('Parto da zero');
    expect([app.eta, app.capi.length], ['25-34', 0]);
    await tocca('Guardaroba demo');
    expect(app.capi.length, 111);
    await tocca('Parto da zero');
    await tocca('Continua');
    expect(app.posti, isEmpty); // nothing is chosen beforehand
    await tocca('Sport');
    for (var i = 0; i < 6; i++) {
      await tocca('Continua');
    }
    expect([app.posti, app.occ], [['Sport'], 'Sport']); // the home opens there
    expect(find.text('Lo faccio dopo'), findsOneWidget);
    expect(app.capi, isEmpty);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 20));
  });
  testWidgets('search narrows the wash list and the outfit builder, and says when nothing matches', (w) async {
    app.reset();
    for (final p in [const ScegliDaLavare(), const ScegliCapi('Serata', 'Casual')]) {
      await w.pumpWidget(MaterialApp(home: Scaffold(body: p)));
      await w.pump(const Duration(seconds: 1));
      expect(find.byType(CapoCard), findsWidgets);
      await w.enterText(find.byType(TextField), 'trench');
      await w.pump(const Duration(seconds: 1));
      final nomi = [for (final c in w.widgetList<CapoCard>(find.byType(CapoCard))) c.c.nome];
      expect(nomi, isNotEmpty);
      expect(nomi.every((n) => n.toLowerCase().contains('trench')), true, reason: '$nomi');
      await w.enterText(find.byType(TextField), 'zzz');
      await w.pump(const Duration(seconds: 1));
      expect(find.text('Nessun capo trovato'), findsOneWidget);
      await w.pumpWidget(const SizedBox());
    }
  });
}
