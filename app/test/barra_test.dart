import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relook/crea.dart';
import 'package:relook/data.dart';
import 'package:relook/guardaroba.dart';
import 'package:relook/home.dart';
import 'package:relook/main.dart';
import 'package:relook/profilo.dart';
import 'package:relook/ui.dart';

void main() {
  testWidgets('the bell lists the notices, each opens its section, then they count as read', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    app.reset();
    apriNotifiche = () => go(const CentroNotifiche(), bar: false);
    Future<void> attendi() async {
      for (var i = 0; i < 5; i++) {
        await w.pump(const Duration(milliseconds: 400));
      }
    }

    expect(app.nuove, isNotEmpty);
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Guardaroba()));
    await attendi();
    for (final (titolo, tipo) in [('Capi da lavare', DaLavare), ('Capi che non usi più', CapiFermi), if (app.notifiche.any((n) => n.tipo == 'stagione')) ('Cambio di stagione', CambioStagione)]) {
      apriNotifiche();
      await attendi();
      expect(app.nuove, isEmpty);
      await w.tap(find.descendant(of: find.byType(CentroNotifiche), matching: find.text(titolo)));
      await attendi();
      expect(find.byType(tipo), findsOneWidget);
      nav.currentState!.popUntil((r) => r.isFirst);
      await attendi();
    }
    app.act(() => app.capi.firstWhere((c) => !c.lavare).lavare = true);
    expect(app.nuove, hasLength(1)); // one more garment to wash is news
    app.act(() => app.notLavare = false);
    expect(app.notifiche.any((n) => n.tipo == 'lavare'), isFalse);
    app.notLavare = true;
    expect(w.takeException(), isNull);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 5));
  });
  _barra();
  testWidgets('season change is confirmed without the tab bar on top', (w) async {
    w.view.physicalSize = const Size(390, 844);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    Future<void> attendi() async {
      for (var i = 0; i < 8; i++) {
        await w.pump(const Duration(milliseconds: 300));
      }
    }

    dettaglio = (_) => const SizedBox();
    apriProfilo = () {};
    app.reset();
    app.avviato = true;
    await w.pumpWidget(const RelookApp());
    vaiTab(1);
    await attendi();
    await w.tap(find.text('Cambio di stagione'));
    await attendi();
    expect(find.byType(CambioStagione), findsOneWidget);
    final fermi = {for (final c in app.fermi) c.id}, via = {for (final c in app.capi) if (!fermi.contains(c.id) && c.stag.isNotEmpty && !c.stag.contains(app.stagioneOra())) c.id};
    expect(via, isNotEmpty);
    await w.tapAt(w.getCenter(find.text('Conferma')));
    await attendi();
    expect(find.byType(CambioStagione), findsNothing);
    expect({for (final c in app.capi) if (c.deposito) c.id}, via); // the undecided ones stay in the wardrobe
    expect(fermi, isNotEmpty);
    expect({for (final c in app.fermi) c.id}, fermi);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 5));
  });
  testWidgets('changing the occasion updates title and outfits without errors', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    app.reset();
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Oggi()));
    await w.pump(const Duration(seconds: 1));
    expect(w.takeException(), isNull);
    for (final o in ['Ufficio', 'Festa', 'Sport']) {
      app.act(() => app.occ = o);
      await w.pump();
      expect(w.takeException(), isNull);
      await w.pump(const Duration(seconds: 1));
      expect(find.text(o), findsOneWidget);
    }
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 5));
  });
  testWidgets('back swipe starts a little inside the edge, a short one springs back', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Text('prima')));
    go(const Scaffold(body: Text('seconda')));
    await w.pumpAndSettle();
    await w.timedDragFrom(const Offset(27, 400), const Offset(90, 0), const Duration(milliseconds: 900));
    await w.pumpAndSettle();
    expect(find.text('seconda'), findsOneWidget);
    await w.timedDragFrom(const Offset(27, 400), const Offset(300, 0), const Duration(milliseconds: 300));
    await w.pumpAndSettle();
    expect((find.text('seconda').evaluate().length, find.text('prima').evaluate().length), (0, 1));
  });
  testWidgets('Conferma also sends a text that was typed and not sent', (w) async {
    w.view.physicalSize = const Size(402, 874);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    app.reset();
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    scegliOccasione(const Rect.fromLTWH(100, 150, 120, 35));
    await w.pump();
    await w.pump(const Duration(milliseconds: 100));
    final menu = find.ancestor(of: find.text('OCCASIONE'), matching: find.byType(ClipRRect)).first;
    expect(w.getTopLeft(menu).dy, 193); // right under the button
    await w.pump(const Duration(seconds: 1));
    Color sfondo() => w.widget<Tondo>(find.descendant(of: find.byType(Invio), matching: find.byType(Tondo))).bg;
    expect(sfondo(), isNot(C.bordeaux));
    await w.enterText(find.byType(TextField), 'cena elegante');
    await w.pump(const Duration(seconds: 1));
    expect(sfondo(), C.bordeaux);
    await w.tap(find.text('Conferma'));
    await w.pump(const Duration(seconds: 1));
    await w.pump(const Duration(seconds: 1));
    expect(find.byType(ChatAI), findsOneWidget);
    expect(find.text('cena elegante'), findsOneWidget);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 5));
  });
  testWidgets('manual editing lists garments and the Nessuno option', (w) async {
    app.reset();
    await w.pumpWidget(MaterialApp(navigatorKey: nav, home: ModificaManuale(app.proposte().first)));
    await w.pump(const Duration(seconds: 2));
    expect(w.takeException(), isNull);
    expect(find.text('Nessuno'), findsWidgets);
    final voci = [for (final x in w.widgetList<Tap>(find.descendant(of: find.byType(PageView).first, matching: find.byType(Tap)))) x.label];
    expect([voci.first, voci.where((v) => v == 'Nessuno').length], ['Nessuno', 1]);
    await w.pumpWidget(const SizedBox());
    await w.pump(const Duration(seconds: 5));
  });
}

void _barra() => testWidgets('tab bar shows after leaving onboarding', (w) async {
      dettaglio = (_) => const SizedBox();
      apriProfilo = () {};
      app.avviato = false;
      await w.pumpWidget(const RelookApp());
      await w.pump(const Duration(seconds: 3));
      await w.pump(const Duration(seconds: 1));
      nav.currentState!.pushAndRemoveUntil(PageRouteBuilder(settings: const RouteSettings(name: 'bar'), pageBuilder: (_, _, _) => const SizedBox()), (_) => false);
      for (var i = 0; i < 8; i++) {
        await w.pump(const Duration(milliseconds: 300));
      }
      final h = w.view.physicalSize.height / w.view.devicePixelRatio;
      expect(w.getTopLeft(find.text('Guardaroba')).dy, lessThan(h));
      await w.pumpWidget(const SizedBox());
      await w.pump(const Duration(seconds: 5));
    });
