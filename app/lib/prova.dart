import 'package:flutter/material.dart';
import 'data.dart';
import 'icons.dart';
import 'main.dart';
import 'ponte.dart';
import 'ui.dart';

/// Already connected: swap the look live. Otherwise choose a device.
void provaVirtuale(Outfit o) {
  if (collegato.value != null) {
    collega(collegato.value!, o);
    toast(collegato.value == 'specchio' ? 'Look inviato allo Smart Mirror' : 'Look inviato agli occhiali', icon: L.scanFace);
    return;
  }
  go(ScegliProva(o), bar: false);
}

class ScegliProva extends StatelessWidget {
  final Outfit o;
  const ScegliProva(this.o, {super.key});
  @override
  Widget build(BuildContext context) {
    Widget card(int i, IconData ic, String a, String b, VoidCallback f) => In(
          i: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Carta(onTap: f, pad: const EdgeInsets.all(20), child: Row(children: [
              Container(width: 58, height: 58, decoration: const BoxDecoration(color: C.bordeaux, shape: BoxShape.circle), child: Icon(ic, color: C.crema, size: 28)),
              const SizedBox(width: 16),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: t(17, 700)), Text(b, style: t(13, 400, C.testo))])),
              const Icon(L.chevronRight, color: C.bordeaux, size: 20),
            ])),
          ),
        );
    void conn(String d) => sim ? go(Connessione(d, o), bar: false, replace: true) : toast('Si prova nel simulatore 3D, aprendo Relook da computer', icon: L.info);
    return Pagina(titolo: 'Prova virtuale', sotto: 'Come vuoi vederti addosso “${o.nome}”?', bar: false, children: [
      SizedBox(height: 250, child: Stack(alignment: Alignment.center, children: [const CustomPaint(size: Size(175, 245), painter: BlobPainter()), Padding(padding: const EdgeInsets.all(12), child: OutfitView(o))])),
      const SizedBox(height: 16),
      if (!sim) ...[
        Carta(pad: const EdgeInsets.all(14), child: Row(children: [const Icon(L.info, size: 20, color: C.bordeaux), const SizedBox(width: 12), Expanded(child: Text('Occhiali e specchio si provano nel simulatore 3D: apri Relook da un computer. Da telefono puoi solo vedere le opzioni.', style: t(13, 500)))])),
        const SizedBox(height: 14),
      ],
      card(1, L.glasses, 'Occhiali see-through', 'Il camerino nello spazio attorno a te', () => conn('occhiali')),
      card(2, L.rectangleVertical, 'Smart Mirror', 'Prova i look davanti allo specchio', () => conn('specchio')),
    ]);
  }
}

class Connessione extends StatefulWidget {
  final String device;
  final Outfit o;
  const Connessione(this.device, this.o, {super.key});
  @override
  State<Connessione> createState() => _ConnessioneState();
}

class _ConnessioneState extends State<Connessione> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..repeat();
  @override
  void initState() {
    super.initState();
    collegato.addListener(_su);
    collega(widget.device, widget.o);
    suRifiuto = () {
      suRifiuto = null;
      indietro();
      toast('Collegamento rifiutato. Puoi riprovare quando vuoi', icon: L.info);
    };
  }

  void _smetti() {
    suRifiuto = null; // leaving on purpose
    invia({'type': 'disconnect'});
  }

  void _su() => mounted ? setState(() {}) : null;
  @override
  void dispose() {
    collegato.removeListener(_su);
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = collegato.value == widget.device, spec = widget.device == 'specchio';
    return Pagina(
      titolo: ok ? (spec ? 'Smart Mirror collegato' : 'Occhiali collegati') : 'Connessione in corso',
      sotto: ok ? 'Il look è già nel camerino. Ogni modifica dal telefono si vede subito.' : (spec ? 'Avvicinati allo specchio nel mondo 3D' : 'Passo 2/2 · Conferma l’accesso dal visore, nel mondo 3D'),
      bar: false,
      onBack: () {
        if (!ok) _smetti();
        indietro();
      },
      fondo: Column(children: [
        if (ok) ...[
          Btn('Scegli un altro look', icon: L.shirt, onTap: () => vaiTab(0)),
          const SizedBox(height: 10),
          Btn('Scollega', tono: Tono.vuoto, onTap: () {
            scollega();
            indietro();
          }),
        ] else
          Btn('Annulla', tono: Tono.vuoto, onTap: () {
            _smetti();
            indietro();
          }),
      ]),
      children: [
        const SizedBox(height: 50),
        if (ok) const Center(child: Festa()) else SizedBox(height: 230, child: AnimatedBuilder(animation: a, builder: (_, w) => CustomPaint(painter: _Onde(a.value), child: w), child: Center(child: Icon(spec ? L.rectangleVertical : L.glasses, size: 52, color: C.bordeaux)))),
      ],
    );
  }
}

class _Onde extends CustomPainter {
  final double v;
  _Onde(this.v);
  @override
  void paint(Canvas c, Size s) {
    for (var i = 0; i < 3; i++) {
      final x = (v + i / 3) % 1;
      c.drawCircle(s.center(Offset.zero), 44 + x * 72, Paint()..color = C.bordeaux.withValues(alpha: (1 - x) * .5)..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    c.drawCircle(s.center(Offset.zero), 48, Paint()..color = C.giallo);
  }

  @override
  bool shouldRepaint(_Onde o) => true;
}

