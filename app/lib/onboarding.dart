import 'dart:math';
import 'package:flutter/material.dart';
import 'aggiungi.dart';
import 'data.dart';
import 'icons.dart';
import 'js.dart';
import 'main.dart';
import 'profilo.dart';
import 'ui.dart';

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100))..forward().then((_) => mounted ? nav.currentState!.pushReplacement(PageRouteBuilder(settings: const RouteSettings(name: 'full'), transitionDuration: const Duration(milliseconds: 600), pageBuilder: (_, _, _) => const Benvenuto(), transitionsBuilder: (_, a, _, w) => FadeTransition(opacity: a, child: w))) : null);
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
        color: C.bg,
        child: AnimatedBuilder(
          animation: a,
          builder: (_, w) => CustomPaint(painter: _Filo(Curves.easeInOutCubic.transform((a.value / .85).clamp(0, 1))), child: Opacity(opacity: (a.value * 3).clamp(0, 1), child: w)),
          child: const Center(child: Hero(tag: 'logo', child: Logo(w: 230))),
        ),
      );
}

class _Filo extends CustomPainter {
  final double v;
  _Filo(this.v);
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 402, s.height / 874);
    final p = Path()..moveTo(0, 707)..cubicTo(60, 700, 130, 660, 102, 610)..cubicTo(80, 570, 20, 575, 27, 520)..cubicTo(34, 470, 150, 500, 220, 495)..cubicTo(300, 490, 350, 470, 402, 430);
    final m = p.computeMetrics().first, paint = Paint()..color = C.bordeaux..style = PaintingStyle.stroke..strokeWidth = 2.2..strokeCap = StrokeCap.round;
    for (var d = 0.0; d < m.length * v; d += 17) {
      c.drawPath(m.extractPath(d, min(d + 10, m.length * v)), paint);
    }
  }

  @override
  bool shouldRepaint(_Filo o) => o.v != v;
}

class Benvenuto extends StatelessWidget {
  const Benvenuto({super.key});
  @override
  Widget build(BuildContext context) => Pagina(
        indietro_: false,
        profilo: false,
        bar: false,
        fondo: Column(children: [
          In(i: 5, child: Btn('Crea un account', onTap: () => go(const Accesso(nuovo: true), bar: false))),
          const SizedBox(height: 10),
          In(i: 6, child: Btn('Ho già un account', tono: Tono.vuoto, onTap: () => go(const Accesso(nuovo: false), bar: false))),
        ]),
        body: Column(children: [
          const Hero(tag: 'logo', child: Logo(w: 170)),
          Expanded(child: In(i: 1, da: .85, child: Stack(alignment: Alignment.center, children: [const CustomPaint(size: Size(260, 370), painter: BlobPainter()), Padding(padding: const EdgeInsets.all(26), child: Image.asset('assets/outfit/oggi.webp', fit: BoxFit.contain))]))),
          In(i: 3, child: Text('Il tuo armadio,\npronto ogni mattina', textAlign: TextAlign.center, style: t(28, 700).copyWith(height: 1.15))),
          In(i: 4, child: Padding(padding: const EdgeInsets.fromLTRB(40, 10, 40, 14), child: Text('Fotografa i tuoi capi: Relook crea l’outfit giusto per dove vai e per il meteo.', textAlign: TextAlign.center, style: t(14, 400, C.testo)))),
        ]),
      );
}

/// Prototype sign-in: name and email stay on the device, the password is never stored or sent.
class Accesso extends StatefulWidget {
  final bool nuovo;
  const Accesso({super.key, required this.nuovo});
  @override
  State<Accesso> createState() => _AccessoState();
}

class _AccessoState extends State<Accesso> {
  final nome = TextEditingController(text: app.nome), mail = TextEditingController(text: app.email), pw = TextEditingController();
  bool vedi = false, ok = false;
  String err = '';

  void _entra() {
    if (widget.nuovo && nome.text.trim().isEmpty) return setState(() => err = 'Come ti chiami?');
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(mail.text.trim())) return setState(() => err = 'Controlla l’indirizzo email.');
    if (pw.text.length < 8) return setState(() => err = 'La password ha almeno 8 caratteri.');
    if (widget.nuovo && !ok) return setState(() => err = 'Accetta termini e privacy per continuare.');
    pw.clear();
    app.act(() {
      app.email = mail.text.trim();
      if (nome.text.trim().isNotEmpty) app.nome = nome.text.trim();
    });
    widget.nuovo ? go(const Setup(), bar: false, replace: true) : entra();
  }

  @override
  Widget build(BuildContext context) => Pagina(
        titolo: widget.nuovo ? 'Crea il tuo account' : 'Accedi a Relook',
        sotto: widget.nuovo ? null : 'Ritrova il tuo guardaroba e i tuoi outfit.',
        profilo: false,
        bar: false,
        children: [
          if (widget.nuovo) ...[Campo(nome, 'Nome', icon: L.userRound, auto: const [AutofillHints.givenName]), const SizedBox(height: 14), Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text('Sesso · facoltativo, serve per i suggerimenti', style: t(12, 400, C.testo))), sceltaSesso(() => setState(() {})), const SizedBox(height: 14)],
          Campo(mail, 'Email', icon: L.mail, tipo: TextInputType.emailAddress, auto: const [AutofillHints.email]),
          const SizedBox(height: 10),
          Campo(pw, widget.nuovo ? 'Password · almeno 8 caratteri' : 'Password', icon: L.lock, pwd: !vedi, onSubmit: (_) => _entra(), coda: Tap(label: 'Mostra password', onTap: () => setState(() => vedi = !vedi), child: Icon(vedi ? L.eyeOff : L.eye, size: 18, color: C.bordeaux))),
          if (widget.nuovo) Padding(padding: const EdgeInsets.only(top: 16), child: Tap(scala: .98, onTap: () => setState(() => ok = !ok), child: Row(children: [Spunta(ok), const SizedBox(width: 12), Expanded(child: Text('Accetto i Termini e l’informativa sulla privacy', style: t(13)))])))
          else Align(alignment: Alignment.centerRight, child: Tap(onTap: () => conferma('Password dimenticata?', 'Relook è un prototipo senza server: qualsiasi password di 8 caratteri va bene su questo dispositivo.', 'Ho capito', no: 'Chiudi'), child: Padding(padding: const EdgeInsets.all(10), child: Text('Password dimenticata?', style: t(13, 600, C.bordeaux))))),
          AnimatedSize(duration: const Duration(milliseconds: 240), child: err.isEmpty ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(top: 12), child: Text(err, textAlign: TextAlign.center, style: t(13, 600, C.bordeaux)))),
          const SizedBox(height: 16),
          Btn(widget.nuovo ? 'Crea account' : 'Accedi', onTap: _entra),
          Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text('oppure', textAlign: TextAlign.center, style: t(12, 400, C.testo))),
          Btn('Continua come ospite', icon: L.arrowRight, tono: Tono.vuoto, onTap: () => widget.nuovo ? go(const Setup(), bar: false, replace: true) : entra()),
          const SizedBox(height: 16),
          Text('Prototipo: l’account esiste solo su questo dispositivo e la password non viene salvata. Non usare una password vera.', textAlign: TextAlign.center, style: t(12, 400, C.testo)),
          Tap(onTap: () => go(Accesso(nuovo: !widget.nuovo), bar: false, replace: true), child: Padding(padding: const EdgeInsets.all(14), child: Text(widget.nuovo ? 'Hai già un account? Accedi' : 'Non hai un account? Registrati', textAlign: TextAlign.center, style: t(13, 700, C.bordeaux)))),
        ],
      );
}

void entra() {
  app.act(() => app.avviato = true);
  tab.value = 0;
  nav.currentState!.pushAndRemoveUntil(PageRouteBuilder(settings: const RouteSettings(name: 'bar'), transitionDuration: const Duration(milliseconds: 700), pageBuilder: (_, _, _) => const Radice(), transitionsBuilder: (_, a, _, w) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 1.06, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: w))), (_) => false);
}

class Setup extends StatefulWidget {
  const Setup({super.key});
  @override
  State<Setup> createState() => _SetupState();
}

class _SetupState extends State<Setup> {
  int p = 0;
  bool avanti = true;
  static const tit = ['Quanti anni hai?', 'Da quale guardaroba parti?', 'Dove vai di solito?', 'Che stile ti somiglia?', 'I colori che ami', 'La tua stagione', 'Le tue taglie', 'Casa, meteo e avvisi', 'Carica i tuoi capi'];
  static const sot = ['Facoltativo: aiuta Relook AI a darti consigli adatti.', 'Puoi cambiare idea in ogni momento dalle Impostazioni.', 'Scegli tutte le occasioni per cui ti vesti.', 'Puoi sceglierne più di uno.', 'Li useremo più spesso nei tuoi outfit.', 'Se la conosci, i consigli seguiranno la tua palette.', 'Scegline anche più di una per categoria.', 'Decidi tu cosa può usare Relook.', 'Comincia da 5 o 6 capi che usi spesso.\nCategoria, colore e stagione li riconosciamo noi.'];
  bool get _ultimo => p == tit.length - 1;
  void _s() => setState(() {});
  void _vai(int d) {
    if (p == 2 && app.posti.any(occasioni.contains)) app.occ = app.occasioniMie.first; // the home opens on a place they really go to
    app.save();
    if (p + d >= tit.length) return entra();
    if (p + d < 0) return indietro();
    setState(() {
      avanti = d > 0;
      p += d;
    });
  }

  static const _posti = [('Università', 'Università', L.graduationCap), ('Ufficio', 'Ufficio', L.briefcase), ('Serata', 'Serata', L.moon), ('Sport', 'Sport', L.dumbbell), ('Aperitivo', 'Aperitivo', L.martini), ('Viaggi', 'Viaggio', L.luggage), ('Cerimonie', 'Cerimonia', L.sparkles), ('Casa', 'Casa', L.house)];
  Widget _passo() => switch (p) {
        0 => sceltaEta(_s),
        1 => Column(children: [
            for (final (v, ic, a, b) in [(true, L.shirt, 'Guardaroba demo', 'Più di ${app.uomo ? 60 : 100} capi già pronti, per provare subito outfit e 3D'), (false, L.camera, 'Parto da zero', 'Armadio vuoto: aggiungi solo i tuoi capi')])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SceltaCard(
                  label: a,
                  pad: const EdgeInsets.fromLTRB(18, 24, 40, 24),
                  on: app.esempio == v,
                  onTap: () => app.esempio == v ? null : setState(() => app.act(v ? app.caricaEsempio : app.togliEsempio)),
                  child: Row(children: [Icon(ic, size: 26, color: C.bordeaux), const SizedBox(width: 16), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: t(16, 700)), const SizedBox(height: 3), Text(b, style: t(12.5, 400, C.testo))]))]),
                ),
              ),
          ]),
        2 => LayoutBuilder(
            builder: (_, k) => Wrap(spacing: 10, runSpacing: 12, children: [
              for (final (i, (n, id, ic)) in _posti.indexed) SizedBox(width: (k.maxWidth - 10.5) / 2, child: In(i: i, child: Scelta(n, icon: ic, on: app.posti.contains(id), onTap: () => setState(() => app.posti.contains(id) ? app.posti.remove(id) : app.posti.add(id))))),
            ]),
          ),
        3 => scegliStili(app.stili, _s),
        4 => scegliColori(app.colori, _s),
        5 => Column(children: [
            scegliStagione(app.stagione, (v) => setState(() => app.stagione = v)),
            const SizedBox(height: 6),
            Btn('Scoprila con una foto', icon: L.camera, tono: Tono.chiaro, onTap: () => go<String>(const ScopriStagione(), bar: false).then((v) => v != null && mounted ? setState(() => app.stagione = v) : null)),
            const SizedBox(height: 10),
            Btn('Non la so, la scoprirò dopo', tono: Tono.chiaro, onTap: () {
              app.stagione = '';
              _vai(1);
            }),
          ]),
        6 => sceltaTaglie(_s),
        7 => ListenableBuilder(listenable: app, builder: (_, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(left: 4, bottom: 6), child: Text('La tua città', style: t(12, 400, C.testo))),
              Tap(scala: .98, label: 'Cerca la tua città', onTap: aggiungiCitta, child: Container(height: 50, padding: const EdgeInsets.symmetric(horizontal: 18), decoration: BoxDecoration(color: C.crema, borderRadius: BorderRadius.circular(25), border: Border.all(color: C.scuro.withValues(alpha: .22))), child: Row(children: [const Icon(L.mapPin, size: 20, color: C.bordeaux), const SizedBox(width: 12), Expanded(child: Text(app.casa.isEmpty ? 'Cerca una città' : app.casa, style: t(14, app.casa.isEmpty ? 400 : 500, app.casa.isEmpty ? C.testo : C.scuro))), Text(app.casa.isEmpty ? '' : app.meteo.noto ? '${app.meteo.ora}°' : 'Cambia', style: t(14, 600, C.bordeaux))]))),
              const SizedBox(height: 20),
              _avviso(L.mapPin, 'Usa la mia posizione', 'Per scegliere l’outfit in base al meteo', app.casaAuto, () => app.casaAuto ? app.act(() => app.casaAuto = false) : posizione()),
              const SizedBox(height: 10),
              _avviso(L.bell, 'Outfit del mattino', 'Una notifica ogni giorno alle ${app.oraMattina}', app.notMattina, () async {
                final v = app.notMattina;
                if (!v) await js('notifyAsk').catchError((_) => '');
                app.act(() => app.notMattina = !v);
              }),
              const SizedBox(height: 10),
              sliderFreddo(_s),
            ])),
        _ => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            riga2(L.camera, 'Fotografa i capi', 'Tanti insieme o uno alla volta', () => go(const CaricaCapi(), bar: false)),
            riga2(L.images, 'Scegli dalla galleria', 'Li separo e riconosco io', () async {
              final s = await js('pick', [false]);
              if (s.isNotEmpty) go(Riconosco(s, multi: true, onFatto: (l) => _salvaTutti(l)), bar: false);
            }),
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              decoration: BoxDecoration(color: C.giallo, borderRadius: BorderRadius.circular(22)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [const Icon(L.lightbulb, size: 20, color: C.scuro), const SizedBox(width: 8), Expanded(child: Text('Per un riconoscimento migliore', style: t(14, 600)))]),
                const SizedBox(height: 4),
                for (final x in const ['Capi separati, che si vedano bene', 'Sfondo chiaro e senza altri oggetti', 'Luce naturale']) Text('•  $x', style: t(12, 400)),
              ]),
            ),
            const SizedBox(height: 10),
            Text(app.esempio ? 'Intanto trovi il guardaroba demo, che puoi togliere dalle Impostazioni.' : 'Per i primi outfit bastano un sopra e un sotto, meglio se con un paio di scarpe.', textAlign: TextAlign.center, style: t(12, 400, C.testo)),
          ]),
      };

  @override
  Widget build(BuildContext context) => Pagina(
        profilo: false,
        bar: false,
        onBack: () => _vai(-1),
        azione: Row(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(borderRadius: BorderRadius.circular(3), child: Container(width: 256, height: 6, color: C.scuro.withValues(alpha: .12), child: TweenAnimationBuilder(tween: Tween(end: (p + 1) / tit.length), duration: const Duration(milliseconds: 620), curve: mollaDolce, builder: (_, v, _) => FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: v.clamp(0.0, 1.0), child: const ColoredBox(color: C.bordeaux))))),
          SizedBox(width: 56, child: _ultimo ? null : Tap(onTap: () => _vai(1), child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('Salta', textAlign: TextAlign.right, style: t(14, 600, C.bordeaux))))),
        ]),
        fondo: Btn(_ultimo ? 'Lo faccio dopo' : 'Continua', tono: _ultimo ? Tono.chiaro : Tono.pieno, onTap: () => _vai(1)),
        children: [
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 480),
            layoutBuilder: (c, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?c]),
            transitionBuilder: (w, a) {
              final entra = w.key == ValueKey(p);
              return FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: Offset((entra == avanti ? 1 : -1) * .35, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: w));
            },
            child: Column(key: ValueKey(p), crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(tit[p], textAlign: TextAlign.center, style: titolo), const SizedBox(height: 4), Text(sot[p], textAlign: TextAlign.center, style: t(13, 400, C.testo)), const SizedBox(height: 20), _passo()]),
          ),
        ],
      );
}

Widget _avviso(IconData i, String a, String b, bool on, VoidCallback f) => Tap(
      scala: .98,
      label: a,
      onTap: f,
      child: Container(
        height: 84,
        padding: const EdgeInsets.symmetric(horizontal: 17),
        decoration: BoxDecoration(color: C.crema, borderRadius: BorderRadius.circular(22), border: Border.all(color: C.scuro.withValues(alpha: .22))),
        child: Row(children: [
          Icon(i, size: 21, color: C.bordeaux),
          const SizedBox(width: 15),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: t(14, 600)), const SizedBox(height: 3), Text(b, style: t(12, 400, C.testo))])),
          Interruttore(on),
        ]),
      ),
    );

Widget riga2(IconData i, String a, String b, VoidCallback f) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Carta(pad: const EdgeInsets.all(20), onTap: f, child: Row(children: [Container(width: 56, height: 56, decoration: const BoxDecoration(color: C.bordeaux, shape: BoxShape.circle), child: Icon(i, color: C.crema, size: 25)), const SizedBox(width: 16), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: t(16, 700)), Text(b, style: t(12.5, 400, C.testo))])), const Icon(L.chevronRight, color: C.bordeaux, size: 18)])));

void _salvaTutti(List<(Capo, String)> l) {
  salvaCapi(l);
  go(Preparo(l.length), bar: false, replace: true);
}

class CaricaCapi extends StatefulWidget {
  const CaricaCapi({super.key});
  @override
  State<CaricaCapi> createState() => _CaricaCapiState();
}

class _CaricaCapiState extends State<CaricaCapi> {
  bool multi = true;
  @override
  Widget build(BuildContext context) => PaginaCamera(
        'Fotografa i capi',
        multi ? 'Stendili ben separati su uno sfondo uniforme.' : 'Inquadra un capo intero.',
        sopra: quanti(multi, (v) => setState(() => multi = v)),
        onFoto: (s) => go(Riconosco(s, multi: multi, onFatto: _salvaTutti), bar: false, replace: true),
      );
}

class Preparo extends StatefulWidget {
  final int n;
  const Preparo(this.n, {super.key});
  @override
  State<Preparo> createState() => _PreparoState();
}

class _PreparoState extends State<Preparo> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000))
    ..forward().then((_) => mounted ? go(Fatto('Tutto pronto!', widget.n == 1 ? 'Ho aggiunto 1 capo al tuo guardaroba.' : 'Ho aggiunto ${widget.n} capi al tuo guardaroba.', azioni: [const Btn('Vai alla Home', onTap: entra), Btn('Aggiungi un capo', tono: Tono.chiaro, onTap: () => go(const CaricaCapi(), bar: false, replace: true))]), bar: false, replace: true) : null);
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Pagina(titolo: 'Prepariamo il tuo armadio', profilo: false, bar: false, children: [
        const SizedBox(height: 40),
        AnimatedBuilder(animation: a, builder: (_, _) => Column(children: [for (final (i, s) in const ['Salvo i capi', 'Leggo il meteo', 'Applico i tuoi gusti', 'Creo i primi outfit'].indexed) Padding(padding: const EdgeInsets.only(bottom: 12), child: Carta(child: Row(children: [Spunta(a.value > (i + .8) / 4), const SizedBox(width: 14), Text(s, style: t(15, 600))])))])),
      ]);
}
