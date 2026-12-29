import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'js.dart';
import 'seed.dart';

const categorie = ['Giacche e Cappotti', 'Pantaloni e Gonne', 'T-shirt e Top', 'Maglioni e Felpe', 'Calzature', 'Borse e accessori', 'Vestiti', 'Camicie e polo'];
const catCover = ['giacca_denim', 'jeans_chiari', 'tshirt_bianca', 'maglione_panna', 'sneakers_blu', 'borsa_gialla', 'abito_rosso', 'camicia_azzurra'];
const stagioni = ['Primavera', 'Estate', 'Autunno', 'Inverno'];
const occasioni = ['Università', 'Ufficio', 'Serata', 'Sport', 'Aperitivo', 'Festa', 'Viaggio', 'Cerimonia'];
const fasceEta = ['Meno di 18', '18-24', '25-34', '35-44', '45-54', '55 o più'];
const dresscode = ['Casual', 'Elegante', 'Formale', 'Sportivo'];
const _occK = 'UOSPAFVC', _drK = 'cefs', _stK = 'PEAI';
const giorno = 86400000;

class Capo {
  String id, nome, pk, hex, casa, taglia, brand;
  int cat, volte, usi, ultimo; // usi = wears since last wash; ultimo = last worn (epoch ms, 0 = never)
  List<String> stag, occ, dress, tag;
  bool salvato, lavare, deposito, foto;
  Capo({required this.id, required this.nome, required this.cat, this.pk = 'tee', this.hex = 'cccccc', this.casa = '', this.taglia = 'M', this.brand = '', this.volte = 0, this.usi = 0, this.ultimo = 0, List<String>? stag, List<String>? occ, List<String>? dress, List<String>? tag, this.salvato = false, this.lavare = false, this.deposito = false, this.foto = false})
      : stag = stag ?? [], occ = occ ?? [], dress = dress ?? [], tag = tag ?? [];
  factory Capo.from(Map m) => Capo(id: m['id'], nome: m['n'], cat: m['c'], pk: m['pk'], hex: m['hx'], casa: m['ca'], taglia: m['t'], brand: m['b'] ?? '', volte: m['v'], usi: m['u'], ultimo: m['l'], stag: [...m['s']], occ: [...m['o']], dress: [...m['d']], tag: [...m['tg']], salvato: m['sv'], lavare: m['lv'], deposito: m['dp'], foto: m['f']);
  Map toJson() => {'id': id, 'n': nome, 'c': cat, 'pk': pk, 'hx': hex, 'ca': casa, 't': taglia, 'b': brand, 'v': volte, 'u': usi, 'l': ultimo, 's': stag, 'o': occ, 'd': dress, 'tg': tag, 'sv': salvato, 'lv': lavare, 'dp': deposito, 'f': foto};
  int get fermoGiorni => ultimo == 0 ? 0 : (DateTime.now().millisecondsSinceEpoch - ultimo) ~/ giorno;
  String get slot => switch (cat) { 0 => 'fuori', 1 => 'sotto', 4 => 'scarpe', 6 => 'abito', 5 => pk == 'hat' ? 'testa' : 'borsa', _ => 'sopra' };
  String get ultimoTxt {
    if (ultimo == 0) return 'mai';
    final g = fermoGiorni;
    if (g < 1) return 'oggi';
    if (g < 2) return 'ieri';
    if (g < 14) return '$g giorni fa';
    if (g < 60) return '${g ~/ 7} settimane fa';
    if (g < 365) return '${g ~/ 30} mesi fa';
    return '1 anno fa';
  }
  String get fermoTxt {
    final m = fermoGiorni ~/ 30;
    if (m < 12) return m == 1 ? '1 mese' : '$m mesi';
    return m == 12 ? '1 anno' : '${m ~/ 12} anno e ${m % 12} mesi';
  }
}

/// Presets whose photo shows other garments than the listed ones: they are drawn from their pieces, also when already saved on the device.
const _fotoDiverse = {'weekend', 'softblue', 'denim', 'uni_sport', 'blazer', 'cognac', 'uff_eleg', 'uff_form', 'aperitivo', 'ser_eleg', 'ser_form', 'spo_eleg', 'spo_sport', 'look1', 'look4'};

class Outfit {
  String id, nome, occ, dress;
  String? img; // photo of the untouched preset; null = drawn from its pieces
  List<String> capi;
  List<String> tag;
  bool mio, pref;
  Outfit({required this.id, required this.nome, required this.occ, this.dress = 'Casual', this.img, required this.capi, List<String>? tag, this.mio = false, this.pref = false}) : tag = tag ?? [];
  factory Outfit.from(Map m) => Outfit(id: m['id'], nome: m['n'], occ: m['o'], dress: m['d'], img: _fotoDiverse.contains(m['i']) ? null : m['i'], capi: [...m['c']], tag: [...m['tg']], mio: m['m'], pref: m['p']);
  Map toJson() => {'id': id, 'n': nome, 'o': occ, 'd': dress, 'i': img, 'c': capi, 'tg': tag, 'm': mio, 'p': pref};
  Outfit copy({String? id}) => Outfit.from(jsonDecode(jsonEncode(toJson())))..id = id ?? this.id;
}

class Casa {
  String nome, desc;
  double lat, lon;
  Casa(this.nome, this.desc, this.lat, this.lon);
  factory Casa.from(Map m) => Casa(m['n'], m['d'], m['a'] * 1.0, m['o'] * 1.0);
  Map toJson() => {'n': nome, 'd': desc, 'a': lat, 'o': lon};
}

/// Shop item: not owned until bought.
class Prodotto {
  final String id, nome, brand, capo;
  final double prezzo;
  final String? img;
  final List<String> pezzi;
  final String foto, url; // photo and page on the shop's site
  final List<Prodotto> articoli; // a complete look: the single products to buy
  const Prodotto(this.id, this.nome, this.brand, this.prezzo, this.capo, {this.img, this.pezzi = const [], this.foto = '', this.url = '', this.articoli = const []});
  String get euro => '€${prezzo.toStringAsFixed(prezzo % 1 == 0 ? 0 : 2).replaceAll('.', ',')}';
}

/// Real products from the public catalogues of the shops (photos stay on their servers). Prices read on 29/12/2026.
/// `capo` and `pezzi` are the closest demo garments: the 3D room and the try-on use those.
const negozio = [
  Prodotto('p_trench', 'Trench cammello', 'Laagam', 71.98, 'trench', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/2-PRAGUE-CAMEL-TRENCH_jpg.jpg?width=500', url: 'https://laagam.com/products/prague-camel-trench'),
  Prodotto('p_borsa', 'Borsa gialla', 'Alohas', 245, 'borsa_gialla', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/vera-studs-patent-pale-yellow-leather-bag-6.jpg?width=500', url: 'https://alohas.com/products/vera-studs-patent-pale-yellow-leather-bag'),
  Prodotto('p_polo', 'Polo verde', 'Ecoalf', 89.9, 'polo_verde', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCMGAPOPATRI0845W25-424_10325.jpg?width=500', url: 'https://ecoalf.com/products/patrick-polo-man-asteroid-aw25'),
  Prodotto('p_sneakers', 'Sneakers rosa', 'Superga', 75, 'sneakers_rosa', foto: 'https://cdn.shopify.com/s/files/1/0653/4224/3073/files/UBS000010___AX5_46ae50ef-3434-49c5-bfc3-c61c3f303e85.jpg?width=500', url: 'https://www.superga.com/products/le-superga-unisex-2750-cotu-classic-pink-lilac-favorio-s000010-ax5'),
  Prodotto('p_gonna', 'Gonna denim', 'Alohas', 72.5, 'gonna_denim', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/Carmina-Light-Blue-Denim-Skirt-1.jpg?width=500', url: 'https://alohas.com/products/carmina-light-blue-denim-skirt'),
  Prodotto('p_plisse', 'Gonna lunga bianca', 'Laagam', 55.97, 'gonna_bianca', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/LILA-WHITE-MIDI-SKIRT-4M.jpg?width=500', url: 'https://laagam.com/products/lila-white-midi-skirt'),
];
const negozioLook = [
  Prodotto('l_trench', 'Trench e denim', 'Laagam · Colorful Standard · Alohas', 354.98, '', img: 'lezione', pezzi: ['trench_corto', 'maglione_panna', 'denim_indaco', 'stivaletti_cuoio'], articoli: [
    Prodotto('l_trench_0', 'Trench cammello', 'Laagam', 71.98, '', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/2-PRAGUE-CAMEL-TRENCH_jpg.jpg?width=500', url: 'https://laagam.com/products/prague-camel-trench'),
    Prodotto('l_trench_1', 'Maglione merino', 'Colorful Standard', 105, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS5083_Male_ClassicMerinoWoolCrew-IvoryWhite_2_22f80f87-3a05-4eba-8085-df5ed024d828.jpg?width=500', url: 'https://colorfulstandard.com/products/merino-wool-crew-crewneck-ivory-white-male'),
    Prodotto('l_trench_2', 'Jeans indaco', 'Alohas', 62.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/E-COM-5-7_0849fbda-20ef-48a3-8028-dd7ca55298e0.jpg?width=500', url: 'https://alohas.com/products/magda-indigo-denim-trousers'),
    Prodotto('l_trench_3', 'Mocassini marroni', 'Alohas', 115.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/aven-patent-brown-leather-loafers-6.jpg?width=500', url: 'https://alohas.com/products/aven-patent-brown-leather-loafers'),
  ]),
  Prodotto('l_oliva', 'Giacca verde e crema', 'Laagam · Colorful Standard · Alohas', 460.15, '', img: 'weekend', pezzi: ['piumino_verde', 'maglione_panna', 'pantaloni_neri', 'mocassini_neri'], articoli: [
    Prodotto('l_oliva_0', 'Giacca verde', 'Laagam', 149.95, '', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/IMG_8530_2.png?width=500', url: 'https://laagam.com/products/lorette-khaki-serge-jacket'),
    Prodotto('l_oliva_1', 'T-shirt bianca', 'Colorful Standard', 50, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS1021_Heavy-Organic-Boxy-Tee_OpticalWhite_1.jpg?width=500', url: 'https://colorfulstandard.com/products/heavy-organic-boxy-tee-optical-white-male'),
    Prodotto('l_oliva_2', 'Pantaloni crema', 'Laagam', 119.95, '', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/FW26_Laagam_ecomm_00017.jpg?width=500', url: 'https://laagam.com/products/noosa-ecru-pants'),
    Prodotto('l_oliva_3', 'Mocassini neri', 'Alohas', 140.25, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/aven-nappa-black-leather-loafers-2.jpg?width=500', url: 'https://alohas.com/products/aven-nappa-black-leather-loafers'),
  ]),
  Prodotto('l_cardigan', 'Cardigan e gonna midi', 'Armedangels · Laagam · Alohas', 321.37, '', img: 'softblue', pezzi: ['camicia_azzurra', 'gonna_plisse', 'mocassini_bordeaux'], articoli: [
    Prodotto('l_cardigan_0', 'Cardigan panna', 'Armedangels', 149.9, '', foto: 'https://cdn.shopify.com/s/files/1/0915/0850/6949/files/30009225-3976_101.jpg?width=500', url: 'https://armedangels.com/products/cotton-vanise-knit-cardigan'),
    Prodotto('l_cardigan_1', 'Gonna midi bianca', 'Laagam', 55.97, '', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/LILA-WHITE-MIDI-SKIRT-4M.jpg?width=500', url: 'https://laagam.com/products/lila-white-midi-skirt'),
    Prodotto('l_cardigan_2', 'Mocassini marroni', 'Alohas', 115.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/aven-patent-brown-leather-loafers-6.jpg?width=500', url: 'https://alohas.com/products/aven-patent-brown-leather-loafers'),
  ]),
  Prodotto('l_denim', 'Denim e pantaloni écru', 'Laagam · Colorful Standard · Thinking Mu · Superga', 384.85, '', img: 'denim', pezzi: ['giacca_denim', 'tshirt_bianca', 'pantaloni_bianchi', 'mocassini_marroni'], articoli: [
    Prodotto('l_denim_0', 'Giacca di jeans', 'Laagam', 139.95, '', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/DALSTON_INDIGO_DENIM_JACKET_M3.jpg?width=500', url: 'https://laagam.com/products/dalston-indigo-denim-jacket'),
    Prodotto('l_denim_1', 'T-shirt bianca', 'Colorful Standard', 50, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS1021_Heavy-Organic-Boxy-Tee_OpticalWhite_1.jpg?width=500', url: 'https://colorfulstandard.com/products/heavy-organic-boxy-tee-optical-white-male'),
    Prodotto('l_denim_2', 'Pantaloni écru', 'Thinking Mu', 64.9, '', foto: 'https://cdn.shopify.com/s/files/1/0578/8001/8989/files/WPT00139-1.jpg?width=500', url: 'https://thinkingmu.com/products/pantalon-crudo-theresa'),
    Prodotto('l_denim_3', 'Mocassini camoscio', 'Superga', 130, '', foto: 'https://cdn.shopify.com/s/files/1/0653/4224/3073/files/UBS7144NW___APP_25cff57d-98f9-4e07-98f9-d28a8a56336f.jpg?width=500', url: 'https://www.superga.com/products/moc-woman-3110-mocassino-suede-total-dk-chocolate-s7144nw-no-team-app'),
  ]),
  Prodotto('l_blazer', 'Completo a quadri', 'Alohas', 390.50, '', img: 'blazer', pezzi: ['blazer_antracite', 'maglione_bordeaux', 'cargo_verde', 'sneakers_bianche'], articoli: [
    Prodotto('l_blazer_0', 'Blazer a quadri', 'Alohas', 162.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/nagano-checks-brown-blazer-blazers-alohas-176025.jpg?width=500', url: 'https://alohas.com/products/nagano-checks-brown-blazer'),
    Prodotto('l_blazer_1', 'Pantaloni a quadri', 'Alohas', 112.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/kathy-checks-brown-pants-trousers-alohas-431815.jpg?width=500', url: 'https://alohas.com/products/kathy-checks-brown-pants'),
    Prodotto('l_blazer_2', 'Mocassini marroni', 'Alohas', 115.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/aven-patent-brown-leather-loafers-6.jpg?width=500', url: 'https://alohas.com/products/aven-patent-brown-leather-loafers'),
  ]),
  Prodotto('l_crema', 'Completo crema', 'Alohas', 360.00, '', img: 'colloquio', pezzi: ['blazer_bordeaux', 'tshirt_bianca', 'pantaloni_panna', 'mocassini_bordeaux'], articoli: [
    Prodotto('l_crema_0', 'Blazer crema', 'Alohas', 112.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/ECOM-5-733_3feaa703-0aac-4fcc-82a4-1704c386dc30.jpg?width=500', url: 'https://alohas.com/products/very-cream-blazer'),
    Prodotto('l_crema_1', 'Pantaloni crema', 'Alohas', 82.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/ECOM-5-745_0f94c6c2-446a-45da-88e5-b64b1b21e27b.jpg?width=500', url: 'https://alohas.com/products/meran-cream-trousers'),
    Prodotto('l_crema_2', 'Mocassini cuoio', 'Alohas', 165, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/aven-suede-taupe-leather-loafers-1.jpg?width=500', url: 'https://alohas.com/products/aven-suede-tan-leather-loafers'),
  ]),
];

Outfit _o(String id, String nome, String occ, String dress, String capi, {bool mio = false, bool pref = false}) =>
    Outfit(id: id, nome: nome, occ: occ, dress: dress, img: _fotoDiverse.contains(id) ? null : id, capi: capi.split(' '), mio: mio, pref: pref, tag: [occ, dress]);

List<Outfit> _seedOutfit() => [
      _o('oggi', 'Piumino e pantaloni', 'Università', 'Casual', 'piumino_crema maglione_navy pantaloni_marroni mocassini_neri berretto_panna'),
      _o('lezione', 'Lezione', 'Università', 'Elegante', 'trench_corto maglione_panna denim_indaco stivaletti_cuoio', mio: true, pref: true),
      _o('weekend', 'Weekend', 'Università', 'Casual', 'piumino_verde maglione_panna pantaloni_neri mocassini_neri', mio: true),
      _o('softblue', 'Soft blue', 'Università', 'Formale', 'camicia_azzurra gonna_plisse mocassini_bordeaux', mio: true),
      _o('denim', 'Denim layer', 'Università', 'Casual', 'giacca_denim tshirt_bianca pantaloni_bianchi mocassini_marroni', mio: true),
      _o('uni_sport', 'Cardigan rosa', 'Università', 'Sportivo', 'cardigan_rosa pantaloni_neri sneakers_running'),
      _o('colloquio', 'Colloquio', 'Ufficio', 'Elegante', 'blazer_bordeaux tshirt_bianca pantaloni_panna mocassini_bordeaux', mio: true),
      _o('blazer', 'Blazer antracite', 'Ufficio', 'Formale', 'blazer_antracite maglione_bordeaux cargo_verde sneakers_bianche', mio: true),
      _o('cognac', 'Giacca scamosciata', 'Ufficio', 'Casual', 'giacca_scamosciata dolcevita_nero gonna_nera stivali_neri', mio: true, pref: true),
      _o('uff_eleg', 'Blusa e tubino', 'Ufficio', 'Elegante', 'blusa_panna gonna_bordeaux decollete'),
      _o('uff_form', 'Completo grigio', 'Ufficio', 'Formale', 'blazer_antracite dolcevita_nero pantaloni_grigi decollete'),
      _o('bordeaux', 'Bordeaux chic', 'Serata', 'Casual', 'maglione_bordeaux pantaloni_grigi sneakers_bianche', mio: true),
      _o('aperitivo', 'Aperitivo del venerdì', 'Serata', 'Elegante', 'abito_verde texani', mio: true, pref: true),
      _o('ser_eleg', 'Abito Eden', 'Serata', 'Elegante', 'abito_eden sandali'),
      _o('ser_form', 'Abito Bordeaux', 'Serata', 'Formale', 'abito_bordeaux sandali'),
      _o('ser_sport', 'Scamosciata e denim', 'Serata', 'Sportivo', 'giacca_scamosciata maglione_panna denim_indaco sneakers_bianche'),
      _o('felpa', 'Felpa perla', 'Sport', 'Casual', 'felpa_zip_grigia tshirt_bianca cargo_beige sneakers_running', mio: true),
      _o('spo_eleg', 'Azzurro e chino', 'Sport', 'Elegante', 'camicia_azzurra chino_beige sneakers_bianche'),
      _o('spo_sport', 'Allenamento', 'Sport', 'Sportivo', 'tshirt_bianca gonna_denim sneakers_running'),
      _o('look1', 'Look per te 1', 'Look', 'Casual', 'cappotto_navy maglione_panna pantaloni_marroni mocassini_neri berretto_panna'),
      _o('look2', 'Look per te 2', 'Look', 'Casual', 'giacca_scamosciata maglione_panna pantaloni_marroni sneakers_bianche'),
      _o('look4', 'Look per te 3', 'Look', 'Elegante', 'cappotto_bordeaux maglione_panna pantaloni_marroni mocassini_neri'),
    ];

/// Forecast for one place. `noto` is false until real data has arrived at least once; `vero` says it is fresh.
class Meteo {
  final String casa;
  final bool noto;
  bool vero;
  final int ora, percepita, vento, umidita;
  final List<({int ora, int temp, int code, int pioggia, bool notte})> ore;
  final List<({DateTime giorno, int min, int max, int code, int pioggia})> giorni;
  Meteo.vuoto(this.casa) : noto = false, vero = false, ora = 12, percepita = 12, vento = 0, umidita = 0, ore = const [], giorni = const [];
  Meteo._(this.casa, this.vero, this.ora, this.percepita, this.vento, this.umidita, this.ore, this.giorni) : noto = true;

  /// Parses an Open-Meteo reply. Hours are the place's own local time.
  factory Meteo.da(String casa, Map j, {bool vero = true}) {
    int n(Object? x) => ((x ?? 0) as num).round();
    final c = j['current'] as Map, h = j['hourly'] as Map, d = j['daily'] as Map, adesso = '${c['time']}'.substring(0, 13);
    final da = max(0, (h['time'] as List).indexWhere((t) => '$t'.startsWith(adesso)));
    final fine = min(da + 24, (h['time'] as List).length);
    return Meteo._(casa, vero, n(c['temperature_2m']), n(c['apparent_temperature']), n(c['wind_speed_10m']), n(c['relative_humidity_2m']), [
      (ora: int.parse(adesso.substring(11)), temp: n(c['temperature_2m']), code: n(c['weather_code']), pioggia: n(h['precipitation_probability'][da]), notte: c['is_day'] == 0),
      for (var i = da + 1; i < fine; i++) (ora: int.parse('${h['time'][i]}'.substring(11, 13)), temp: n(h['temperature_2m'][i]), code: n(h['weather_code'][i]), pioggia: n(h['precipitation_probability'][i]), notte: h['is_day'][i] == 0),
    ], [
      for (var i = 0; i < (d['time'] as List).length; i++) (giorno: DateTime.parse(d['time'][i]), min: n(d['temperature_2m_min'][i]), max: n(d['temperature_2m_max'][i]), code: n(d['weather_code'][i]), pioggia: n(d['precipitation_probability_max'][i])),
    ]);
  }

  /// Now plus every third hour, for the small chart.
  List<({int ora, int temp, int code, int pioggia, bool notte})> get sei => ore.isEmpty ? const [] : [ore.first, for (var i = 1; i < ore.length; i++) if (ore[i].ora % 3 == 0) ore[i]].take(6).toList();
  int get pioggiaOggi => ore.take(12).fold(0, (a, x) => max(a, x.pioggia));
  String get breve => noto ? '$ora° a $casa' : casa.isEmpty ? 'meteo da impostare' : casa;
}

/// Favourite colours, one family of four per row, in rainbow order. The pattern finds them in garment names.
const tinte = {
  'Corallo': (0xfff47c68, 'corall'), 'Rosso': (0xffd0242c, 'ross[oaie]'), 'Mattone': (0xff9c3a2c, 'mattone'), 'Bordeaux': (0xff6b1937, 'bordeaux'),
  'Pesca': (0xffffc39c, 'pesca'), 'Arancione': (0xfff08424, 'aranci'), 'Terracotta': (0xffc8643c, 'terracotta'), 'Ruggine': (0xffa3441e, 'ruggine'),
  'Vaniglia': (0xfffbeeb0, 'vaniglia'), 'Giallo': (0xfff6d44a, 'giall'), 'Senape': (0xffd4a024, 'senape'), 'Ocra': (0xffb07a24, 'ocra'),
  'Menta': (0xffaee0c4, 'menta'), 'Lime': (0xffa6c83c, 'lime'), 'Verde': (0xff288c4e, 'verd[ei]'), 'Verde oliva': (0xff62683e, 'oliva'),
  'Azzurro': (0xffa0c4e8, 'azzurr|celest'), 'Denim': (0xff54769c, 'denim|jeans'), 'Blu': (0xff2054b8, r'blu\b'), 'Navy': (0xff1a223e, 'navy'),
  'Lilla': (0xffcdb6ea, 'lilla'), 'Lavanda': (0xff9a86d0, 'lavanda'), 'Viola': (0xff703c92, 'viola'), 'Prugna': (0xff4a1e4a, 'prugna'),
  'Cipria': (0xfff4d8d4, 'cipria'), 'Rosa': (0xfff0a0b4, 'rosa'), 'Malva': (0xffb87896, 'malva'), 'Fucsia': (0xffde2880, 'fucsia'),
  'Beige': (0xffcdb898, 'beige|sabbia'), 'Cammello': (0xffb88654, 'cammello|cuoio'), 'Marrone': (0xff684630, 'marron'), 'Cacao': (0xff3e281c, 'cacao'),
  'Bianco': (0xffffffff, 'bianc'), 'Panna': (0xffefe5d0, 'panna|crema'), 'Grigio': (0xff8c8e92, 'grig|antracite'), 'Nero': (0xff18181a, r'\bner[oaie]'),
};
bool haTinta(String capo, String tinta) => RegExp(tinte[tinta]?.$2 ?? RegExp.escape(tinta.toLowerCase())).hasMatch(capo.toLowerCase());

class Store extends ChangeNotifier {
  String nome = '', email = '', casa = '', stagione = 'Autunno', occ = 'Università', dress = '', sesso = '', eta = '';
  bool avviato = false, casaAuto = false, notMattina = true, notStagione = true, notLavare = true, esempio = true;
  String taglieTop = 'M', tagliePant = '42', taglieScarpe = '39', oraMattina = '7:30';
  int freddo = 2;
  List<String> stili = ['Casual', 'Elegante'], colori = ['Bordeaux', 'Panna', 'Denim'], posti = ['Università', 'Ufficio', 'Serata', 'Sport'];
  List<Capo> capi = [];
  List<Outfit> outfit = [];
  List<Casa> case_ = [];
  List<String> desideri = [], scartati = [], dispositivi = [];
  String? oggiId, oggiGiorno;
  List<List<String>> storia = []; // [day, outfit id], newest first: what was actually worn
  List<List<String>> chat = [];

  Meteo meteo = Meteo.vuoto('');

  static const _k = 'relook.v1';
  void load() {
    final s = lsGet(_k);
    try {
      s == null ? reset() : _from(jsonDecode(s));
    } catch (_) {
      reset(); // corrupted or older save: start clean instead of crashing
    }
  }

  /// The demo garments, always freshly built. Same order as web/ai/capi.json.
  static List<Capo> capiEsempio() {
    final now = DateTime.now().millisecondsSinceEpoch, r = Random(7);
    const fermi = {'maglione_navy': 520, 'top_rosa': 490, 'giacca_oliva': 425, 'jeans_blu': 368, 'maglione_blu': 155, 'top_giallo': 125, 'giacca_denim': 125, 'gonna_leo': 95};
    const lav = {'jeans_scuri': 3, 'top_giallo': 3, 'maglione_blu': 4};
    const hats = ['berretto_panna', 'cuffia_gialla', 'basco_verde', 'cappellino', 'bucket_rosa'];
    return seedCapi.trim().split('\n').map((l) {
      final p = l.split(';');
      final d = fermi[p[0]] ?? 1 + r.nextInt(40);
      List<String> dec(String s, String k, List<String> v) => [for (final c in s.split('')) v[k.indexOf(c)]];
      final cat = int.parse(p[2]);
      return Capo(id: p[0], nome: p[1], cat: cat, pk: hats.contains(p[0]) ? 'hat' : (p[3].isEmpty ? 'bag' : p[3]), hex: p[4], stag: dec(p[5], _stK, stagioni), occ: dec(p[6], _occK, occasioni), dress: dec(p[7], _drK, dresscode), taglia: cat == 4 ? '39' : cat == 1 ? '42' : cat == 5 ? 'Unica' : 'M', volte: fermi.containsKey(p[0]) ? 4 + r.nextInt(9) : 5 + r.nextInt(30), usi: lav[p[0]] ?? r.nextInt(3), lavare: lav.containsKey(p[0]), ultimo: now - d * giorno, salvato: ['giacca_denim', 'maglione_panna', 'abito_verde', 'mocassini_neri'].contains(p[0]));
    }).toList();
  }

  /// Puts the demo wardrobe in, next to whatever the user already added.
  void caricaEsempio() {
    togliEsempio();
    capi.addAll([for (final c in capiEsempio()) c..casa = casa]);
    outfit.insertAll(0, _seedOutfit());
    desideri = ['p_trench', 'l_trench'];
    if (storia.isEmpty) storia = [for (final (i, id) in const ['lezione', 'weekend', 'denim', 'softblue', 'colloquio', 'aperitivo'].indexed) [DateTime.now().subtract(Duration(days: 1 + i * 2)).toIso8601String().substring(0, 10), id]];
    esempio = true;
  }

  void reset() {
    capi = [];
    viste = [];
    outfit = [];
    storia = [];
    case_ = [];
    casa = '';
    caricaEsempio();
    scartati = [];
    dispositivi = [];
    chat = [];
    oggiId = oggiGiorno = null;
    nome = email = sesso = eta = '';
    occ = 'Università';
    dress = '';
    avviato = casaAuto = false;
  }

  Map toJson() => {'nome': nome, 'sesso': sesso, 'eta': eta, 'storia': storia, 'email': email, 'casa': casa, 'stagione': stagione, 'occ': occ, 'dress': dress, 'avviato': avviato, 'casaAuto': casaAuto, 'nm': notMattina, 'ns': notStagione, 'nl': notLavare, 'es': esempio, 'tt': taglieTop, 'tp': tagliePant, 'ts': taglieScarpe, 'om': oraMattina, 'fr': freddo, 'stili': stili, 'colori': colori, 'posti': posti, 'capi': capi, 'outfit': outfit, 'case': case_, 'des': desideri, 'sca': scartati, 'dis': dispositivi, 'oi': oggiId, 'og': oggiGiorno, 'chat': chat, 'nv': viste};
  void _from(Map m) {
    sesso = m['sesso'] ?? ''; eta = m['eta'] ?? ''; storia = [for (final x in m['storia'] ?? const []) [...x]];
    nome = m['nome']; email = m['email']; casa = m['casa']; stagione = m['stagione']; occ = m['occ']; dress = m['dress'];
    avviato = m['avviato']; casaAuto = m['casaAuto']; notMattina = m['nm']; notStagione = m['ns']; notLavare = m['nl']; esempio = m['es'];
    taglieTop = m['tt']; tagliePant = m['tp']; taglieScarpe = m['ts']; oraMattina = m['om']; freddo = m['fr'];
    stili = [...m['stili']]; colori = [...m['colori']]; posti = [...m['posti']];
    capi = [for (final x in m['capi']) Capo.from(x)];
    outfit = [for (final x in m['outfit']) Outfit.from(x)];
    case_ = [for (final x in m['case']) Casa.from(x)];
    // Saves from the first release came with invented homes: drop them, keep the garments.
    for (final c in [...case_]) {
      if (const ['casa principale', 'casa genitori', 'casa al mare'].contains(c.desc)) eliminaCasa(c.nome, case_.where((x) => x.nome != c.nome).firstOrNull?.nome ?? '');
    }
    desideri = [...m['des']]; scartati = [...m['sca']]; dispositivi = [...m['dis']];
    viste = [...?m['nv']];
    oggiId = m['oi']; oggiGiorno = m['og'];
    chat = [for (final x in m['chat']) [...x]];
  }

  void save() {
    lsSet(_k, jsonEncode(this));
    notifyListeners();
  }

  /// Runs [f], persists, and returns the undo for exactly that change.
  VoidCallback act(VoidCallback f) {
    final prima = jsonEncode(this);
    f();
    save();
    return () {
      _from(jsonDecode(prima));
      save();
    };
  }

  // ---- derived
  Capo? prestito; // a garment the user may buy: pairings can use it, the wardrobe does not own it
  Capo? capo(String id) => capi.where((c) => c.id == id).firstOrNull ?? (prestito?.id == id ? prestito : null);
  Outfit? look(String? id) => outfit.where((o) => o.id == id).firstOrNull;
  /// Notices for the bell, following the switches in Notifiche. The key changes with the content, so news counts as unread again.
  List<({String tipo, String chiave, String titolo, String testo})> get notifiche {
    final lav = daLavare.length, fer = fermi, st = stagioneOra(), fuori = attivi.where((c) => c.stag.isNotEmpty && !c.stag.contains(st)).length;
    String capi(int n) => n == 1 ? '1 capo' : '$n capi';
    return [
      if (notMattina && attivi.isNotEmpty) (tipo: 'oggi', chiave: 'oggi ${DateTime.now().toIso8601String().substring(0, 10)}', titolo: 'Outfit del giorno', testo: 'Il tuo look di oggi è pronto.'),
      if (notLavare && lav > 0) (tipo: 'lavare', chiave: 'lavare $lav', titolo: 'Capi da lavare', testo: 'Hai ${capi(lav)} da lavare.'),
      if (notStagione && fuori > 0) (tipo: 'stagione', chiave: 'stagione $st', titolo: 'Cambio di stagione', testo: '${capi(fuori)} fuori stagione da mettere via.'),
      if (notLavare && fer.isNotEmpty) (tipo: 'fermi', chiave: 'fermi ${fer.length}', titolo: 'Capi che non usi più', testo: '${capi(fer.length)} ${fer.length == 1 ? 'fermo' : 'fermi'} da oltre 3 mesi.'),
    ];
  }

  List<String> viste = []; // keys of the notices already read
  List<String> get nuove => [for (final n in notifiche) if (!viste.contains(n.chiave)) n.chiave];

  List<Capo> get attivi => [for (final c in capi) if (!c.deposito) c];
  List<Capo> get daLavare => [for (final c in capi) if (c.lavare) c];
  List<Capo> get fermi => [for (final c in attivi) if (c.fermoGiorni > 90) c]..sort((a, b) => b.fermoGiorni - a.fermoGiorni);
  List<Outfit> get miei => [for (final o in outfit) if (o.mio) o];
  List<(String, Outfit)> get indossati => [for (final [g, id] in storia) if (look(id) case final o?) (g, o)];
  int get usatiPct => attivi.isEmpty ? 0 : (100 * attivi.where((c) => c.fermoGiorni <= 90).length / attivi.length).round();
  int inCasa(String n) => capi.where((c) => c.casa == n && !c.deposito).length;
  List<Capo> pezzi(Outfit o) => [for (final id in o.capi) ?capo(id)];
  static String get _oggi => DateTime.now().toIso8601String().substring(0, 10);
  Outfit? get confermato => oggiGiorno == _oggi ? look(oggiId) : null;

  /// Automatic proposals only: whatever the user picks by hand is never filtered.
  bool _adatto(Capo c) => sesso != 'Uomo' || !(c.slot == 'abito' || c.pk == 'skirt' || const ['decollete', 'sandali'].contains(c.id));
  bool _ok(Outfit o) => o.capi.every((id) => capo(id) != null) && !pezzi(o).any((c) => c.lavare || c.deposito);

  /// Looks for the current occasion: saved ones first, then generated so there are always three.
  List<Outfit> proposte() {
    final r = [for (final o in outfit) if (o.occ == occ && (dress.isEmpty || o.dress == dress) && _ok(o) && (o.mio || pezzi(o).every(_adatto))) o];
    if (dress.isEmpty && r.length > 3) r.removeRange(3, r.length);
    for (var i = 0; r.length < 3 && i < 6; i++) {
      final g = genera(occ, dress.isEmpty ? (stili.firstOrNull ?? 'Casual') : dress, seed: i + 1);
      if (g != null && !r.any((o) => setEquals(o.capi.toSet(), g.capi.toSet()))) r.add(look(g.id) ?? g);
    }
    final c = confermato;
    if (c != null && c.occ == occ && !r.any((o) => o.id == c.id)) r.insert(0, c);
    return r;
  }

  String stagioneOra() {
    final m = DateTime.now().month;
    return m >= 3 && m <= 5 ? 'Primavera' : m >= 6 && m <= 8 ? 'Estate' : m >= 9 && m <= 11 ? 'Autunno' : 'Inverno';
  }

  /// Rule-based stylist: scores garments by occasion, dresscode, weather, palette and rest time.
  Outfit? genera(String occ, String dress, {int seed = 0, List<String> con = const [], String? colore, bool cappotto = false}) {
    final r = Random(seed * 97 + occ.hashCode % 1000 + dress.hashCode % 100);
    final t = meteo.ora + (freddo - 2) * 2;
    final st = t < 9 ? 'Inverno' : t < 16 ? 'Autunno' : t < 22 ? 'Primavera' : 'Estate';
    double voto(Capo c) => (c.occ.contains(occ) ? 3 : 0) + (c.dress.contains(dress) ? 3 : 0) + (c.stag.contains(st) ? 2.5 : 0) + (c.casa == casa ? 1.5 : 0) + (colori.any((k) => haTinta(c.nome, k)) ? .6 : 0) + (colore != null && c.nome.toLowerCase().contains(colore.toLowerCase()) ? 5 : 0) + min(c.fermoGiorni, 60) / 60 + r.nextDouble() * 2.4;
    final fissi = [for (final id in con) ?capo(id)];
    Capo? best(bool Function(Capo) f) {
      final l = [for (final c in attivi) if (!c.lavare && _adatto(c) && f(c)) c];
      if (l.isEmpty) return null;
      final v = {for (final c in l) c: voto(c)};
      return l.reduce((a, b) => v[a]! >= v[b]! ? a : b);
    }
    Capo? s(String slot, [bool Function(Capo)? f]) => fissi.where((c) => c.slot == slot).firstOrNull ?? best((c) => c.slot == slot && (f == null || f(c)));
    final abito = fissi.any((c) => c.slot == 'abito') || (!fissi.any((c) => c.slot == 'sopra' || c.slot == 'sotto') && dress != 'Sportivo' && sesso != 'Uomo' && ['Serata', 'Cerimonia', 'Festa'].contains(occ) && r.nextBool());
    final out = <Capo?>[
      if (t < 17 || cappotto || fissi.any((c) => c.slot == 'fuori')) s('fuori', cappotto ? (c) => c.pk == 'coat' : null),
      if (abito) s('abito') else ...[s('sopra'), s('sotto')],
      s('scarpe'),
      if (t < 8 || fissi.any((c) => c.slot == 'testa')) s('testa'),
      if (fissi.any((c) => c.slot == 'borsa') || dress == 'Elegante') s('borsa'),
    ].nonNulls.toList();
    bool ha(String s) => out.any((c) => c.slot == s);
    if (!ha('abito') && !(ha('sopra') && ha('sotto'))) return null; // a small wardrobe never yields half an outfit
    return Outfit(id: 'g${out.map((c) => c.id).join('-').hashCode.toRadixString(36)}', nome: '$occ ${dress.toLowerCase()}', occ: occ, dress: dress, capi: [for (final c in out) c.id], tag: [occ, dress]);
  }

  // ---- actions
  /// Adds a home (or reuses the one with that name) and makes it current. Garments without a home move in.
  void aggiungiCasa(Casa c) {
    case_.removeWhere((x) => x.nome == c.nome);
    case_.add(c);
    casa = c.nome;
    for (final x in capi) {
      if (!case_.any((k) => k.nome == x.casa)) x.casa = casa;
    }
  }

  void eliminaCasa(String nome, String dove) {
    for (final c in capi) {
      if (c.casa == nome) c.casa = dove;
    }
    case_.removeWhere((c) => c.nome == nome);
    if (casa == nome) {
      casa = dove;
      casaAuto = false;
    }
  }

  void indossa(Outfit o) {
    if (look(o.id) == null) outfit.add(o);
    oggiId = o.id;
    oggiGiorno = _oggi;
    storia..removeWhere((x) => x[0] == _oggi)..insert(0, [_oggi, o.id]);
    for (final c in pezzi(o)) {
      c.volte++;
      c.usi++;
      c.ultimo = DateTime.now().millisecondsSinceEpoch;
      if (c.usi >= 3 && ['sopra', 'sotto', 'abito'].contains(c.slot)) c.lavare = true; // "Entrano in lista dopo 3 utilizzi"
    }
  }

  void pulisci(Iterable<String> ids) {
    for (final id in ids) {
      capo(id)?..lavare = false..usi = 0;
    }
  }

  void rimuovi(String id) {
    capi.removeWhere((c) => c.id == id);
    outfit.removeWhere((o) => !o.mio && o.capi.contains(id));
    for (final o in outfit) {
      if (o.capi.remove(id)) o.img = null;
    }
  }

  void togliEsempio() {
    capi.removeWhere((c) => !c.foto && !c.id.startsWith('u'));
    outfit.removeWhere((o) => o.capi.any((id) => capo(id) == null));
    storia.removeWhere((x) => look(x[1]) == null);
    desideri.clear();
    esempio = false;
  }

  List<Capo> cerca(String q) {
    final w = q.toLowerCase().split(RegExp(r'\s+')).where((x) => x.isNotEmpty);
    return [for (final c in attivi) if (w.every((x) => '${c.nome} ${categorie[c.cat]} ${c.casa} ${c.stag.join(' ')} ${c.occ.join(' ')} ${c.dress.join(' ')} ${c.tag.join(' ')} ${c.brand}'.toLowerCase().contains(x))) c];
  }

  /// Owned garments closest to a scanned one: same category first, then colour distance.
  List<(Capo, String)> simili(int cat, String hex, {String? escludi}) {
    double d(Capo c) => distanza(c.hex, hex) + (c.cat == cat ? 0 : 90);
    final l = [for (final c in attivi) if (c.id != escludi && (c.cat == cat || distanza(c.hex, hex) < 60) && d(c) < 190) c]..sort((a, b) => d(a).compareTo(d(b)));
    return [for (final c in l.take(3)) (c, c.cat == cat ? (distanza(c.hex, hex) < 70 ? 'Molto simile' : 'Stessa categoria') : 'Stesso colore')];
  }

  Future<void> aggiornaMeteo() async {
    final c = case_.where((x) => x.nome == casa).firstOrNull ?? case_.firstOrNull;
    if (c == null) {
      meteo = Meteo.vuoto('');
      return notifyListeners();
    }
    final k = 'relook.meteo.${c.lat.toStringAsFixed(2)},${c.lon.toStringAsFixed(2)}';
    Meteo? m;
    try {
      final s = await js('get', ['https://api.open-meteo.com/v1/forecast?latitude=${c.lat.toStringAsFixed(2)}&longitude=${c.lon.toStringAsFixed(2)}&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,is_day,wind_speed_10m&hourly=temperature_2m,weather_code,precipitation_probability,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max&timezone=auto&forecast_days=7']);
      m = Meteo.da(c.nome, jsonDecode(s));
      lsSet(k, s);
    } catch (_) {
      try {
        m = Meteo.da(c.nome, jsonDecode(lsGet(k)!), vero: false); // last forecast received for this place
      } catch (_) {}
    }
    if (casa != c.nome && case_.any((x) => x.nome == casa)) return; // place changed while loading
    meteo = m ?? Meteo.vuoto(c.nome);
    notifyListeners();
  }
}

double distanza(String a, String b) {
  final x = int.parse(a, radix: 16), y = int.parse(b, radix: 16);
  final r = (x >> 16) - (y >> 16), g = (x >> 8 & 255) - (y >> 8 & 255), l = (x & 255) - (y & 255);
  return sqrt(r * r * .9 + g * g * 1.2 + l * l * .9);
}

final app = Store();
