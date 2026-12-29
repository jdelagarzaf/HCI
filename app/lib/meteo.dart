import 'package:flutter/material.dart';
import 'data.dart';
import 'home.dart';
import 'icons.dart';
import 'profilo.dart';
import 'ui.dart';

String testoMeteo(int c) => c == 0 ? 'Sereno' : c <= 2 ? 'Poco nuvoloso' : c == 3 ? 'Coperto' : c <= 48 ? 'Nebbia' : c <= 57 ? 'Pioviggine' : c <= 67 || (c >= 80 && c <= 82) ? 'Pioggia' : c <= 86 ? 'Neve' : 'Temporale';

String consiglio(Meteo m) => [
      m.percepita < 6 ? 'Serve un capo pesante.' : m.percepita < 14 ? 'Meglio uno strato in più.' : m.percepita < 22 ? 'Basta uno strato leggero.' : 'Scegli tessuti freschi.',
      if (m.pioggiaOggi >= 50) 'Probabile pioggia: scarpe chiuse.',
    ].join(' ');

class PaginaMeteo extends StatefulWidget {
  const PaginaMeteo({super.key});
  @override
  State<PaginaMeteo> createState() => _PaginaMeteoState();
}

class _PaginaMeteoState extends State<PaginaMeteo> {
  @override
  void initState() {
    super.initState();
    app.aggiornaMeteo().ignore();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (_, _) {
          final m = app.meteo, g = m.giorni;
          final lo = g.fold(99, (a, x) => x.min < a ? x.min : a), hi = g.fold(-99, (a, x) => x.max > a ? x.max : a), sp = (hi - lo).clamp(1, 99);
          return Pagina(
            titolo: 'Meteo',
            sotto: m.vero || !m.noto ? null : 'Sei offline: ultimo aggiornamento salvato',
            bar: false,
            children: [
              if (!m.noto) ...[
                const SizedBox(height: 60),
                const Icon(L.cloudSun, size: 54, color: C.bordeaux),
                Padding(padding: const EdgeInsets.all(18), child: Text('Meteo non raggiungibile. Controlla la connessione.', textAlign: TextAlign.center, style: t(15, 400, C.testo))),
                Btn('Riprova', onTap: () => app.aggiornaMeteo()),
              ] else ...[
                In(
                  child: Column(children: [
                    Icon(iconaMeteo(m.ore.first.code, m.ore.first.notte), size: 54, color: C.bordeaux),
                    Text('${m.ora}°', style: t(68, 600).copyWith(height: 1.15)),
                    Text('${testoMeteo(m.ore.first.code)} · ${m.casa}', textAlign: TextAlign.center, style: t(16, 600)),
                    const SizedBox(height: 4),
                    Text('Percepiti ${m.percepita}° · vento ${m.vento} km/h · umidità ${m.umidita}%', textAlign: TextAlign.center, style: t(13, 400, C.testo)),
                  ]),
                ),
                const SizedBox(height: 18),
                In(i: 1, child: Carta(on: true, child: Text(consiglio(m), textAlign: TextAlign.center, style: t(15, 600)))),
                const SizedBox(height: 12),
                In(
                  i: 2,
                  child: SizedBox(
                    height: 116,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final (i, x) in m.ore.indexed)
                          SizedBox(
                            width: 56,
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Text(i == 0 ? 'Ora' : '${x.ora}', style: t(13, i == 0 ? 700 : 500, C.testo)),
                              const SizedBox(height: 7),
                              Icon(iconaMeteo(x.code, x.notte), size: 22, color: C.bordeaux),
                              const SizedBox(height: 5),
                              Text('${x.temp}°', style: t(15, 700)),
                              Text(x.pioggia >= 10 ? '${x.pioggia}%' : '', style: t(11, 600, C.bordeaux)),
                            ]),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                In(
                  i: 3,
                  child: Carta(
                    child: Column(children: [
                      for (final (i, x) in g.indexed)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(children: [
                            SizedBox(width: 44, child: Text(i == 0 ? 'Oggi' : const ['Lun', 'Mar', 'Mer', 'Gio', 'Ven', 'Sab', 'Dom'][x.giorno.weekday - 1], style: t(14, 600))),
                            Icon(iconaMeteo(x.code, false), size: 20, color: C.bordeaux),
                            SizedBox(width: 42, child: Text(x.pioggia >= 10 ? '${x.pioggia}%' : '', textAlign: TextAlign.center, style: t(11, 600, C.bordeaux))),
                            SizedBox(width: 32, child: Text('${x.min}°', textAlign: TextAlign.right, style: t(14, 500, C.testo))),
                            const SizedBox(width: 9),
                            Expanded(
                              child: LayoutBuilder(
                                builder: (_, k) => Stack(children: [
                                  Container(height: 6, decoration: BoxDecoration(color: C.bordo, borderRadius: BorderRadius.circular(3))),
                                  Container(margin: EdgeInsets.only(left: (x.min - lo) / sp * k.maxWidth * .9), width: k.maxWidth * (.1 + .9 * (x.max - x.min) / sp), height: 6, decoration: BoxDecoration(color: C.bordeaux, borderRadius: BorderRadius.circular(3))),
                                ]),
                              ),
                            ),
                            SizedBox(width: 38, child: Text('${x.max}°', textAlign: TextAlign.right, style: t(14, 700))),
                          ]),
                        ),
                    ]),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Btn('La mia posizione', icon: L.locateFixed, tono: Tono.chiaro, onTap: () => posizione())),
                const SizedBox(width: 10),
                Expanded(child: Btn('Cambia città', icon: L.mapPin, tono: Tono.chiaro, onTap: () => aggiungiCitta())),
              ]),
              Padding(padding: const EdgeInsets.all(14), child: Text('Dati Open-Meteo.com, CC BY 4.0', textAlign: TextAlign.center, style: t(11, 400, C.testo))),
            ],
          );
        },
      );
}
