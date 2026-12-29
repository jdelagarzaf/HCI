import 'package:flutter/material.dart';
import 'data.dart';
import 'ia.dart';
import 'icons.dart';
import 'js.dart';
import 'ponte.dart';
import 'ui.dart';

void secondaVita(Capo c) {
  var s = 0;
  final consiglio = Ia.riuso(c);
  foglio((k) => StatefulBuilder(builder: (k, set) {
        Widget v(int i, IconData ic, String a, String b) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Carta(pad: const EdgeInsets.all(12), r: 18, on: s == i, onTap: () => set(() => s = i), child: Row(children: [Icon(ic, size: 20, color: C.bordeaux), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: t(14, 600)), Text(b, style: t(12, 400, C.testo))]))])));
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [SizedBox(width: 56, height: 60, child: CapoImg(c)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Seconda vita', style: t(20, 700)), Text(c.nome, style: t(13, 400, C.testo))]))]),
          FutureBuilder(
            future: consiglio,
            builder: (_, f) => AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: (f.data?.consiglio ?? '').isEmpty ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(top: 12), child: ConsiglioIa(f.data!.consiglio)),
            ),
          ),
          const SizedBox(height: 14),
          v(0, L.scissors, 'Come riusarlo · DIY', 'Trasformalo in qualcosa di nuovo'),
          Padding(padding: const EdgeInsets.fromLTRB(4, 6, 0, 8), child: Text('Alternative', style: t(12, 600, C.testo))),
          v(1, L.tag, 'Vendi', 'Prepara l’annuncio'),
          v(2, L.gift, 'Regala', 'A una persona'),
          v(3, L.handHeart, 'Dona', 'A un ente benefico'),
          v(4, L.heart, 'Tieni', 'Rimettilo in gioco'),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Btn('Annulla', tono: Tono.chiaro, onTap: () => Navigator.pop(k))),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: Btn('Conferma', onTap: () {
              Navigator.pop(k);
              if (s == 4) {
                final u = app.act(() => c.ultimo = DateTime.now().millisecondsSinceEpoch);
                return toast('“${c.nome}” tenuto: lo riproporremo nei prossimi outfit', undo: u);
              }
              go([Riuso(c), Vendi(c), Regala(c), Dona(c)][s], bar: false);
            })),
          ]),
        ]);
      }));
}

void _via(Capo c, String msg) {
  final u = app.act(() => app.rimuovi(c.id));
  casaBase();
  toast(msg, undo: u);
}

/// Proposed, not gone yet: the garment waits in the wardrobe until the user confirms or cancels.
void _aspetta(Capo c, String tipo, String aChi) {
  final u = app.act(() => app.capo(c.id)
    ?..attesa = tipo
    ..aChi = aChi);
  casaBase();
  toast('“${c.nome}” è in attesa: lo trovi in Guardaroba', undo: u, icon: L.clock);
}

String _cosa(Capo c) => '${c.attesa == 'dono' ? 'Donazione' : 'Regalo'}${c.aChi.isEmpty ? '' : ' ${c.aChi}'}';

/// What is pending and how to close it, in the garment page and in the list.
class CartaAttesa extends StatelessWidget {
  final Capo c;
  final VoidCallback? onVia; // the page of the garment closes with it
  const CartaAttesa(this.c, {super.key, this.onVia});
  @override
  Widget build(BuildContext context) => Carta(
        bg: C.giallino,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(width: 56, height: 64, child: CapoImg(c)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.nome, style: t(15, 700)), Text(_cosa(c), style: t(12.5, 400, C.testo)), Text('In attesa di conferma', style: t(12.5, 600, C.bordeaux))])),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Btn('Annulla', tono: Tono.chiaro, h: 42, fs: 13, onTap: () {
              final u = app.act(() => c
                ..attesa = ''
                ..aChi = '');
              toast('“${c.nome}” resta nel guardaroba', undo: u);
            })),
            const SizedBox(width: 8),
            Expanded(child: Btn('Conferma', icon: L.check, h: 42, fs: 13, onTap: () {
              final dono = c.attesa == 'dono', u = app.act(() => app.rimuovi(c.id));
              onVia?.call();
              toast('“${c.nome}” ${dono ? 'donato' : 'regalato'} e tolto dal guardaroba', undo: u);
            })),
          ]),
        ]),
      );
}

class InAttesa extends StatelessWidget {
  const InAttesa({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
        final l = app.inAttesa;
        return Pagina(titolo: 'Capi in attesa', sotto: 'Conferma quando il capo è andato via, oppure annulla per tenerlo. Intanto non lo propongo negli outfit.', children: [
          for (final c in l) Padding(key: ValueKey(c.id), padding: const EdgeInsets.only(bottom: 12), child: CartaAttesa(c)),
          if (l.isEmpty) Padding(padding: const EdgeInsets.all(40), child: Text('Nessun capo in attesa.', textAlign: TextAlign.center, style: t(15, 600))),
        ]);
      });
}

/// Ideas by kind of garment, for when Relook AI is off or does not answer.
List<Idea> ideePer(Capo c) => switch (c.cat) {
      1 => const [
          ('Pantaloncini o gonna più corta', '30 min · facile · forbici e ago', ['Indossa il capo e segna la nuova lunghezza con il gesso.', 'Taglia 3 cm sotto il segno.', 'Ripiega il bordo due volte e cucilo, oppure sfrangialo se è denim.']),
          ('Borsa di stoffa', '1 ora · media · ago e filo', ['Taglia la parte alta, sotto il cavallo o a metà gonna.', 'Cuci il fondo al rovescio.', 'Ricava i manici da una striscia avanzata e fissali.']),
          ('Toppa decorativa', '20 min · facile · scampoli', ['Ritaglia uno scampolo più grande di 2 cm rispetto alla zona.', 'Fissalo dall’interno con gli spilli.', 'Cuci punti dritti paralleli in un colore a contrasto.']),
        ],
      4 => const [
          ('Lacci nuovi', '10 min · facile · lacci colorati', ['Togli i lacci e lava gli occhielli.', 'Scegli lacci della stessa lunghezza in un altro colore.', 'Allacciali con un intreccio diverso.']),
          ('Rinfrescale a fondo', '40 min · facile · bicarbonato', ['Spazzola via lo sporco a secco.', 'Pulisci la suola con bicarbonato e poca acqua.', 'Asciugale all’ombra, riempite di carta.']),
          ('Dipinte a mano', '2 ore · media · colori per tessuto o pelle', ['Pulisci e proteggi la suola con il nastro.', 'Disegna il motivo a matita.', 'Stendi due mani sottili e lascia asciugare un giorno.']),
        ],
      5 => const [
          ('Un dettaglio nuovo', '15 min · facile · foulard', ['Pulisci il capo con un panno umido.', 'Annoda un foulard dove vuoi coprire l’usura.', 'Fissalo con un punto nascosto.']),
          ('Contenitore per l’armadio', '10 min · facile · carta', ['Svuotalo e puliscilo bene.', 'Riempilo di carta per tenere la forma.', 'Usalo per cinture, foulard o calze.']),
          ('Spilla o portachiavi', '30 min · facile · forbici e colla', ['Ritaglia una parte in buono stato.', 'Rifinisci il bordo.', 'Incolla una base da spilla o aggiungi un anello.']),
        ],
      0 || 3 => const [
          ('Gilet senza maniche', '30 min · facile · forbici e ago', ['Segna la linea delle spalle con il gesso.', 'Taglia le maniche lasciando 1 cm di margine.', 'Ripiega il bordo e fissalo con un punto nascosto.']),
          ('Toppe sui gomiti', '20 min · facile · scampoli', ['Ritaglia due ovali di 10 × 13 cm da uno scampolo.', 'Indossa il capo e segna il punto del gomito.', 'Cuci il contorno a punto festone.']),
          ('Cuscino', '1 ora · media · imbottitura', ['Ritaglia due quadrati uguali dal busto.', 'Cucili al rovescio lasciando un’apertura.', 'Rivolta, imbottisci e chiudi.']),
        ],
      _ => const [
          ('Versione più corta', '30 min · facile · forbici e ago', ['Indossa il capo e segna la nuova lunghezza.', 'Taglia 2 cm sotto il segno.', 'Ripiega il bordo due volte e cucilo.']),
          ('Borsa senza cuciture', '15 min · facile · solo forbici', ['Taglia via maniche e scollo.', 'Taglia il fondo a frange di 2 × 8 cm.', 'Annoda le frange a due a due.']),
          ('Fascia per capelli', '15 min · facile · ago e filo', ['Taglia una striscia di 50 × 12 cm.', 'Piegala a metà e cuci il lato lungo.', 'Rivolta e unisci le estremità.']),
        ],
    };

class ConsiglioIa extends StatelessWidget {
  final String testo;
  const ConsiglioIa(this.testo, {super.key});
  @override
  Widget build(BuildContext context) => Carta(bg: C.giallino, pad: const EdgeInsets.all(12), r: 18, child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(L.sparkles, size: 18, color: C.bordeaux), const SizedBox(width: 10), Expanded(child: Text(testo, style: t(13, 500)))]));
}

class Riuso extends StatefulWidget {
  final Capo c;
  const Riuso(this.c, {super.key});
  @override
  State<Riuso> createState() => _RiusoState();
}

class _RiusoState extends State<Riuso> {
  int ap = 0;
  List<Idea>? idee; // null while Relook AI thinks
  bool ia = false;
  @override
  void initState() {
    super.initState();
    Ia.riuso(widget.c).timeout(const Duration(seconds: 15), onTimeout: () => null).then((r) {
      if (mounted) setState(() {
        idee = r?.idee ?? ideePer(widget.c);
        ia = r != null;
      });
    });
  }

  @override
  Widget build(BuildContext context) => Pagina(
        titolo: 'Come riusarlo',
        sotto: idee == null ? 'Penso a idee per questo capo…' : '${ia ? 'Idee di Relook AI' : 'Idee'} per: ${widget.c.nome}',
        bar: false,
        fondo: Btn('Ho trasformato il capo', icon: L.scissors, onTap: () => _via(widget.c, '“${widget.c.nome}” trasformato e tolto dal guardaroba')),
        children: [
          if (idee == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: C.bordeaux))),
          for (final (i, x) in (idee ?? const <Idea>[]).indexed)
            In(
              i: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Carta(
                  on: ap == i,
                  onTap: () => setState(() => ap = ap == i ? -1 : i),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(x.$1, style: t(15, 600)), Text(x.$2, style: t(12, 400, C.testo))])), AnimatedRotation(turns: ap == i ? .5 : 0, duration: const Duration(milliseconds: 260), child: const Icon(L.chevronDown, color: C.bordeaux, size: 18))]),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: ap != i ? const SizedBox(width: double.infinity) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const SizedBox(height: 10),
                        for (final (n, p) in x.$3.indexed) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${n + 1}. $p', style: t(13))),
                        const SizedBox(height: 6),
                        Btn('Guarda un tutorial', icon: L.play, h: 38, fs: 13, tono: Tono.chiaro, onTap: () => js('open', ['https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent('${x.$1} fai da te ${widget.c.nome}')}']).ignore()),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          Carta(bg: C.giallino, onTap: () => _via(widget.c, '“${widget.c.nome}” tolto dal guardaroba: portalo a un contenitore tessile'), child: Row(children: [const Icon(L.recycle, color: C.bordeaux), const SizedBox(width: 12), Expanded(child: Text('Capo rovinato? Ricicla o smaltisci', style: t(14, 600)))])),
        ],
      );
}

class Vendi extends StatefulWidget {
  final Capo c;
  const Vendi(this.c, {super.key});
  @override
  State<Vendi> createState() => _VendiState();
}

class _VendiState extends State<Vendi> {
  late int prezzo = const [42, 24, 9, 22, 38, 20, 35, 16][widget.c.cat];
  late final testo = TextEditingController(text: '${widget.c.nome}${widget.c.brand.isEmpty ? '' : ' ${widget.c.brand}'}, taglia ${widget.c.taglia}. ${widget.c.volte == 0 ? 'Mai indossato' : 'Indossato ${widget.c.volte} volt${widget.c.volte == 1 ? 'a' : 'e'}'}.');
  String? stato; // chosen by the seller: the ad never makes it up
  late final stati = [if (widget.c.volte == 0) ...['Nuovo con cartellino', 'Nuovo senza cartellino'], 'Ottime', 'Buone', 'Discrete'];
  static String _frase(String s) => s.startsWith('Nuovo') ? ' $s.' : ' $s condizioni.';
  void _scegli(String s) => setState(() {
        final prima = stato == null ? '' : _frase(stato!), ora = _frase(s);
        testo.text = prima.isNotEmpty && testo.text.contains(prima) ? testo.text.replaceFirst(prima, ora) : '${testo.text.trimRight()}$ora';
        stato = s;
      });
  @override
  Widget build(BuildContext context) => Pagina(
        titolo: 'Vendi',
        bar: false,
        fondo: Column(children: [
          if (stato == null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Scegli lo stato del capo per completare l’annuncio.', style: t(12, 500, C.testo))),
          Btn('Esporta annuncio Vinted', icon: L.externalLink, onTap: stato == null ? null : () async {
            await js('copy', ['${testo.text}\nPrezzo: €$prezzo']).catchError((_) => '');
            toast('Annuncio copiato: incollalo su Vinted', icon: L.copy);
            js('open', ['https://www.vinted.it/items/new']).ignore();
          }),
          const SizedBox(height: 10),
          Btn('Venduto ad amici', tono: Tono.chiaro, onTap: () => _via(widget.c, '“${widget.c.nome}” venduto ad amici e tolto dal guardaroba')),
        ]),
        children: [
          SizedBox(height: 210, child: CapoImg(widget.c)),
          const SizedBox(height: 12),
          Carta(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Tondo(L.minus, label: 'Meno', s: 42, onTap: () => setState(() => prezzo = prezzo > 1 ? prezzo - 1 : 1)),
            Column(children: [Text('€$prezzo', style: t(32, 700)), Text('Prezzo consigliato', style: t(12, 400, C.testo))]),
            Tondo(L.plus, label: 'Più', s: 42, onTap: () => setState(() => prezzo++)),
          ])),
          etichetta('STATO DEL CAPO'),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final s in stati) ChipX(s, h: 38, on: stato == s, onTap: () => _scegli(s))]),
          etichetta('ANNUNCIO'),
          Carta(child: TextField(controller: testo, maxLines: 4, cursorColor: C.bordeaux, style: t(14), decoration: const InputDecoration.collapsed(hintText: 'Descrizione'))),
        ],
      );
}

class Regala extends StatefulWidget {
  final Capo c;
  const Regala(this.c, {super.key});
  @override
  State<Regala> createState() => _RegalaState();
}

class _RegalaState extends State<Regala> {
  int a = 0;
  late final testo = TextEditingController(text: 'Ciao! Non uso più "${widget.c.nome}", taglia ${widget.c.taglia}. Ti piacerebbe averlo?');
  @override
  Widget build(BuildContext context) => Pagina(
        titolo: 'Regala',
        sotto: 'A chi vuoi proporlo?',
        bar: false,
        fondo: Btn('Invia proposta', icon: L.send, onTap: () async {
          if (a < 2) {
            final chi = a == 0 ? 'a tua sorella' : 'a tua mamma';
            var chiuso = false;
            await foglio<void>(centro: true, (c) => Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 52, height: 52, decoration: const BoxDecoration(color: Color(0xffe6f2f0), shape: BoxShape.circle), child: const Icon(L.circleCheck, size: 28, color: C.teal)),
                  const SizedBox(height: 14),
                  Text('Messaggio inviato!', textAlign: TextAlign.center, style: t(20, 700)),
                  const SizedBox(height: 8),
                  Text('La proposta per “${widget.c.nome}” è stata inviata $chi. Il capo resterà in attesa finché non confermi.', textAlign: TextAlign.center, style: t(14, 400, C.testo)),
                  const SizedBox(height: 20),
                  Btn('Ok', onTap: () {
                    if (chiuso) return;
                    chiuso = true;
                    Navigator.pop(c);
                  }),
                ]));
            _aspetta(widget.c, 'regalo', chi);
            return;
          }
          var r = sim ? 'no' : await js('share', ['Un regalo per te', testo.text, null]).catchError((_) => 'no');
          if (r == 'cancel') return;
          if (r == 'no') js('open', ['https://wa.me/?text=${Uri.encodeComponent(testo.text)}']).ignore();
          _aspetta(widget.c, 'regalo', '');
        }),
        children: [
          SizedBox(height: 190, child: CapoImg(widget.c)),
          const SizedBox(height: 14),
          Row(children: [for (final (i, n) in const ['Sorella', 'Mamma', 'Altri'].indexed) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ChipX(n, h: 42, on: a == i, onTap: () => setState(() => a = i))))]),
          etichetta('MESSAGGIO'),
          Carta(child: TextField(controller: testo, maxLines: 4, cursorColor: C.bordeaux, style: t(14), decoration: const InputDecoration.collapsed(hintText: 'Messaggio'))),
        ],
      );
}

class Dona extends StatefulWidget {
  final Capo c;
  const Dona(this.c, {super.key});
  @override
  State<Dona> createState() => _DonaState();
}

class _DonaState extends State<Dona> {
  int s = 0;
  // Sample data, and the page says so: the map has the real places.
  static const enti = [('Croce Rossa Italiana', 'Via Garibaldi 12', 'Lun–Ven 9:00–17:00', '0,8 km'), ('Caritas', 'Piazza San Marco 3', 'Mar e Gio 15:00–18:00', '1,2 km'), ('Humana People to People', 'Contenitore in Via Verdi 40', 'Sempre aperto', '450 m')];
  @override
  Widget build(BuildContext context) => Pagina(
        titolo: 'Dona',
        sotto: 'Scegli dove portarlo. Indirizzi, orari e distanze sono di esempio: verificali sulla mappa.',
        bar: false,
        fondo: Column(children: [
          Btn('Dona a questo ente', icon: L.handHeart, onTap: () => _aspetta(widget.c, 'dono', 'a ${enti[s].$1}')),
          const SizedBox(height: 10),
          Btn('Apri nella mappa', icon: L.mapPin, tono: Tono.chiaro, onTap: () => js('open', ['https://www.google.com/maps/search/${Uri.encodeComponent('${enti[s].$1} ${app.casa}')}']).ignore()),
        ]),
        children: [
          SizedBox(height: 180, child: CapoImg(widget.c)),
          const SizedBox(height: 14),
          for (final (i, e) in enti.indexed) Padding(padding: const EdgeInsets.only(bottom: 10), child: Carta(on: s == i, onTap: () => setState(() => s = i), child: Row(children: [const Icon(L.mapPin, color: C.bordeaux, size: 20), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(e.$1, style: t(14, 600)), Text(e.$2, style: t(12, 400, C.testo)), Text(e.$3, style: t(12, 400, C.testo))])), const SizedBox(width: 8), Text(e.$4, style: t(12, 600))]))),
        ],
      );
}
