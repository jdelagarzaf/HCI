import 'dart:math';
import 'package:flutter/material.dart';
import 'aggiungi.dart';
import 'crea.dart';
import 'data.dart';
import 'icons.dart';
import 'js.dart';
import 'meteo.dart';
import 'ponte.dart';
import 'profilo.dart';
import 'prova.dart';
import 'ui.dart';

class Oggi extends StatefulWidget {
  const Oggi({super.key});
  @override
  State<Oggi> createState() => _OggiState();
}

class _OggiState extends State<Oggi> {
  final pc = PageController();
  String _k = '';
  Set<String> _conf = {}; // looks confirmed today
  String? _id; // look on screen
  int i = 0;
  @override
  void dispose() {
    pc.dispose();
    super.dispose();
  }

  void _vai(int d, int n) => pc.animateToPage((i + d + n) % n, duration: const Duration(milliseconds: 620), curve: mollaDolce);

  @override
  Widget build(BuildContext context) => Pagina(
        logo: true,
        body: ListenableBuilder(
          listenable: app,
          builder: (c, _) {
            final mq = MediaQuery.of(c), l = app.proposte();
            final k = '${app.occ}/${app.dress}/${app.gusti}';
            // A look confirmed anywhere (here, glasses, mirror) comes on screen; otherwise stay on the same look even if the list was reordered.
            final conf = app.confermato?.id, oggi = {for (final o in app.diOggi) o.id}, nuovo = k != _k || (conf != null && !_conf.contains(conf));
            final q = l.indexWhere((o) => o.id == (nuovo ? conf : _id)), n = q >= 0 ? q : nuovo || i >= l.length ? 0 : i;
            if (nuovo || n != i) WidgetsBinding.instance.addPostFrameCallback((_) => pc.hasClients ? pc.jumpToPage(i) : null);
            _k = k;
            _conf = oggi;
            i = n;
            if (l.isEmpty) {
              return Center(child: Padding(padding: const EdgeInsets.all(40), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('${app.posseduti.isEmpty ? 'Il tuo guardaroba è vuoto. ' : ''}Per proporti un outfit servono almeno un sopra e un sotto puliti${app.uomo ? '' : ', oppure un vestito'}.', textAlign: TextAlign.center, style: t(15, 500, C.testo)), const SizedBox(height: 16), Btn('Aggiungi un capo', icon: L.camera, onTap: () => go(const Aggiungi(), bar: false))])));
            }
            final o = l[i], ok = oggi.contains(o.id);
            _id = o.id;
            mostra(o);
            final pref = app.look(o.id)?.pref ?? false;
            return Column(children: [
              Padding(padding: const EdgeInsets.fromLTRB(28, 12, 12, 0), child: In(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Expanded(child: _Saluto()), SizedBox(width: 146, height: 134, child: Tap(label: 'Meteo', onTap: () => app.case_.isEmpty ? aggiungiCitta() : go(const PaginaMeteo(), bar: false), child: MeteoView(app.meteo)))]))),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, b) => Stack(alignment: Alignment.center, children: [
                    CustomPaint(size: Size(min(261, b.maxHeight * .7), b.maxHeight), painter: const BlobPainter()),
                    PageView.builder(
                      key: ValueKey(k),
                      controller: pc,
                      itemCount: l.length,
                      onPageChanged: (v) => setState(() => _id = l[i = v].id),
                      itemBuilder: (_, n) => AnimatedBuilder(
                        animation: pc,
                        builder: (_, w) {
                          final d = (pc.positions.length == 1 && pc.position.hasContentDimensions ? pc.page! : i.toDouble()) - n;
                          return Opacity(opacity: (1 - d.abs() * .9).clamp(0, 1), child: Transform(alignment: Alignment.center, transform: Matrix4.identity()..setEntry(3, 2, .0012)..rotateY(d * .55)..translateByDouble(d * 60, 0, 0, 1)..scaleByDouble(1 - d.abs() * .14, 1 - d.abs() * .14, 1, 1), child: w));
                        },
                        child: Tap(scala: .97, label: l[n].nome, onTap: () => go(Composto(l[n])), child: Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 54), child: Hero(tag: 'o${l[n].id}', child: OutfitView(l[n])))),
                      ),
                    ),
                    if (l.length > 1) ...[
                      Positioned(left: 24, child: _freccia(L.chevronLeft, 'Outfit precedente', () => _vai(-1, l.length))),
                      Positioned(right: 24, child: _freccia(L.chevronRight, 'Outfit successivo', () => _vai(1, l.length))),
                    ],
                  ]),
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var n = 0; n < l.length; n++) AnimatedContainer(duration: const Duration(milliseconds: 380), curve: molla, width: n == i ? 20 : 9, height: 9, margin: const EdgeInsets.all(4), decoration: BoxDecoration(color: n == i ? C.bordeaux : C.bg, borderRadius: BorderRadius.circular(5), border: Border.all(color: C.bordeaux, width: 1.5)))]),
              Padding(
                padding: EdgeInsets.fromLTRB(27, 8, 27, 80 + mq.padding.bottom),
                child: Column(children: [
                  Row(children: [
                    Expanded(child: Btn('Modifica', icon: L.penLine, tono: Tono.chiaro, h: 48, onTap: () => go(ModificaManuale(o), bar: false))),
                    const SizedBox(width: 8),
                    Expanded(child: Btn('Prova', icon: L.scanFace, tono: Tono.chiaro, h: 48, onTap: () => provaVirtuale(o))),
                    const SizedBox(width: 8),
                    Tondo(L.heart, label: 'Preferito', bg: pref ? C.bordeaux : C.crema, fg: pref ? Colors.white : C.bordeaux, onTap: () => preferito(o)),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: Btn(ok ? 'Confermato · Annulla' : 'Indosso questo!', icon: L.check, tono: ok ? Tono.verde : Tono.pieno, h: 49, onTap: () => ok ? annullaConferma(o) : indosso(o))),
                    const SizedBox(width: 8),
                    Tondo(L.share2, label: 'Condividi', onTap: () => condividi(o)),
                  ]),
                ]),
              ),
            ]);
          },
        ),
      );

  Widget _freccia(IconData ic, String l, VoidCallback f) => Tondo(ic, label: l, s: 40, bordo: Colors.transparent, onTap: f);
}

/// One look a day is the norm: a second one asks whether it replaces the first.
Future<void> indosso(Outfit o, {String da = ''}) async {
  final gia = [for (final x in app.diOggi) if (x.id != o.id) x];
  var sostituisci = false;
  if (gia.isNotEmpty) {
    final r = await foglio<bool>(centro: true, (c) => Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Hai già un outfit per oggi', textAlign: TextAlign.center, style: t(20, 700)),
          const SizedBox(height: 8),
          Text('Oggi risult${gia.length == 1 ? 'a' : 'ano'} già ${gia.map((x) => '“${x.nome}”').join(' e ')}. Vuoi mettere “${o.nome}” al suo posto o registrarl${gia.length == 1 ? 'i entrambi' : 'i tutti'}?', textAlign: TextAlign.center, style: t(14, 400, C.testo)),
          const SizedBox(height: 20),
          Btn('Sostituisci', icon: L.refreshCw, onTap: () => Navigator.pop(c, true)),
          const SizedBox(height: 10),
          Btn('Aggiungi', icon: L.plus, tono: Tono.chiaro, onTap: () => Navigator.pop(c, false)),
          const SizedBox(height: 10),
          Btn('Annulla', tono: Tono.vuoto, onTap: () => Navigator.pop(c)),
        ]));
    if (r == null) return;
    sostituisci = r;
  }
  final undo = app.act(() {
    app.indossa(o, sostituisci: sostituisci);
    if (occasioni.contains(o.occ) || app.occasioniSue.contains(o.occ)) app.occ = o.occ;
  });
  toast('Outfit ${sostituisci ? 'sostituito' : gia.isEmpty ? 'confermato' : 'aggiunto'}$da · Capi registrati come indossati', undo: undo);
}

void annullaConferma(Outfit o) {
  app.act(() => app.annulla(o.id));
  toast('Conferma annullata · I capi tornano come prima', icon: L.undo2);
}

void preferito(Outfit o) {
  final era = app.look(o.id)?.pref ?? false;
  final u = app.act(() {
    if (app.look(o.id) == null) app.outfit.add(o);
    app.look(o.id)!.pref = !era;
  });
  toast(era ? 'Tolto dai preferiti' : 'Outfit aggiunto ai preferiti · Lo trovi in Guardaroba › Salvati', undo: u, icon: L.heart);
}

Future<void> condividi(Outfit o) async {
  final testo = 'Oggi vorrei mettere "${o.nome}": ${app.pezzi(o).map((c) => c.nome.toLowerCase()).join(', ')}. Che ne dici?';
  if (!sim) {
    final r = await js('share', ['Il mio look di oggi', testo, o.immagine == null ? null : 'assets/assets/outfit/${o.immagine}.webp']);
    if (r != 'no') return;
  }
  foglio((c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 58, height: 58, padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: C.crema, borderRadius: BorderRadius.circular(14)), child: OutfitView(o)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Chiedi un parere agli amici', style: t(16, 700)), Text(o.nome, style: t(13, 400, C.testo))])),
          Tondo(L.x, label: 'Chiudi', s: 34, onTap: () => Navigator.pop(c)),
        ]),
        const SizedBox(height: 14),
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: C.crema, borderRadius: BorderRadius.circular(18)), child: Text(testo, style: t(13))),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Btn('Copia', icon: L.copy, tono: Tono.chiaro, onTap: () async {
            final ok = await js('copy', [testo]) == 'ok';
            if (c.mounted) Navigator.pop(c);
            toast(ok ? 'Messaggio copiato' : 'Il browser non permette di copiare', icon: L.copy);
          })),
          const SizedBox(width: 8),
          Expanded(child: Btn('Messaggio', icon: L.messageCircle, onTap: () {
            Navigator.pop(c);
            js('open', ['https://wa.me/?text=${Uri.encodeComponent(testo)}']).ignore();
          })),
        ]),
      ]));
}

class _Saluto extends StatelessWidget {
  const _Saluto();
  // Const widget: it needs its own listener or the title keeps the old occasion.
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
    final h = DateTime.now().hour, s = h < 13 ? 'Buongiorno' : h < 18 ? 'Buon pomeriggio' : 'Buonasera';
    final big = t(29, 700).copyWith(height: 1.36);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(app.nome.isEmpty ? '$s,' : '$s ${app.nome.split(' ').first},', maxLines: 1, overflow: TextOverflow.ellipsis, style: t(15.5, 400, C.testo)),
      Text('${switch (app.sesso) { 'Donna' => 'Sei pronta', 'Uomo' => 'Sei pronto', _ => 'Tutto pronto' }}\n${occasioni.contains(app.occ) ? 'per andare' : 'per'}', style: big),
      Row(children: [
        if (occasioni.contains(app.occ)) Text(switch (app.occ) { 'Aperitivo' => 'all’', 'Festa' || 'Cerimonia' => 'a una ', 'Casa' => 'a ', _ => 'in ' }, style: big),
        Flexible(
          child: Builder(builder: (c) => Tap(
            label: 'Cambia occasione',
            onTap: () => scegliOccasione(posto(c)),
            child: Container(
              height: 38,
              padding: const EdgeInsets.only(left: 14, right: 11),
              decoration: BoxDecoration(color: C.giallo, borderRadius: BorderRadius.circular(19)),
              child: FittedBox(
                fit: BoxFit.scaleDown, // same size for every occasion, only very long names shrink
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedSwitcher(duration: const Duration(milliseconds: 380), transitionBuilder: (w, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .5), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: molla)), child: w)), child: Text(app.occ, key: ValueKey(app.occ), style: const TextStyle(fontFamily: 'Playfair', fontWeight: FontWeight.w700, fontStyle: FontStyle.italic, fontSize: 25, color: C.bordeaux, height: 1.2))),
                  const SizedBox(width: 5),
                  const Icon(L.chevronDown, size: 18, color: C.bordeaux),
                ]),
              ),
            ),
          )),
        ),
      ]),
    ]);
  });
}

void scegliOccasione(Rect da) {
  var occ = app.occ, dr = app.dress;
  var nuova = false; // typing an occasion of their own
  final k = TextEditingController(), kn = TextEditingController();
  foglio(da: da, (c) => StatefulBuilder(builder: (c, set) {
        void chat(String s) {
          if (s.trim().isEmpty) return;
          Navigator.pop(c);
          go(ChatAI(domanda: s.trim()), bar: false);
        }

        void aggiungi(String s) {
          if (s.trim().isEmpty) return;
          app.act(() => occ = app.aggiungiOccasione(s)!);
          kn.clear();
          set(() => nuova = false);
        }

        final mie = app.occasioniMenu;
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('OCCASIONE', style: t(12, 700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final o in [...mie, if (!mie.contains(occ)) occ]) ChipX(o, h: 36, on: o == occ, onTap: () => set(() => occ = o)),
            Tondo(nuova ? L.x : L.plus, label: nuova ? 'Chiudi' : 'Aggiungi occasione', s: 36, onTap: () => set(() => nuova = !nuova)),
          ]),
          if (nuova) Padding(padding: const EdgeInsets.only(top: 10), child: Campo(kn, 'Es. Palestra, cena dai nonni…', icon: L.tag, h: 48, onSubmit: aggiungi, coda: Tap(label: 'Salva occasione', onTap: () => aggiungi(kn.text), child: const Padding(padding: EdgeInsets.all(8), child: Icon(L.check, size: 20, color: C.bordeaux)))))
          else if (app.occasioniSue.contains(occ)) Tap(onTap: () {
            final via = occ;
            app.act(() => app.togliOccasione(via));
            set(() => occ = app.occ);
          }, child: Padding(padding: const EdgeInsets.fromLTRB(4, 10, 8, 0), child: Text('Togli “$occ” dal menu', style: t(12, 600, C.bordeaux)))),
          const SizedBox(height: 18),
          Text('DRESSCODE', style: t(12, 700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final d in dresscode) ChipX(d, h: 36, on: d == dr, onTap: () => set(() => dr = dr == d ? '' : d))]),
          const SizedBox(height: 18),
          Campo(k, 'Chiedi a Relook AI…', icon: L.sparkles, h: 56, invio: true, onSubmit: chat, coda: Invio(k, 'Chiedi a Relook AI', chat)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Btn('Annulla', tono: Tono.chiaro, onTap: () => Navigator.pop(c))),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: Btn('Conferma', onTap: () {
              if (nuova) aggiungi(kn.text); // typed but not saved counts too
              app.act(() {
                app.occ = occ;
                app.dress = dr;
              });
              k.text.trim().isEmpty ? Navigator.pop(c) : chat(k.text); // text typed but not sent counts too
            })),
          ]),
        ]);
      }));
}

IconData iconaMeteo(int c, bool notte) => c <= 1 ? (notte ? L.moon : L.sun) : c == 2 ? L.cloudSun : c == 3 ? L.cloud : c <= 48 ? L.cloudFog : c <= 57 ? L.cloudDrizzle : c <= 67 || (c >= 80 && c <= 82) ? L.cloudRain : c <= 86 ? L.cloudSnow : L.cloudLightning;

class MeteoView extends StatelessWidget {
  final Meteo m;
  const MeteoView(this.m, {super.key});
  @override
  Widget build(BuildContext context) => !m.noto ? Padding(padding: const EdgeInsets.only(left: 6, top: 2), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(m.casa.isEmpty ? 'Meteo' : m.casa, style: t(14, 600, C.testo)), const SizedBox(height: 14), const Icon(L.cloudSun, size: 26, color: C.bordeaux), const SizedBox(height: 6), Text(m.casa.isEmpty ? 'Tocca per scegliere\nla tua città' : 'Meteo in arrivo.\nTocca per riprovare', style: t(12, 400, C.testo))])) : TweenAnimationBuilder(
        key: ValueKey('${m.casa}${m.ora}${m.noto}'),
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeInOutCubic,
        builder: (_, v, _) => Stack(children: [
          Positioned(left: 6, top: 2, right: 0, child: Text(m.casa, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(14, 600, C.testo))),
          for (final (i, x) in m.sei.indexed) Positioned(left: 6.5 + i * 23.6, top: 24, child: Opacity(opacity: ((v * 6 - i)).clamp(0, 1), child: Icon(iconaMeteo(x.code, x.notte), size: 17, color: C.bordeaux))),
          Positioned.fill(child: CustomPaint(painter: _MeteoP(m, v))),
        ]),
      );
}

class _MeteoP extends CustomPainter {
  final Meteo m;
  final double v;
  _MeteoP(this.m, this.v);
  @override
  void paint(Canvas c, Size s) {
    final o = m.sei, tt = [for (final x in o) x.temp], lo = tt.reduce(min), hi = tt.reduce(max), n = o.length;
    Offset p(int i) => Offset(15 + i * 23.6, 98 - (tt[i] - lo) / max(1, hi - lo) * 34);
    final path = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < n; i++) {
      final a = p(i - 1), b = p(i), mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final area = Path.from(path)..lineTo(p(n - 1).dx, 110)..lineTo(p(0).dx, 110)..close();
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, 8 + s.width * v, s.height));
    c.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [C.bordeaux.withValues(alpha: .28), C.bordeaux.withValues(alpha: .02)]).createShader(const Rect.fromLTWH(0, 60, 140, 52)));
    c.drawPath(path, Paint()..color = C.bordeaux..style = PaintingStyle.stroke..strokeWidth = 2.4..strokeCap = StrokeCap.round);
    c.restore();
    c.drawLine(p(0), Offset(p(0).dx, 114), Paint()..color = C.bordeaux..strokeWidth = 1.6);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(p(0).dx, 121), width: 25, height: 15), const Radius.circular(6)), Paint()..color = const Color(0xffc59aa8));
    for (var i = 0; i < n; i++) {
      if (v * n < i) break;
      if (i == 0) {
        c.drawCircle(p(0), 8, Paint()..color = C.bordeaux.withValues(alpha: .18));
        c.drawCircle(p(0), 4.4, Paint()..color = C.bordeaux);
      } else {
        c.drawCircle(p(i), 3.2, Paint()..color = C.bg);
        c.drawCircle(p(i), 3.2, Paint()..color = C.bordeaux..style = PaintingStyle.stroke..strokeWidth = 1.5);
      }
      _txt(c, '${tt[i]}°', p(i) - const Offset(0, 17), t(i == 0 ? 13 : 11.5, i == 0 ? 700 : 500));
      _txt(c, i == 0 ? 'ora' : '${o[i].ora == 0 ? 24 : o[i].ora}', Offset(p(i).dx, 121), t(i == 0 ? 10.5 : 11.5, 500, i == 0 ? Colors.white : C.testo));
    }
  }

  void _txt(Canvas c, String s, Offset o, TextStyle st) {
    final p = TextPainter(text: TextSpan(text: s, style: st), textDirection: TextDirection.ltr)..layout();
    p.paint(c, o - Offset(p.width / 2, p.height / 2));
  }

  @override
  bool shouldRepaint(_MeteoP o) => o.v != v || o.m != m;
}

/// Exploded view: every garment floats around the look.
class Composto extends StatefulWidget {
  final Outfit o;
  const Composto(this.o, {super.key});
  @override
  State<Composto> createState() => _CompostoState();
}

class _CompostoState extends State<Composto> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (_, _) {
          final base = app.look(widget.o.id) ?? widget.o;
          final p = app.pezzi(base);
          final intatto = base.capi.length == p.length;
          final mostrato = intatto
              ? base
              : (base.copy()
                ..capi = [for (final c in p) c.id]
                ..img = null);
          const pos = [Alignment(-.95, -.95), Alignment(.95, -.72), Alignment(-.95, .02), Alignment(.95, .42), Alignment(-.72, .92), Alignment(.8, 1)];
          return Pagina(
            titolo: null,
            fondo: Row(children: [
              Expanded(child: Btn('Modifica', icon: L.penLine, tono: Tono.chiaro, onTap: () => go(ModificaManuale(mostrato), bar: false, replace: true))),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: Btn('Fatto', onTap: indietro)),
            ]),
            body: Column(children: [
              Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: Text('Da cosa è composto:', style: titolo)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Stack(children: [
                    Center(child: CustomPaint(size: const Size(290, 426), painter: const BlobPainter())),
                    if (p.isEmpty)
                      Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 36), child: Text('Nessun capo rimasto in questo outfit.', textAlign: TextAlign.center, style: t(14, 500, C.testo))))
                    else
                      Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 96, vertical: 26), child: Hero(tag: 'o${mostrato.id}', child: OutfitView(mostrato)))),
                    for (final (i, c) in p.take(6).indexed)
                      AnimatedAlign(
                        key: ValueKey(c.id),
                        alignment: pos[i],
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic,
                        child: In(
                          i: i + 2,
                          da: .5,
                          child: AnimatedBuilder(
                            animation: a,
                            builder: (_, w) => Transform.translate(offset: Offset(0, sin(a.value * 2 * pi + i * 1.7) * 4), child: w),
                            child: CapoCard(c, w: 108, h: 118, onTap: () => go(dettaglio(c))),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ]),
          );
        },
      );
}

/// Set by guardaroba.dart (avoids a circular import of the detail page).
late Widget Function(Capo) dettaglio;

/// Left: what is worn now. Right: pages of three alternatives.
class _Riga extends StatefulWidget {
  final String nome;
  final List<Capo?> voci;
  final Capo? sel, prima;
  final ValueChanged<Capo?> onSel;
  const _Riga(this.nome, this.voci, this.sel, this.prima, this.onSel);
  @override
  State<_Riga> createState() => _RigaState();
}

class _RigaState extends State<_Riga> {
  int p = 0;
  @override
  Widget build(BuildContext context) {
    final w = widget, n = (w.voci.length / 3).ceil();
    Widget nessuno(double fs) => Center(child: Text('Nessuno', style: t(fs, 500)));
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        SizedBox(
          width: 104,
          height: 112,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(top: 18, right: 10, child: Carta(pad: EdgeInsets.zero, child: const SizedBox.expand())),
            Positioned(
              left: 8,
              right: 18,
              top: 0,
              bottom: 8,
              child: Column(children: [
                Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 320), child: SizedBox.expand(key: ValueKey(w.sel?.id), child: w.sel == null ? nessuno(12) : CapoImg(w.sel!)))),
                const SizedBox(height: 3),
                Text(w.nome, textAlign: TextAlign.center, maxLines: 3, style: t(11, 600).copyWith(height: 1.15)),
              ]),
            ),
            if (w.sel == w.prima) Positioned(right: -2, top: -6, child: Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: C.giallo, borderRadius: BorderRadius.circular(9)), child: Text('Attuale', style: t(9.5, 700)))),
          ]),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Carta(
            pad: const EdgeInsets.fromLTRB(6, 8, 6, 6),
            child: SizedBox(
              height: 98,
              child: Column(children: [
                Expanded(
                  child: PageView.builder(
                    itemCount: n,
                    onPageChanged: (v) => setState(() => p = v),
                    itemBuilder: (_, k) => Row(children: [
                      for (var i = k * 3; i < k * 3 + 3; i++)
                        Expanded(
                          child: i >= w.voci.length
                              ? const SizedBox()
                              : Tap(
                                  label: w.voci[i]?.nome ?? 'Nessuno',
                                  onTap: () => w.onSel(w.voci[i]),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: w.voci[i] == w.sel ? C.bordeaux : C.linea, width: w.voci[i] == w.sel ? 2 : 1)),
                                    child: SizedBox.expand(child: w.voci[i] == null ? FittedBox(fit: BoxFit.scaleDown, child: nessuno(11)) : CapoImg(w.voci[i]!)),
                                  ),
                                ),
                        ),
                    ]),
                  ),
                ),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < n; i++) AnimatedContainer(duration: const Duration(milliseconds: 220), width: 6, height: 6, margin: const EdgeInsets.symmetric(horizontal: 2.5), decoration: BoxDecoration(color: i == p ? C.testo : C.linea, shape: BoxShape.circle))]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class ModificaManuale extends StatefulWidget {
  final Outfit o;
  final void Function(Outfit)? onFatto;
  const ModificaManuale(this.o, {super.key, this.onFatto});
  @override
  State<ModificaManuale> createState() => _ModificaManualeState();
}

class _ModificaManualeState extends State<ModificaManuale> {
  late final Map<String, Capo?> sel = {for (final c in app.pezzi(widget.o)) c.slot: c};
  late final Map<String, Capo?> prima = {...sel};
  static const righe = [('fuori', 'Giacche e Cappotti'), ('sopra', 'Maglie, camicie e felpe'), ('abito', 'Vestiti'), ('sotto', 'Pantaloni e Gonne'), ('scarpe', 'Calzature'), ('testa', 'Cappelli'), ('borsa', 'Borse')];

  void _set(String s, Capo? c) => setState(() {
        sel[s] = c;
        if (s == 'abito' && c != null) sel['sopra'] = sel['sotto'] = null;
        if ((s == 'sopra' || s == 'sotto') && c != null) sel['abito'] = null;
      });

  @override
  Widget build(BuildContext context) {
    final ok = sel['scarpe'] != null && (sel['abito'] != null || (sel['sopra'] != null && sel['sotto'] != null));
    return Pagina(
      titolo: 'Modifica manuale',
      bar: false,
      fondo: Column(children: [
        if (!ok) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(app.uomo ? 'Servono sopra, sotto e scarpe.' : 'Serve un vestito, oppure sopra e sotto, più le scarpe.', style: t(12, 500, C.testo))),
        Btn('Applica modifiche', icon: L.check, onTap: ok ? _applica : null),
      ]),
      children: [for (final (s, n) in righe) if (s != 'abito' || !app.uomo || _voci[s]!.nonNulls.isNotEmpty) _Riga(s == 'sotto' ? app.categoria(1) : n, _voci[s]!, sel[s], prima[s], (c) => _set(s, c))],
    );
  }

  /// Order is fixed when the page opens: "Nessuno", worn garment, then everything clean.
  late final Map<String, List<Capo?>> _voci = {
    for (final (s, _) in righe) s: [null, ?prima[s], for (final c in app.attivi) if (c.slot == s && !c.lavare && c != prima[s]) c],
  };

  void _applica() {
    final capi = [for (final (s, _) in righe) ?sel[s]?.id];
    if (capi.toSet().containsAll(widget.o.capi) && capi.length == widget.o.capi.length) return indietro();
    final n = widget.o.copy()..capi = capi..img = null;
    if (widget.onFatto != null) {
      widget.onFatto!(n);
      return indietro();
    }
    final u = app.act(() {
      final i = app.outfit.indexWhere((x) => x.id == n.id);
      i < 0 ? app.outfit.add(n) : app.outfit[i] = n;
    });
    indietro();
    toast('Outfit aggiornato', undo: u);
  }
}
