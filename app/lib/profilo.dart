import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'aggiungi.dart';
import 'crea.dart';
import 'data.dart';
import 'guardaroba.dart';
import 'ia.dart';
import 'icons.dart';
import 'js.dart';
import 'main.dart';
import 'onboarding.dart';
import 'ponte.dart';
import 'prova.dart';
import 'ui.dart';

class Profilo extends StatelessWidget {
  const Profilo({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        Widget voce(String a, String b, VoidCallback f) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Carta(pad: const EdgeInsets.fromLTRB(17, 13, 17, 13), onTap: f, child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: t(14, 700)), const SizedBox(height: 2), Text(b, style: t(12, 400, C.testo))])), const Icon(L.chevronRight, size: 17, color: C.testo)])));
        Widget pill(String x, bool on) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: on ? C.bordeaux : C.crema, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? C.bordeaux : C.bordo)), child: Text(x, style: t(11, 600, on ? C.crema : C.scuro)));
        final altre = [for (final c in app.case_) if (c.nome != app.casa) c.nome], qui = app.case_.where((c) => c.nome == app.casa).firstOrNull;
        final taglie = [for (final x in [app.taglieTop, app.tagliePant, app.taglieScarpe]) if (x.isNotEmpty) x.replaceAll(' · ', '/')];
        return Pagina(titolo: 'Il mio profilo', profilo: false, bar: false, children: [
          Center(child: Container(width: 82, height: 82, alignment: Alignment.center, decoration: const BoxDecoration(color: C.bordeaux, shape: BoxShape.circle, boxShadow: ombra), child: Text(app.nome.isEmpty ? 'R' : app.nome[0].toUpperCase(), style: t(32, 400, Colors.white)))),
          const SizedBox(height: 8),
          Text(app.nome.isEmpty ? 'Ospite' : app.nome, textAlign: TextAlign.center, style: t(20, 700)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Statistica('${app.posseduti.length}', 'capi', onTap: () => vaiTab(1))),
            const SizedBox(width: 8),
            Expanded(child: Statistica('${app.nIndossati}', 'outfit indossati ›', onTap: () => go(const OutfitIndossati(), bar: false))),
            const SizedBox(width: 8),
            Expanded(child: Statistica('${app.usatiPct}%', 'usati', onTap: () => go(const CapiFermi()))),
          ]),
          const SizedBox(height: 14),
          Carta(
            onTap: () => go(const Case_(), bar: false),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('CASA SELEZIONATA', style: t(10.5, 700).copyWith(letterSpacing: .7))),
                if (app.casaAuto) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: const Color(0xffd9d9d3), borderRadius: BorderRadius.circular(10)), child: Text('●  Attiva · GPS auto', style: t(10.5, 600, C.teal))),
              ]),
              const SizedBox(height: 9),
              Row(children: [
                Container(width: 36, height: 36, decoration: const BoxDecoration(color: Color(0xfff5ece1), shape: BoxShape.circle), child: const Icon(L.mapPin, size: 17, color: C.bordeaux)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text([app.casa.isEmpty ? 'Aggiungi la tua città' : app.casa, if (qui != null && qui.desc.isNotEmpty) qui.desc[0].toUpperCase() + qui.desc.substring(1)].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(14.5, 700)), Text([app.casa.isEmpty ? 'Per il meteo e gli outfit giusti' : '${app.inCasa(app.casa)} capi nell’armadio', if (altre.isNotEmpty) 'Altre: ${altre.join(', ')}'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(11.5, 400, C.testo))])),
                const Icon(L.chevronRight, size: 18, color: C.bordeaux),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          Carta(
            onTap: () => go(const Preferenze(), bar: false),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text('PREFERENZE ATTIVE', style: t(10.5, 700).copyWith(letterSpacing: .7))), Text('Modifica ›', style: t(11.5, 600, C.bordeaux))]),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 8, children: [for (final x in app.stili) pill(x, true), pill('Armocromia: ${app.stagione.isEmpty ? 'da scoprire' : app.stagione}', false), if (app.colori.isNotEmpty) pill(app.colori.join(' · '), false), if (taglie.isNotEmpty) pill('Taglie: ${taglie.join(' · ')}', false)]),
            ]),
          ),
          const SizedBox(height: 12),
          voce('Notifiche', ['Outfit ${app.notMattina ? app.oraMattina : 'spento'}', 'Cambio stagione ${app.notStagione ? 'attivo' : 'spento'}'].join(' · '), () => go(const Notifiche(), bar: false)),
          voce('Impostazioni e privacy', 'Dispositivi collegati · Guardaroba privato', () => go(const Privacy(), bar: false)),
          voce('Relook AI', 'Utilizzo e crediti rimasti oggi', () => go(const UsoIa(), bar: false)),
          voce('Dispositivi', app.dispositivi.isEmpty ? 'Aggiungi occhiali o specchio' : app.dispositivi.map((d) => d.nome).join(' · '), () => go(const Dispositivi(), bar: false)),
          voce('Salvati', 'Desideri e preferiti', () => go(const Salvati(), bar: false)),
          voce('Aiuto e supporto', 'Guide e domande frequenti', () => go(const Aiuto(), bar: false)),
          if (!standalone && !sim) voce('Installa Relook', 'Mettila nella schermata Home', installa),
          Btn('Esci dall’account', icon: L.logOut, tono: Tono.vuoto, onTap: () async {
            if (!await conferma('Uscire?', 'Il guardaroba resta salvato su questo dispositivo.', 'Esci')) return;
            scollega();
            app.act(() => app.avviato = false);
            nav.currentState!.pushAndRemoveUntil(PageRouteBuilder(settings: const RouteSettings(name: 'full'), pageBuilder: (_, _, _) => const Splash()), (_) => false);
          }),
        ]);
      });
}

Future<void> installa() async {
  final r = await js('install').catchError((_) => '');
  if (r.isNotEmpty) return;
  foglio((c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Installa Relook', textAlign: TextAlign.center, style: t(20, 700)),
        const SizedBox(height: 14),
        for (final (i, s) in (ios ? const ['Apri questa pagina in Safari.', 'Tocca il pulsante Condividi.', 'Scegli “Aggiungi alla schermata Home”.'] : const ['Apri il menu del browser.', 'Scegli “Installa app” o “Aggiungi a schermata Home”.', 'Conferma.']).indexed)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [Container(width: 28, height: 28, alignment: Alignment.center, decoration: const BoxDecoration(color: C.giallo, shape: BoxShape.circle), child: Text('${i + 1}', style: t(13, 700))), const SizedBox(width: 12), Expanded(child: Text(s, style: t(14)))])),
        const SizedBox(height: 6),
        Btn('Ho capito', onTap: () => Navigator.pop(c)),
      ]));
}

Future<bool> posizione() async {
  final r = await js('geo').catchError((_) => '');
  if (!r.contains(',')) {
    toast(r == 'denied' ? 'Permesso posizione negato' : 'Posizione non disponibile', icon: L.mapPin);
    return false;
  }
  final [la, lo] = [for (final x in r.split(',')) double.parse(x)];
  double d(Casa c) => (c.lat - la) * (c.lat - la) + (c.lon - lo) * (c.lon - lo);
  final v = app.case_.isEmpty ? null : app.case_.reduce((a, b) => d(a) < d(b) ? a : b);
  app.act(() {
    app.casaAuto = true;
    if (v != null && d(v) < .1) {
      app.casa = v.nome;
    } else {
      app.aggiungiCasa(Casa('Qui', 'posizione attuale', la, lo));
    }
  });
  app.aggiornaMeteo().ignore();
  return true;
}

Future<void> aggiungiCitta() async {
  final v = await chiedi('Aggiungi una posizione', 'Città', ok: 'Cerca', icon: L.search);
  if (v == null || v.isEmpty) return;
  try {
    final r = jsonDecode(await js('get', ['https://geocoding-api.open-meteo.com/v1/search?count=5&language=it&name=${Uri.encodeQueryComponent(v)}']))['results'] as List? ?? [];
    if (r.isEmpty) return toast('Città non trovata', icon: L.search);
    final voci = {for (final x in r) '${x['name']}, ${x['admin1'] ?? x['country'] ?? ''}': x};
    final k = await scegli('Quale?', voci.keys.toList());
    if (k == null) return;
    final x = voci[k];
    app.act(() {
      app.aggiungiCasa(Casa(x['name'], '${x['admin1'] ?? ''}', x['latitude'] * 1.0, x['longitude'] * 1.0));
      app.casaAuto = false;
    });
    app.aggiornaMeteo().ignore();
  } catch (_) {
    toast('Ricerca non disponibile: controlla la connessione', icon: L.triangleAlert);
  }
}

Future<void> _eliminaCasa(Casa c) async {
  final altre = [for (final x in app.case_) if (x.nome != c.nome) x.nome], n = app.inCasa(c.nome);
  final dove = altre.contains(app.casa) ? app.casa : altre.firstOrNull ?? '';
  if (!await conferma('Eliminare ${c.nome}?', n == 0 ? 'La casa non ha capi.' : dove.isEmpty ? 'I $n capi restano nel guardaroba, senza casa.' : '$n capi passano a $dove.', 'Elimina')) return;
  final u = app.act(() => app.eliminaCasa(c.nome, dove));
  app.aggiornaMeteo().ignore();
  toast('${c.nome} eliminata', undo: u);
}

class Case_ extends StatelessWidget {
  const Case_({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) => Pagina(
        titolo: 'Le mie case',
        bar: false,
        fondo: Column(children: [
          Text('Tocca una casa per renderla la posizione corrente (bordo scuro).', textAlign: TextAlign.center, style: t(11.5, 400, C.testo)),
          const SizedBox(height: 12),
          const Btn('Aggiungi una posizione', icon: L.plus, tono: Tono.chiaro, h: 40, fs: 13, onTap: aggiungiCitta),
          const SizedBox(height: 10),
          Btn('Fatto', onTap: indietro),
        ]),
        children: [
          Padding(padding: const EdgeInsets.only(bottom: 12), child: Carta(on: app.casaAuto, pad: const EdgeInsets.fromLTRB(19, 18, 14, 18), onTap: () => app.casaAuto ? app.act(() => app.casaAuto = false) : posizione(), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [const Icon(L.mapPin, size: 15, color: C.bordeaux), const SizedBox(width: 3), Text('Automatico', style: t(14, 700))]), const SizedBox(height: 5), Text('Rileva la tua posizione in tempo reale', style: t(12, 400, C.testo))])), Interruttore(app.casaAuto)]))),
          for (final c in app.case_)
            Padding(
              key: ValueKey(c.nome),
              padding: const EdgeInsets.only(bottom: 12),
              child: Carta(
                on: app.casa == c.nome,
                pad: const EdgeInsets.fromLTRB(19, 16, 10, 16),
                onTap: () {
                  app.act(() {
                    app.casa = c.nome;
                    app.casaAuto = false;
                  });
                  app.aggiornaMeteo().ignore();
                },
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.nome, style: t(14, 700)), const SizedBox(height: 5), Text(['${app.inCasa(c.nome)} capi', if (c.desc.isNotEmpty) c.desc].join(' · '), style: t(12, 400, C.testo))])),
                  Tap(label: 'Elimina ${c.nome}', onTap: () => _eliminaCasa(c), child: const Padding(padding: EdgeInsets.all(12), child: Icon(L.trash2, size: 18, color: C.bordeaux))),
                ]),
              ),
            ),
        ],
      ));
}

Widget scegliColori(List<String> sel, VoidCallback su) => LayoutBuilder(
      builder: (_, k) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in tinte.entries)
          SizedBox(
            width: (k.maxWidth - 24.5) / 4,
            child: SceltaCard(
              h: 88,
              label: e.key,
              on: sel.contains(e.key),
              onTap: () {
                sel.contains(e.key) ? sel.remove(e.key) : sel.add(e.key);
                su();
              },
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(width: 40, height: 40, decoration: BoxDecoration(color: Color(e.value.$1), shape: BoxShape.circle, border: Border.all(color: C.scuro.withValues(alpha: .15)))),
                const SizedBox(height: 7),
                Text(e.key, maxLines: 1, style: t(11.5, 500)),
              ]),
            ),
          ),
      ]),
    );

/// Shirt, trousers and shoe outlines from the Figma file (22×22).
class _IcoTaglia extends CustomPainter {
  final int i;
  const _IcoTaglia(this.i);
  @override
  void paint(Canvas c, Size s) {
    Path linee(List<double> p, {bool chiudi = true}) => Path()..addPolygon([for (var k = 0; k < p.length; k += 2) Offset(p[k], p[k + 1])], chiudi);
    final path = switch (i) {
      0 => Path()
        ..moveTo(7.79, 3.67)
        ..lineTo(2.75, 6.88)
        ..lineTo(4.58, 10.54)
        ..lineTo(6.88, 9.63)
        ..lineTo(6.88, 18.33)
        ..lineTo(15.13, 18.33)
        ..lineTo(15.13, 9.63)
        ..lineTo(17.42, 10.54)
        ..lineTo(19.25, 6.88)
        ..lineTo(14.21, 3.67)
        ..arcToPoint(const Offset(7.79, 3.67), radius: const Radius.circular(3.21))
        ..close(),
      1 => linee([6.42, 3.21, 15.58, 3.21, 16.96, 18.79, 12.37, 18.79, 11, 8.71, 9.62, 18.79, 5.04, 18.79])..addPath(linee([6.14, 6.42, 15.86, 6.42], chiudi: false), Offset.zero),
      _ => Path()
        ..moveTo(2.75, 7.33)
        ..lineTo(2.75, 15.58)
        ..lineTo(19.25, 15.58)
        ..lineTo(19.25, 13.75)
        ..cubicTo(19.25, 11.92, 17.42, 11.28, 14.67, 10.54)
        ..lineTo(10.54, 6.42)
        ..lineTo(8.25, 8.71)
        ..cubicTo(6.42, 8.71, 4.58, 8.25, 2.75, 7.33)
        ..close()
        ..moveTo(2.75, 13.29)
        ..lineTo(19.25, 13.29),
    };
    c.drawPath(path, Paint()..color = C.bordeaux..style = PaintingStyle.stroke..strokeWidth = 1.56..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_IcoTaglia o) => o.i != i;
}

/// Sizes are multi-choice and stored joined ("S · M"); the first one is the default for new garments.
Widget sceltaTaglie(VoidCallback su) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, (n, l, get, set)) in [
        ('Maglie e giacche', ['XXS', 'XS', 'S', 'M', 'L', 'XL', 'XXL', '3XL'], () => app.taglieTop, (String v) => app.taglieTop = v),
        ('Pantaloni', ['34', '36', '38', '40', '42', '44', '46', '48', '50', '52', '54'], () => app.tagliePant, (String v) => app.tagliePant = v),
        ('Scarpe', [for (var x = 34; x <= 47; x++) '$x'], () => app.taglieScarpe, (String v) => app.taglieScarpe = v),
      ].indexed) ...[
        Padding(padding: EdgeInsets.only(top: i == 0 ? 6 : 26, bottom: 11), child: Row(children: [CustomPaint(size: const Size(22, 22), painter: _IcoTaglia(i)), const SizedBox(width: 9), Text(n, style: t(15, 600))])),
        SizedBox(
          height: 44,
          child: LayoutBuilder(builder: (_, k) {
            final passo = (k.maxWidth + 13) / 5; // five per view, as in the design; the rest scrolls
            final primo = max(1, l.indexWhere((v) => get().split(' · ').contains(v)) - 2);
            return ListView.builder(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              controller: ScrollController(initialScrollOffset: min(primo, l.length - 5) * passo),
              itemExtent: passo,
              itemCount: l.length,
              itemBuilder: (_, j) => Padding(
                padding: const EdgeInsets.only(right: 13),
                child: Scelta(l[j], h: 44, on: get().split(' · ').contains(l[j]), onTap: () {
                  final ora = get().split(' · ');
                  set(l.where((x) => (x == l[j]) != ora.contains(x)).join(' · '));
                  su();
                }),
              ),
            );
          }),
        ),
      ],
    ]);

const _freddo = [('Ho sempre freddo', 'Aggiungiamo due strati'), ('Soffro un po’ il freddo', 'Aggiungiamo uno strato'), ('Nella media', 'Seguiamo il meteo'), ('Ho spesso caldo', 'Togliamo uno strato'), ('Ho sempre caldo', 'Scegliamo i capi più leggeri')];
Widget sliderFreddo(VoidCallback su) => Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(color: C.crema, borderRadius: BorderRadius.circular(22), border: Border.all(color: C.scuro.withValues(alpha: .22))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Icon(L.thermometer, size: 20, color: C.bordeaux), const SizedBox(width: 8), Text('Come senti il freddo?', style: t(15, 600))]),
        const SizedBox(height: 4),
        Text('A parità di gradi ti proponiamo più o meno strati.', style: t(12, 400, C.testo)),
        const SizedBox(height: 14),
        Center(child: Text(_freddo[app.freddo].$1, style: t(14, 600))),
        Center(child: Text(_freddo[app.freddo].$2, style: t(12, 400, C.testo))),
        const SizedBox(height: 6),
        Row(children: [
          const Icon(L.snowflake, size: 22, color: C.bordeaux),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(builder: (_, k) {
              final w = k.maxWidth - 30, passo = w / 4;
              void va(double x) {
                final v = ((x - 15) / passo).round().clamp(0, 4);
                if (v == app.freddo) return;
                app.freddo = v;
                su();
              }

              return Semantics(
                slider: true,
                label: 'Come senti il freddo',
                value: _freddo[app.freddo].$1,
                increasedValue: _freddo[min(app.freddo + 1, _freddo.length - 1)].$1,
                decreasedValue: _freddo[max(app.freddo - 1, 0)].$1,
                onIncrease: () => va(15 + (app.freddo + 1) * passo),
                onDecrease: () => va(15 + (app.freddo - 1) * passo),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => va(d.localPosition.dx),
                  onHorizontalDragUpdate: (d) => va(d.localPosition.dx),
                  child: SizedBox(
                    height: 44,
                    child: TweenAnimationBuilder(
                      tween: Tween<double>(end: app.freddo * 1.0),
                      duration: const Duration(milliseconds: 420),
                      curve: molla,
                      builder: (_, v, _) => Stack(alignment: Alignment.centerLeft, children: [
                        Positioned(left: 15, width: w, height: 6, child: DecoratedBox(decoration: BoxDecoration(color: C.scuro.withValues(alpha: .14), borderRadius: BorderRadius.circular(3)))),
                        Positioned(left: 15, width: max(0, v * passo), height: 6, child: DecoratedBox(decoration: BoxDecoration(color: C.bordeaux, borderRadius: BorderRadius.circular(3)))),
                        for (var i = 0; i < 5; i++) Positioned(left: 13 + i * passo, width: 4, height: 4, child: DecoratedBox(decoration: BoxDecoration(color: i <= v ? C.crema : C.scuro.withValues(alpha: .4), shape: BoxShape.circle))),
                        Positioned(left: v * passo, width: 30, height: 30, child: DecoratedBox(decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: C.bordeaux, width: 2), boxShadow: const [BoxShadow(color: Color(0x33450d1d), blurRadius: 6, offset: Offset(0, 2))]))),
                      ]),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(width: 8),
          const Icon(L.sun, size: 22, color: C.bordeaux),
        ]),
      ]),
    );

/// The pictures follow sex and age.
Widget scegliStili(List<String> sel, VoidCallback su) => LayoutBuilder(
      builder: (_, k) => Wrap(spacing: 10, runSpacing: 10, children: [
        for (final e in dresscode)
          SizedBox(
            width: (k.maxWidth - 10.5) / 2,
            child: SceltaCard(
              h: 252,
              label: e,
              pad: const EdgeInsets.fromLTRB(14, 16, 14, 14),
              on: sel.contains(e),
              onTap: () {
                sel.contains(e) ? sel.remove(e) : sel.add(e);
                su();
              },
              child: Column(children: [Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 280), child: OutfitView(key: ValueKey([for (final c in app.esempioStile(e)) c.id].join()), Outfit(id: 'stile', nome: e, occ: '', capi: const []), capi: app.esempioStile(e)))), const SizedBox(height: 10), Text(e, style: t(14, 600))]),
            ),
          ),
      ]),
    );

const _dettoStagione = {'Primavera': ('Caldi e luminosi', L.clover), 'Estate': ('Freddi e delicati', L.sun), 'Autunno': ('Caldi e profondi', L.leaf), 'Inverno': ('Freddi e intensi', L.snowflake)};
Widget scegliStagione(String? sel, ValueChanged<String> su) => Column(children: [
      for (final (i, e) in palette.entries.indexed)
        In(
          i: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SceltaCard(
              label: e.key,
              pad: const EdgeInsets.fromLTRB(18, 14, 18, 12),
              on: sel == e.key,
              onTap: () => su(e.key),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.key, style: t(15, 600)),
                    Text(_dettoStagione[e.key]!.$1, style: t(11, 400, C.testo)),
                    const SizedBox(height: 7),
                    Row(children: [for (final c in e.value.take(4)) Container(width: 22, height: 22, margin: const EdgeInsets.only(right: 8), decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle))]),
                  ]),
                ),
                AnimatedPadding(duration: const Duration(milliseconds: 240), padding: EdgeInsets.only(top: sel == e.key ? 26 : 0), child: Icon(_dettoStagione[e.key]!.$2, size: 22, color: C.bordeaux)),
              ]),
            ),
          ),
        ),
    ]);

Widget sceltaSesso(VoidCallback su) => Row(children: [
      for (final (i, v) in const ['Donna', 'Uomo', 'Altro'].indexed) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(child: Scelta(v, h: 44, on: app.sesso == v, onTap: () {
          app.cambiaSesso(app.sesso == v ? '' : v);
          su();
        })),
      ],
    ]);

const _posti = [('Università', 'Università', L.graduationCap), ('Ufficio', 'Ufficio', L.briefcase), ('Serata', 'Serata', L.moon), ('Sport', 'Sport', L.dumbbell), ('Aperitivo', 'Aperitivo', L.martini), ('Viaggi', 'Viaggio', L.luggage), ('Cerimonie', 'Cerimonia', L.sparkles), ('Casa', 'Casa', L.house)];
Widget sceltaPosti(VoidCallback su) => LayoutBuilder(
      builder: (_, k) => Wrap(spacing: 10, runSpacing: 12, children: [
        for (final (i, (n, id, ic)) in _posti.indexed)
          SizedBox(width: (k.maxWidth - 10.5) / 2, child: In(i: i, child: Scelta(n, icon: ic, on: app.posti.contains(id), onTap: () {
            app.posti.contains(id) ? app.posti.remove(id) : app.posti.add(id);
            su();
          }))),
      ]),
    );

Widget sceltaEta(VoidCallback su) => LayoutBuilder(
      builder: (_, k) => Wrap(spacing: 10, runSpacing: 10, children: [
        for (final v in fasceEta)
          SizedBox(width: (k.maxWidth - 20.5) / 3, child: Scelta(v, h: 44, on: app.eta == v, onTap: () {
            app.eta = app.eta == v ? '' : v;
            su();
          })),
      ]),
    );

class OutfitIndossati extends StatelessWidget {
  const OutfitIndossati({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        Widget carta(String g, String nome, Widget img, VoidCallback f) => Carta(pad: const EdgeInsets.all(10), onTap: f, child: Column(children: [SizedBox(height: 160, child: img), const SizedBox(height: 8), Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(13, 600)), Text(_giorno(g), style: t(11.5, 400, C.testo))]));
        final l = [
          for (final (g, o) in app.indossati) (g, '$g${o.id}', carta(g, o.nome, OutfitView(o), () => go(DettaglioOutfit(o.id)))),
          for (final (g, c) in app.giorniPassati) (g, 'p$g', carta(g, c.length == 1 ? c.first.nome : '${c.length} capi', _Mosaico(c), () => _passato(g, c))),
        ];
        final ord = [for (final (i, x) in l.indexed) (i, x)]..sort((a, b) => a.$2.$1 == b.$2.$1 ? a.$1 - b.$1 : b.$2.$1.compareTo(a.$2.$1));
        return Pagina(titolo: 'Outfit indossati', bar: false, fondo: Btn('Aggiungi capi indossati', icon: L.calendar, onTap: () => go(const AggiungiPassato(), bar: false)), children: [
          if (l.isEmpty) vuoto('Ancora nessun outfit', 'Tocca “Indosso questo!” nella pagina Oggi, o aggiungi i capi dei giorni passati.', 'Vai a Oggi', () => vaiTab(0)),
          griglia([for (final (i, (_, x)) in ord.indexed) In(key: ValueKey(x.$2), i: i % 8, child: x.$3)]),
        ]);
      });
}

/// Garments of a day side by side: they need not make a full outfit.
class _Mosaico extends StatelessWidget {
  final List<Capo> l;
  const _Mosaico(this.l);
  @override
  Widget build(BuildContext context) {
    if (l.length == 1) return Padding(padding: const EdgeInsets.all(14), child: CapoImg(l.first));
    final v = l.take(l.length > 4 ? 3 : 4).toList();
    return GridView.count(crossAxisCount: 2, childAspectRatio: .95, mainAxisSpacing: 4, crossAxisSpacing: 4, padding: EdgeInsets.zero, physics: const NeverScrollableScrollPhysics(), children: [
      for (final c in v) CapoImg(c),
      if (l.length > 4) Center(child: Text('+${l.length - 3}', style: t(18, 700))),
    ]);
  }
}

void _passato(String g, List<Capo> l) => foglio((c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Capi indossati · ${_esteso(g)}', textAlign: TextAlign.center, style: t(20, 700)),
      const SizedBox(height: 12),
      Flexible(
        child: SingleChildScrollView(
          child: Column(children: [
            for (final x in l)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Carta(pad: const EdgeInsets.all(8), onTap: () {
                Navigator.pop(c);
                go(DettaglioCapo(x), bar: false);
              }, child: Row(children: [SizedBox(width: 44, height: 50, child: CapoImg(x)), const SizedBox(width: 12), Expanded(child: Text(x.nome, style: t(14, 600))), const Icon(L.chevronRight, size: 18, color: C.bordeaux)]))),
          ]),
        ),
      ),
      const SizedBox(height: 4),
      Btn('Togli questo giorno', icon: L.trash2, tono: Tono.chiaro, onTap: () {
        Navigator.pop(c);
        toast('Tolti i capi registrati: ${_esteso(g)}', undo: app.act(() => app.togliPassato(g)));
      }),
      const SizedBox(height: 10),
      Btn('Chiudi', tono: Tono.vuoto, onTap: () => Navigator.pop(c)),
    ]));

const _mesi = ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'];
String _iso(DateTime d) => d.toIso8601String().substring(0, 10);
String _esteso(String g) => '${DateTime.parse(g).day} ${_mesi[DateTime.parse(g).month - 1]}${DateTime.parse(g).year == DateTime.now().year ? '' : ' ${DateTime.parse(g).year}'}';

String _giorno(String g) {
  final n = DateTime.now(), d = DateTime.parse(g), k = DateTime(n.year, n.month, n.day).difference(d).inHours ~/ 23;
  return k == 0 ? 'Oggi' : k == 1 ? 'Ieri' : '${d.day}/${d.month}/${d.year}';
}

/// Garments worn on a past day and never confirmed in Oggi.
class AggiungiPassato extends StatefulWidget {
  const AggiungiPassato({super.key});
  @override
  State<AggiungiPassato> createState() => _AggiungiPassatoState();
}

class _AggiungiPassatoState extends State<AggiungiPassato> {
  final sel = <String>{};
  final q = TextEditingController();
  String g = _iso(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day - 1, 12));

  @override
  Widget build(BuildContext context) {
    final gia = app.usatiIl(g), l = [for (final c in q.text.trim().isEmpty ? app.attivi : app.cerca(q.text)) if (!gia.contains(c.id)) c];
    return Pagina(
      titolo: 'Aggiungi capi indossati',
      bar: false,
      fondo: Btn(sel.isEmpty ? 'Conferma' : 'Conferma (${sel.length})', onTap: sel.isEmpty ? null : () {
        final n = sel.length, nome = app.capo(sel.first)?.nome, u = app.act(() => app.registraPassato(g, sel));
        indietro();
        toast(n == 1 ? '“$nome” registrato: ${_esteso(g)}' : '$n capi registrati: ${_esteso(g)}', undo: u);
      }),
      children: [
        riga(L.calendar, 'Giorno', _giorno(g) == 'Ieri' ? 'Ieri, ${_esteso(g)}' : _esteso(g), () async {
          final v = await _scegliGiorno(g);
          if (v != null) setState(() => sel.removeAll(app.usatiIl(g = v)));
        }),
        campoCerca(q, () => setState(() {})),
        const SizedBox(height: 10),
        Text(gia.isEmpty ? 'Tocca i capi che hai indossato quel giorno.' : 'Tocca i capi che hai indossato. Quelli già registrati quel giorno non compaiono.', style: t(12, 400, C.testo)),
        const SizedBox(height: 12),
        if (l.isEmpty) nessuno else GrigliaCapi(l, sel: sel, onTap: (c) => setState(() => sel.contains(c.id) ? sel.remove(c.id) : sel.add(c.id))),
      ],
    );
  }
}

/// Month calendar, Monday first, up to yesterday.
Future<String?> _scegliGiorno(String ora) {
  final n = DateTime.now(), oggi = DateTime(n.year, n.month, n.day);
  var m = DateTime(DateTime.parse(ora).year, DateTime.parse(ora).month);
  return foglio<String>((c) => StatefulBuilder(builder: (_, su) {
        final vuoti = m.weekday - 1, giorni = DateTime(m.year, m.month + 1, 0).day, dopo = DateTime(m.year, m.month + 1).isBefore(oggi);
        Widget cella(int i) {
          final d = i - vuoti + 1;
          if (d < 1 || d > giorni) return const SizedBox(height: 44);
          final x = DateTime(m.year, m.month, d), ok = x.isBefore(oggi), on = _iso(x) == ora;
          final testo = Container(height: 44, alignment: Alignment.center, child: Container(width: 38, height: 38, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: on ? C.bordeaux : null), child: Text('$d', style: t(14, on ? 700 : 500, on ? Colors.white : ok ? C.bordeaux : C.bordo))));
          return ok ? Tap(label: '$d ${_mesi[m.month - 1]}', onTap: () => Navigator.pop(c, _iso(x)), child: testo) : testo;
        }

        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Tondo(L.chevronLeft, label: 'Mese precedente', s: 44, onTap: () => su(() => m = DateTime(m.year, m.month - 1))),
            Expanded(child: Text('${_mesi[m.month - 1]} ${m.year}', textAlign: TextAlign.center, style: t(17, 700))),
            Opacity(opacity: dopo ? 1 : .35, child: Tondo(L.chevronRight, label: 'Mese successivo', s: 44, onTap: dopo ? () => su(() => m = DateTime(m.year, m.month + 1)) : null)),
          ]),
          const SizedBox(height: 12),
          Row(children: [for (final x in const ['L', 'M', 'M', 'G', 'V', 'S', 'D']) Expanded(child: Text(x, textAlign: TextAlign.center, style: t(12, 600, C.testo)))]),
          for (var r = 0; r * 7 < vuoti + giorni; r++) Row(children: [for (var k = 0; k < 7; k++) Expanded(child: cella(r * 7 + k))]),
          const SizedBox(height: 10),
          Btn('Annulla', tono: Tono.vuoto, onTap: () => Navigator.pop(c)),
        ]);
      }));
}

class Preferenze extends StatefulWidget {
  const Preferenze({super.key});
  @override
  State<Preferenze> createState() => _PreferenzeState();
}

class _PreferenzeState extends State<Preferenze> {
  void _s() => setState(() {});
  final prima = app.occasioneMia;
  @override
  Widget build(BuildContext context) => Pagina(
        titolo: 'Preferenze di stile',
        bar: false,
        fondo: Btn('Salva preferenze', icon: L.check, onTap: () {
          if (app.occasioneMia != prima) app.occ = app.occasioneMia; // Oggi follows a new main place
          app.save();
          indietro();
          toast('Preferenze salvate');
        }),
        children: [
          etichetta('SESSO'),
          sceltaSesso(_s),
          etichetta('ETÀ'),
          sceltaEta(_s),
          etichetta('DOVE VAI DI SOLITO'),
          sceltaPosti(_s),
          etichetta('STILE'),
          scegliStili(app.stili, _s),
          etichetta('COLORI AMATI'),
          scegliColori(app.colori, _s),
          etichetta('TAGLIE'),
          sceltaTaglie(_s),
          const SizedBox(height: 10),
          etichetta('ARMOCROMIA'),
          riga(L.palette, app.stagione.isEmpty ? 'Da scoprire' : app.stagione, 'La tua stagione', () => go(const Armocromia(), bar: false).then((_) => mounted ? setState(() {}) : null)),
          const SizedBox(height: 6),
          sliderFreddo(_s),
        ],
      );
}

class Armocromia extends StatefulWidget {
  const Armocromia({super.key});
  @override
  State<Armocromia> createState() => _ArmocromiaState();
}

class _ArmocromiaState extends State<Armocromia> {
  String s = app.stagione;
  @override
  Widget build(BuildContext context) => Pagina(
        titolo: 'La mia armocromia',
        bar: false,
        fondo: Column(children: [
          Btn('Salva stagione', icon: L.check, onTap: s.isEmpty ? null : () {
            app.act(() => app.stagione = s);
            indietro();
            toast('Stagione salvata: $s');
          }),
          const SizedBox(height: 10),
          Btn('Non la so · scoprila con una foto', icon: L.camera, tono: Tono.chiaro, fs: 13, onTap: () => go<String>(const ScopriStagione(), bar: false).then((v) => v != null && mounted ? setState(() => s = v) : null)),
        ]),
        children: [
          scegliStagione(s, (v) => setState(() => s = v)),
        ],
      );
}

class ScopriStagione extends StatelessWidget {
  const ScopriStagione({super.key});
  @override
  Widget build(BuildContext context) => PaginaCamera(
        'Scopri la tua stagione',
        'Viso nell’ovale, luce naturale, senza trucco. La foto non viene salvata.',
        frontale: true,
        ovale: true,
        onFoto: (s) async {
          final ai = Ia.attiva && await conferma('Analisi con l’AI', 'L’AI guarda insieme pelle, occhi e capelli. La foto del viso viene inviata al servizio AI e Relook non la salva. Senza AI uso solo il tono della pelle, sul dispositivo.', 'Usa l’AI', no: 'Senza AI');
          final v = await go<String>(SeiStagione(_stagione(s, ai)), bar: false);
          if (v != null) nav.currentState!.pop(v);
        },
      );
}

typedef Stagione = ({String stagione, String motivo, List<String> si, List<String> no, String hex});

/// Asks the AI when allowed; without it, or if it does not answer, the skin tone measured on the device decides. Null = no face.
Future<Stagione?> _stagione(String img, bool ai) async {
  final a = ai ? armocromiaDa(await Ia.armocromia(img, tinte.keys), tinte.keys) : null;
  final r = await js('skin', [img]).catchError((_) => ''), p = r.isEmpty ? null : jsonDecode(r) as Map;
  if (a != null) return (stagione: a.stagione, motivo: a.motivo, si: a.si, no: a.no, hex: '${p?['hex'] ?? ''}');
  return p == null ? null : (stagione: '${p['stagione']}', motivo: '', si: const <String>[], no: const <String>[], hex: '${p['hex']}');
}

class SeiStagione extends StatelessWidget {
  final Future<Stagione?> f;
  const SeiStagione(this.f, {super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: f,
        builder: (_, k) {
          final r = k.data, fine = k.connectionState == ConnectionState.done;
          Widget cerchi(List<(String, int)> l, double d) => Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 14, children: [
                for (final (i, (n, c)) in l.indexed)
                  In(i: i + 2, da: .2, child: SizedBox(width: 78, child: Column(children: [
                    Container(width: d, height: d, decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: C.scuro.withValues(alpha: .12)), boxShadow: ombra)),
                    if (n.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(n, textAlign: TextAlign.center, style: t(12, 500))),
                  ]))),
              ]);
          return Pagina(
            titolo: !fine ? 'Guardo i tuoi colori…' : r == null ? 'Non vedo bene il viso' : 'Sei ${r.stagione}',
            sotto: !fine ? 'Pelle, occhi, capelli e contrasto' : r == null ? 'Riprova con più luce, il viso dentro l’ovale.' : r.motivo.isEmpty ? 'Stima dal tono della pelle con questa luce. Questi colori ti illuminano.' : '${r.motivo} È un’indicazione: la luce della foto conta.',
            bar: false,
            fondo: !fine ? null : Column(children: [
              if (r != null) ...[Btn('Usa ${r.stagione}', icon: L.check, onTap: () => nav.currentState!.pop(r.stagione)), const SizedBox(height: 10)],
              Btn('Rifai la foto', tono: Tono.vuoto, onTap: indietro),
            ]),
            children: [
              if (!fine) const Padding(padding: EdgeInsets.only(top: 90), child: Center(child: CircularProgressIndicator(color: C.bordeaux))),
              if (r != null) ...[
                if (r.hex.isNotEmpty) Center(child: Container(width: 76, height: 76, decoration: BoxDecoration(color: Color(int.parse('ff${r.hex}', radix: 16)), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 5), boxShadow: ombra))),
                const SizedBox(height: 22),
                cerchi(r.si.length < 3 ? [for (final c in palette[r.stagione]!) ('', c)] : [for (final n in r.si) (n, tinte[n]!.$1)], 60),
                if (r.no.isNotEmpty) ...[const SizedBox(height: 24), Text('Meglio lontano dal viso', textAlign: TextAlign.center, style: t(14, 700)), const SizedBox(height: 12), cerchi([for (final n in r.no) (n, tinte[n]!.$1)], 40)],
              ],
            ],
          );
        },
      );
}

class Dispositivi extends StatelessWidget {
  const Dispositivi({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([app, collegato, idCollegato]), builder: (_, _) {
        final p = app.confermato ?? app.proposte().firstOrNull;
        Widget d(Dispositivo x) {
          final on = collegato.value == x.tipo && idCollegato.value == x.id;
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Carta(pad: const EdgeInsets.all(18), child: Column(children: [
              Row(children: [
                Icon(iconaDispositivo(x.tipo), size: 36, color: C.bordeaux),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(x.nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: t(17, 700)), Text(tipiDispositivo[x.tipo]!.$2, style: t(13, 400, C.testo))])),
                const SizedBox(width: 8),
                Tondo(L.trash2, label: 'Rimuovi ${x.nome}', s: 40, onTap: () async {
                  if (!await conferma('Rimuovere il dispositivo?', '“${x.nome}” non comparirà più nella prova virtuale. Puoi aggiungerlo di nuovo quando vuoi.', 'Rimuovi')) return;
                  if (collegato.value == x.tipo && idCollegato.value == x.id) scollega();
                  toast('“${x.nome}” rimosso', undo: app.act(() => app.dispositivi.removeWhere((y) => y.id == x.id)), icon: L.trash2);
                }),
              ]),
              const SizedBox(height: 14),
              Btn(on ? 'Collegato · Scollega' : 'Collega', tono: on ? Tono.verde : Tono.pieno, onTap: on ? scollega : !sim ? () => toast('Si prova nel simulatore 3D, aprendo Relook da computer', icon: L.info) : p == null ? null : () => go(Connessione(x.tipo, p, id: x.id), bar: false)),
            ])),
          );
        }

        return Pagina(
          titolo: 'Dispositivi',
          bar: false,
          fondo: Btn('Aggiungi dispositivo', icon: L.plus, tono: app.dispositivi.isEmpty ? Tono.pieno : Tono.chiaro, onTap: aggiungiDispositivo),
          children: [
            if (app.dispositivi.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(30, 60, 30, 0), child: Text('Non hai dispositivi. Aggiungi occhiali o specchio per provare i look addosso.', textAlign: TextAlign.center, style: t(14, 400, C.testo))),
            for (final x in app.dispositivi) d(x),
          ],
        );
      });
}

const _avvisi = [
  ('7:30', 'Outfit del mattino', '', 'oggi'),
  ('9:15', 'Relook', 'È arrivata l’ora del cambio stagione!', 'stagione'),
  ('13:05', 'Relook', '', 'fermi'),
  ('18:30', 'Relook', '', 'lavare'),
];
String _testo(String w) => switch (w) {
      'oggi' => '${app.meteo.breve}: il tuo look è pronto.',
      'fermi' => app.fermi.isEmpty ? 'Stai usando tutti i tuoi capi.' : '${app.fermi.first.nome} aspetta da ${app.fermi.first.fermoTxt}.',
      'lavare' => 'Hai ${app.daLavare.length} capi da lavare.',
      _ => 'È arrivata l’ora del cambio stagione!',
    };

/// Opened by the bell: every notice leads to its own section.
class CentroNotifiche extends StatefulWidget {
  const CentroNotifiche({super.key});
  @override
  State<CentroNotifiche> createState() => _CentroNotificheState();
}

class _CentroNotificheState extends State<CentroNotifiche> {
  final _nuove = {...app.nuove}; // still marked as new while the page is open
  void _segnaViste() {
    app.viste = [for (final n in app.notifiche) n.chiave];
    app.save();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _segnaViste());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        final l = app.notifiche;
        return Pagina(titolo: 'Notifiche', bar: false, children: [
          if (l.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 40), child: Text('Nessuna notifica: è tutto a posto.', textAlign: TextAlign.center, style: t(14, 400, C.testo))),
          for (final n in l)
            riga(
              switch (n.tipo) { 'oggi' => L.shirt, 'lavare' => L.washingMachine, 'stagione' => L.leaf, _ => L.recycle },
              n.titolo,
              n.testo,
              () {
                setState(() => _nuove.remove(n.chiave));
                if (n.tipo == 'oggi') return vaiTab(0);
                final p = switch (n.tipo) { 'lavare' => go(const DaLavare()), 'stagione' => go(const CambioStagione(), bar: false), _ => go(const CapiFermi()) };
                p.then((_) {
                  if (mounted) _segnaViste();
                });
              },
              coda: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_nuove.contains(n.chiave)) Container(width: 8, height: 8, margin: const EdgeInsets.only(right: 8), decoration: const BoxDecoration(color: C.bordeaux, shape: BoxShape.circle)),
                const Icon(L.chevronRight, size: 18, color: C.bordeaux),
              ]),
            ),
          const SizedBox(height: 8),
          Btn('Impostazioni notifiche', icon: L.settings, tono: Tono.chiaro, onTap: () => go(const Notifiche(), bar: false)),
        ]);
      });
}

class Notifiche extends StatelessWidget {
  const Notifiche({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        Widget sw(String a, String b, bool v, ValueChanged<bool> f) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Carta(pad: const EdgeInsets.fromLTRB(16, 8, 10, 8), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: t(14, 600)), Text(b, style: t(12, 400, C.testo))])), Switch(value: v, activeThumbColor: Colors.white, activeTrackColor: C.bordeaux, onChanged: (x) async {
              if (x) await js('notifyAsk').catchError((_) => '');
              app.act(() => f(x));
            })])));
        return Pagina(titolo: 'Notifiche', bar: false, children: [
          sw('Outfit del mattino', 'Alle ${app.oraMattina}', app.notMattina, (v) => app.notMattina = v),
          sw('Cambio di stagione', 'Quando cambia il tempo', app.notStagione, (v) => app.notStagione = v),
          sw('Capi da lavare e fermi', 'Un promemoria ogni tanto', app.notLavare, (v) => app.notLavare = v),
          etichetta('SIMULA NOTIFICHE · SOLO PROTOTIPO'),
          for (final (h, a, _, w) in _avvisi)
            riga(L.bell, '$h · $a', _testo(w), () async {
              await js('notifyAsk').catchError((_) => '');
              final r = await js('notify', [a, _testo(w), w]).catchError((_) => 'no');
              if (r == 'no') toast('Consenti le notifiche dal browser (su iPhone: prima installa l’app)', icon: L.bell);
            }),
          Text('Senza un server, Relook non può inviare notifiche quando è chiusa.', textAlign: TextAlign.center, style: t(12, 400, C.testo)),
        ]);
      });
}

class Privacy extends StatelessWidget {
  const Privacy({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) => Pagina(titolo: 'Impostazioni e privacy', bar: false, children: [
        Carta(child: Text('Guardaroba e preferenze restano su questo dispositivo, e le foto sono salvate solo qui. Le foto dello Shopping arrivano dai siti dei negozi. Escono solo: coordinate della casa verso Open-Meteo per il meteo e, quando scrivi a Relook AI, la richiesta con i nomi dei capi e la fascia d’età, se l’hai indicata. Quando scansioni un capo, la foto intera, sfondo compreso, va al servizio di Relook su Cloudflare per riconoscerlo e ritagliarlo: se lo spegni qui sotto, il riconoscimento resta nel browser. La foto del viso per l’armocromia va all’AI solo se dici di sì.', style: t(13.5))),
        const SizedBox(height: 14),
        riga(L.sparkles, 'Relook AI', Ia.attiva ? 'Accesa' : 'Spenta: Relook usa le regole sul dispositivo', () => app.act(() => Ia.set(!Ia.attiva, Ia.foto)), coda: Spunta(Ia.attiva)),
        if (Ia.attiva) riga(L.camera, 'Foto dei capi all’AI', Ia.foto ? 'Riconosciute e ritagliate dal servizio' : 'Restano su questo dispositivo', () => app.act(() => Ia.set(true, !Ia.foto)), coda: Spunta(Ia.foto)),
        riga(L.userRound, 'Il mio nome', app.nome, () async {
          final v = await chiedi('Il tuo nome', 'Nome', iniziale: app.nome);
          if (v != null) app.act(() => app.nome = v);
        }),
        if (app.esempio) riga(L.archive, 'Togli i capi di esempio', 'Tieni solo quelli che hai aggiunto tu', () async {
          if (await conferma('Togliere i capi di esempio?', 'Restano solo i capi aggiunti da te.', 'Togli')) toast('Capi di esempio tolti', undo: app.act(app.togliEsempio));
        }),
        if (!app.esempio) riga(L.archive, 'Carica i capi di esempio', 'Si aggiungono ai tuoi, puoi toglierli quando vuoi', () => toast('Capi di esempio aggiunti', undo: app.act(app.caricaEsempio))),
        riga(L.rotateCcw, 'Riparti da zero', 'Cancella tutto da questo dispositivo', () async {
          if (!await conferma('Ripartire da zero?', 'Cancello capi, foto, outfit e preferenze da questo dispositivo. Non si può annullare.', 'Cancella tutto')) return;
          await js('wipe').catchError((_) => '');
          foto.clear();
          Ia.set(false, false);
          app.reset();
          app.save();
          nav.currentState!.pushAndRemoveUntil(PageRouteBuilder(settings: const RouteSettings(name: 'full'), pageBuilder: (_, _, _) => const Splash()), (_) => false);
        }),
      ]));
}

class Aiuto extends StatefulWidget {
  const Aiuto({super.key});
  @override
  State<Aiuto> createState() => _AiutoState();
}

class _AiutoState extends State<Aiuto> {
  int a = -1;
  static const faq = [
    ('Come fotografo bene un capo?', 'Stendilo su uno sfondo uniforme e chiaro, con luce naturale, e inquadralo tutto.'),
    ('Come nascono gli outfit?', 'Da occasione, dresscode, meteo, colori amati e da quanto tempo non usi un capo. I capi da lavare sono esclusi.'),
    ('Dove finiscono le mie foto?', 'Sono salvate solo nel browser di questo dispositivo. Per riconoscere e ritagliare un capo la foto intera passa dal servizio AI di Relook, che non la salva: puoi spegnerlo in Impostazioni e privacy. Se cancelli i dati del sito, si perdono.'),
    ('Come provo gli occhiali e lo Smart Mirror?', 'Apri Relook da computer: trovi un iPhone e una stanza 3D con visore e specchio.'),
    ('Come la metto nella schermata Home?', 'Profilo › Installa Relook.'),
  ];
  @override
  Widget build(BuildContext context) => Pagina(titolo: 'Aiuto e supporto', bar: false, children: [
        for (final (i, f) in faq.indexed)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: Carta(onTap: () => setState(() => a = a == i ? -1 : i), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(f.$1, style: t(14.5, 600)), AnimatedSize(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic, alignment: Alignment.topCenter, child: a == i ? Padding(padding: const EdgeInsets.only(top: 8), child: Text(f.$2, style: t(13, 400, C.testo))) : const SizedBox(width: double.infinity))]))),
      ]);
}
