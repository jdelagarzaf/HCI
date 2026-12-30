import 'dart:math';
import 'package:flutter/material.dart';
import 'aggiungi.dart';
import 'crea.dart';
import 'data.dart';
import 'guardaroba.dart';
import 'ia.dart';
import 'icons.dart';
import 'js.dart';
import 'prova.dart';
import 'ui.dart';

class Shopping extends StatelessWidget {
  const Shopping({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        Widget fila(List<Widget> l) => ListView.separated(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, itemCount: l.length, separatorBuilder: (_, _) => const SizedBox(width: 12), itemBuilder: (_, i) => In(i: i, child: SizedBox(width: 112, child: l[i])));
        Widget sez(String a, String b, bool basso) => Padding(padding: EdgeInsets.fromLTRB(0, basso ? 8 : 12, 0, 7), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: t(16, 700)), if (!basso) ...[const SizedBox(height: 2), Text(b, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(11.5, 400, C.testo))]]));
        Widget carta(Widget img, String nome, bool basso, VoidCallback f) => Carta(pad: const EdgeInsets.fromLTRB(8, 9, 8, 8), r: 26, onTap: f, child: Column(children: [Expanded(child: img), const SizedBox(height: 5), SizedBox(height: basso ? 16 : 30, child: Text(nome, textAlign: TextAlign.center, maxLines: basso ? 1 : 2, overflow: TextOverflow.ellipsis, style: t(11.5, 500).copyWith(height: 1.25)))]));
        // The whole page fits the screen: banner and cards share the height left by the texts. It scrolls only when that would be too little.
        final mq = MediaQuery.of(context), sotto = 92 + mq.padding.bottom; // tab bar
        return Pagina(titolo: 'Shopping', indietro_: false, body: LayoutBuilder(builder: (_, k) {
          final basso = k.maxHeight - sotto < 640, minimo = mq.textScaler.scale(480) + sotto;
          final fotocamera = SizedBox(width: 130, child: Btn('Apri fotocamera', h: 32, fs: 12, onTap: () => go(const Verifica(), bar: false)));
          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Container(
              height: max(k.maxHeight, minimo),
              padding: EdgeInsets.fromLTRB(20, 10, 20, sotto),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  flex: basso ? 5 : 9,
                  child: Tap(
                    scala: .98,
                    label: 'Controlla il prossimo acquisto',
                    onTap: () => go(const Verifica(), bar: false),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 18, vertical: basso ? 6 : 16),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), image: const DecorationImage(image: AssetImage('assets/img/muro.webp'), fit: BoxFit.cover)),
                      child: basso
                          ? Row(children: [Expanded(child: Text('Controlla il prossimo acquisto', maxLines: 2, style: t(17, 700).copyWith(height: 1.15))), const SizedBox(width: 10), fotocamera])
                          : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                              Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topLeft, child: Text('Controlla il prossimo acquisto', style: t(23, 700)))),
                              Align(alignment: Alignment.bottomRight, child: fotocamera),
                            ]),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                riga(L.heart, 'Desideri', switch (app.quantiDesideri) { 0 => 'Qui trovi ciò che salvi', 1 => '1 salvato', final n => '$n salvati' }, () => go(const Salvati(sez: 0))),
                if (!basso) Text('Idee per il tuo guardaroba', style: t(20, 700)),
                sez('Nuovi capi da abbinare', 'Diversi da quelli che hai già. Dalla scheda apri la pagina del negozio.', basso),
                Expanded(flex: 10, child: fila([for (final p in app.nuoviShop) carta(FotoProdotto(p), basso ? p.nome : '${p.nome} · ${p.brand}', basso, () => apriProdotto(p))])),
                sez('Outfit completi da acquistare', 'Tutti i capi sono da comprare, scelti per il tuo stile.', basso),
                Expanded(flex: 10, child: fila([for (final p in app.lookShop) carta(FotoProdotto(p), p.nome, basso, () => apriProdotto(p))])),
                Padding(padding: const EdgeInsets.only(top: 8), child: Text('Foto e prezzi dei negozi, letti il 29/12/2026: fa fede il loro sito. Relook non è affiliata.', textAlign: TextAlign.center, style: t(10.5, 400, C.testo))),
              ]),
            ),
          );
        }));
      });
}

void apriProdotto(Prodotto p) => foglio((c) => ListenableBuilder(listenable: app, builder: (_, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (p.articoli.isEmpty)
        CartaProdotto(p, h: 230)
      else ...[
        Text(p.nome, textAlign: TextAlign.center, style: t(20, 700)),
        Text('${p.articoli.length} capi · ${p.euro} in tutto', textAlign: TextAlign.center, style: t(13, 400, C.testo)),
        const SizedBox(height: 12),
        for (final x in p.articoli)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Carta(pad: const EdgeInsets.all(8), onTap: () => js('open', [x.url]).ignore(), child: Row(children: [SizedBox(width: 54, height: 66, child: FotoProdotto(x)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(x.nome, style: t(14, 600)), Text('${x.euro} · ${x.brand}', style: t(12, 400, C.testo))])), const Icon(L.chevronRight, size: 18, color: C.bordeaux)])),
          ),
      ],
      if (p.pezzi.isNotEmpty) ...[
        const SizedBox(height: 10),
        Btn('Prova un look simile', icon: L.scanFace, tono: Tono.chiaro, onTap: () {
          Navigator.pop(c);
          provaVirtuale(Outfit(id: p.id, nome: p.nome, occ: 'Look', img: p.img, capi: p.pezzi));
        }),
      ],
      const SizedBox(height: 10),
      Btn('Chiudi', tono: Tono.vuoto, onTap: () => Navigator.pop(c)),
    ])));

class Verifica extends StatelessWidget {
  const Verifica({super.key});
  @override
  Widget build(BuildContext context) => PaginaCamera(
        'Verifica se il tuo prossimo acquisto è quello giusto per te',
        'Inquadra il capo intero.',
        onFoto: _analizza,
        coda: const VoceCamera(L.link, 'Incolla un link', _link),
      );
  static void _analizza(String s) => go(Riconosco(s, onFatto: (l) => go(Simili(l.first.$1, l.first.$2), bar: false, replace: true)), bar: false, replace: true);
  static void _link() => incollaLink(_analizza);
}

class Simili extends StatefulWidget {
  final Capo c;
  final String img;
  const Simili(this.c, this.img, {super.key});
  @override
  State<Simili> createState() => _SimiliState();
}

class _SimiliState extends State<Simili> {
  static final _visti = Expando<List<(Capo, String)>>(); // coming back with "Annulla" must not ask again
  late List<(Capo, String)>? trovati = _visti[widget.c];
  @override
  void initState() {
    super.initState();
    if (trovati == null) _confronta();
  }

  Future<void> _confronta() async {
    final c = widget.c, r = await Ia.simili(c, widget.img).timeout(const Duration(seconds: 20), onTimeout: () => null);
    final l = _visti[c] = r ?? app.simili(c); // Relook AI is off or silent: kind and colour
    if (mounted) setState(() => trovati = l);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, img = widget.img, l = trovati ?? const <(Capo, String)>[];
    return Pagina(
      titolo: 'Capi simili nell’armadio',
      sotto: trovati == null ? 'Lo confronto con le foto dei tuoi capi…' : l.isEmpty ? 'Non hai nulla di simile: può essere un buon acquisto.' : l.any((x) => x.$2 == 'Molto simile') ? 'Ne hai già uno molto simile. Ti serve davvero?' : 'Hai qualcosa di vicino, ma non uguale.',
      bar: false,
      fondo: Column(children: [
        Btn('Scopri gli abbinamenti', icon: L.layers, onTap: () => go(Abbinamenti(c, img), bar: false)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Btn('Non lo compro', tono: Tono.chiaro, fs: 13, onTap: () {
            casaBase();
            toast('“${c.nome}” scartato', undo: () => go(Simili(c, img), bar: false));
          })),
          const SizedBox(width: 8),
          Expanded(child: Btn('Nei Desideri', icon: L.heart, tono: Tono.chiaro, fs: 13, onTap: () {
            salvaFoto(c, img).ignore();
            c.deposito = true; // wished, not owned: out of outfits and counts, visible in Salvati > Desideri
            if (!c.tag.contains('Desiderio')) c.tag.add('Desiderio');
            final u = app.act(() => app.capi.any((x) => x.id == c.id) ? null : app.capi.add(c));
            casaBase();
            toast('“${c.nome}” salvato nei Desideri', undo: u, icon: L.heart);
          })),
        ]),
      ]),
      children: [
        Center(child: In(da: .8, child: SizedBox(height: 200, child: Image.memory(dataUrl(img))))),
        Center(child: Text(c.nome, style: t(16, 700))),
        const SizedBox(height: 18),
        if (trovati == null) const Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: C.bordeaux))),
        for (final (i, (x, why)) in l.indexed)
          In(i: i + 1, child: Padding(padding: const EdgeInsets.only(bottom: 10), child: Carta(pad: const EdgeInsets.all(12), onTap: () => go(DettaglioCapo(x)), child: Row(children: [SizedBox(width: 62, height: 66, child: CapoImg(x)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(x.nome, style: t(14, 600)), Text('Indossato ${x.volte} volte', style: t(12, 400, C.testo))])), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: C.giallo, borderRadius: BorderRadius.circular(12)), child: Text(why, style: t(11, 600)))])))),
      ],
    );
  }
}

class Abbinamenti extends StatefulWidget {
  final Capo c;
  final String img;
  const Abbinamenti(this.c, this.img, {super.key});
  @override
  State<Abbinamenti> createState() => _AbbinamentiState();
}

class _AbbinamentiState extends State<Abbinamenti> {
  late final List<Outfit> l;
  @override
  void initState() {
    super.initState();
    foto[widget.c.id] = dataUrl(widget.img);
    app.prestito = widget.c; // for as long as this page is open
    l = abbinamenti(widget.c);
  }

  @override
  void dispose() {
    if (app.prestito == widget.c) app.prestito = null;
    super.dispose();
  }

  /// The whole suggested look; every owned garment opens its page.
  void _look(Outfit o) => foglio((c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(o.nome, textAlign: TextAlign.center, style: t(20, 700)),
        const SizedBox(height: 12),
        SizedBox(height: 250, child: Center(child: OutfitView(o))),
        const SizedBox(height: 12),
        for (final x in app.pezzi(o))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Carta(
              pad: const EdgeInsets.all(8),
              bg: x.id == widget.c.id ? C.giallo : const Color(0xfffcf7ef),
              onTap: x.id == widget.c.id ? null : () {
                Navigator.pop(c);
                go(DettaglioCapo(x), bar: false);
              },
              child: Row(children: [SizedBox(width: 44, height: 50, child: CapoImg(x)), const SizedBox(width: 12), Expanded(child: Text(x.nome, style: t(14, 600))), x.id == widget.c.id ? Text('Da comprare', style: t(12, 600)) : const Icon(L.chevronRight, size: 18, color: C.bordeaux)]),
            ),
          ),
        const SizedBox(height: 4),
        Btn('Prova il look', icon: L.scanFace, onTap: () {
          Navigator.pop(c);
          provaVirtuale(o);
        }),
        const SizedBox(height: 10),
        Btn('Chiudi', tono: Tono.vuoto, onTap: () => Navigator.pop(c)),
      ]));

  @override
  Widget build(BuildContext context) => Pagina(
        titolo: 'Abbinamenti',
        bar: false,
        fondo: Btn('Ho comprato il capo', icon: L.shoppingBag, onTap: () {
          final c = widget.c
            ..deposito = false
            ..salvato = false
            ..tag.remove('Desiderio');
          salvaFoto(c, widget.img).ignore();
          app.act(() => app.capi.contains(c) ? null : app.capi.insert(0, c));
          go(Fatto('Nuovo acquisto salvato!', '“${c.nome}” è nel tuo guardaroba.', img: CapoImg(c), azioni: [
            Btn('Controlla e modifica i dettagli', icon: L.penLine, onTap: () {
              casaBase();
              go(ModificaCapo(c), bar: false);
            }),
            Btn('Crea un outfit con il capo', icon: L.layers, tono: Tono.chiaro, onTap: () {
              final a = abbinamenti(c);
              a.isEmpty ? toast('Servono altri capi puliti per un abbinamento', icon: L.info) : go(IlTuoOutfit(a.first, con: [c.id]), bar: false, replace: true);
            }),
          ]), bar: false, replace: true);
        }),
        children: [
          Text('Con i capi che hai già', style: t(16, 700)),
          const SizedBox(height: 10),
          if (l.isEmpty) Text('Nessun abbinamento con i capi puliti di oggi.', style: t(13, 400, C.testo)),
          for (final (i, o) in l.indexed)
            In(
              i: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Carta(onTap: () => _look(o), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Expanded(child: Text(o.nome, style: t(14, 700))), const Icon(L.chevronRight, size: 18, color: C.bordeaux)]),
                  const SizedBox(height: 8),
                  SizedBox(height: 84, child: ListView(scrollDirection: Axis.horizontal, children: [
                    Container(width: 78, padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: C.giallo, borderRadius: BorderRadius.circular(16)), child: CapoImg(widget.c)),
                    for (final id in o.capi) if (id != widget.c.id && app.capo(id) != null) SizedBox(width: 82, child: Padding(padding: const EdgeInsets.all(6), child: CapoImg(app.capo(id)!))),
                  ])),
                ])),
              ),
            ),
          const SizedBox(height: 8),
          Text('Possibili acquisti da abbinare', style: t(16, 700)),
          const SizedBox(height: 10),
          ListenableBuilder(listenable: app, builder: (_, _) => griglia([for (final p in app.nuoviShop.take(4)) CartaProdotto(p)])),
        ],
      );
}

