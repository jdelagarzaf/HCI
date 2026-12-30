import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'js.dart';
import 'seed.dart';

const categorie = ['Giacche e Cappotti', 'Pantaloni e Gonne', 'T-shirt e Top', 'Maglioni e Felpe', 'Calzature', 'Borse e accessori', 'Vestiti', 'Camicie e polo'];
const catCover = ['giacca_denim', 'jeans_chiari', 'tshirt_bianca', 'maglione_panna', 'sneakers_blu', 'borsa_gialla', 'abito_rosso', 'camicia_azzurra'];
const stagioni = ['Primavera', 'Estate', 'Autunno', 'Inverno'];
const occasioni = ['Università', 'Ufficio', 'Serata', 'Sport', 'Aperitivo', 'Festa', 'Viaggio', 'Cerimonia', 'Casa'];
/// Standard occasion a free text is closest to: an occasion of the user's own is dressed like it.
String? occasioneSimile(String s) => _parole.entries.where((e) => RegExp(e.key).hasMatch(s.toLowerCase())).firstOrNull?.value;
const _parole = {'univers|lezione|esame': 'Università', 'uffici|lavor|colloqu|riunion': 'Ufficio', 'aperitiv': 'Aperitivo', 'serata|cena|appuntamento|sera': 'Serata', 'sport|palestr|corsa|allen|yoga|pilates|calcio|tennis|padel|nuoto|piscina': 'Sport', 'festa|complean|discotec': 'Festa', 'viagg|treno|aereo|weekend': 'Viaggio', 'cerimon|matrimon|laurea|battesim': 'Cerimonia'};
const fasceEta = ['Meno di 18', '18-24', '25-34', '35-44', '45-54', '55 o più'];
const dresscode = ['Casual', 'Elegante', 'Formale', 'Sportivo'];
/// Women's garments of the demo wardrobe: a man's profile never sees them. Garments added by the user are never filtered.
const _soloDonna = {
  'trench_corto', 'blazer_bordeaux', 'cappotto_bordeaux', 'pelliccia', 'pantaloni_panna', 'pantaloni_rosa', 'gonna_nera', 'gonna_plisse', 'gonna_bordeaux', 'gonna_bianca', 'gonna_denim', 'gonna_leo', 'gonna_rossa',
  'tshirt_lilla', 'top_giallo', 'top_rosa', 'blusa_azzurra', 'blusa_panna', 'camicia_bianca', 'dolcevita_lilla', 'zip_lime', 'cardigan_rosa', 'cardigan_verde', 'cardigan_antracite',
  'sneakers_rosa', 'stivaletti_cuoio', 'stivali_neri', 'anfibi', 'sandali', 'decollete', 'texani', 'basco_verde', 'bucket_rosa', 'borsa_gialla', 'borsa_fucsia', 'borsa_azzurra', 'borsa_verde', 'borsa_rossa', 'borsa_arancio', 'borsa_lilla',
  'abito_rosso', 'abito_fiori', 'abito_azzurro', 'abito_verde', 'abito_fucsia', 'abito_nero', 'abito_panna', 'abito_portafoglio', 'abito_bordeaux', 'abito_eden',
};
/// Preset photos without women's garments or bags in them: for a man the other looks are drawn from their pieces.
const _fotoUomo = {'oggi', 'bordeaux', 'felpa'};
const _occK = 'UOSPAFVC', _drK = 'cefs', _stK = 'PEAI';
const giorno = 86400000;

class Capo {
  String id, nome, pk, hex, casa, taglia, brand;
  int cat, volte, usi, ultimo; // usi = wears since last wash; ultimo = last worn (epoch ms, 0 = never)
  List<String> stag, occ, dress, tag;
  bool salvato, lavare, deposito, foto;
  String attesa, aChi; // 'regalo' or 'dono' proposed and not confirmed yet, and to whom
  Capo({required this.id, required this.nome, required this.cat, this.pk = 'tee', this.hex = 'cccccc', this.casa = '', this.taglia = 'M', this.brand = '', this.volte = 0, this.usi = 0, this.ultimo = 0, List<String>? stag, List<String>? occ, List<String>? dress, List<String>? tag, this.salvato = false, this.lavare = false, this.deposito = false, this.foto = false, this.attesa = '', this.aChi = ''})
      : stag = stag ?? [], occ = occ ?? [], dress = dress ?? [], tag = tag ?? [];
  factory Capo.from(Map m) => Capo(id: m['id'], nome: m['n'], cat: m['c'], pk: m['pk'], hex: m['hx'], casa: m['ca'], taglia: m['t'], brand: m['b'] ?? '', volte: m['v'], usi: m['u'], ultimo: m['l'], stag: [...m['s']], occ: [...m['o']], dress: [...m['d']], tag: [...m['tg']], salvato: m['sv'], lavare: m['lv'], deposito: m['dp'], foto: m['f'], attesa: m['at'] ?? '', aChi: m['ac'] ?? '');
  Map toJson() => {'id': id, 'n': nome, 'c': cat, 'pk': pk, 'hx': hex, 'ca': casa, 't': taglia, 'b': brand, 'v': volte, 'u': usi, 'l': ultimo, 's': stag, 'o': occ, 'd': dress, 'tg': tag, 'sv': salvato, 'lv': lavare, 'dp': deposito, 'f': foto, 'at': attesa, 'ac': aChi};
  bool get desiderato => tag.contains('Desiderio'); // wished, not owned
  bool get libero => !lavare && !deposito && attesa.isEmpty; // can go in a proposal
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
const _fotoDiverse = {'colloquio', 'weekend', 'softblue', 'denim', 'uni_sport', 'blazer', 'cognac', 'uff_eleg', 'uff_form', 'aperitivo', 'ser_eleg', 'ser_form', 'spo_eleg', 'spo_sport', 'look1', 'look4'};

class Outfit {
  String id, nome, occ, dress;
  String? img; // photo of the untouched preset; null = drawn from its pieces
  List<String> capi;
  List<String> tag;
  bool mio, pref;
  Outfit({required this.id, required this.nome, required this.occ, this.dress = 'Casual', this.img, required this.capi, List<String>? tag, this.mio = false, this.pref = false}) : tag = tag ?? [];
  factory Outfit.from(Map m) => Outfit(id: m['id'], nome: m['n'], occ: m['o'], dress: m['d'], img: _fotoDiverse.contains(m['i']) ? null : m['i'], capi: [...m['c']], tag: [...m['tg']], mio: m['m'], pref: m['p']);
  Map toJson() => {'id': id, 'n': nome, 'o': occ, 'd': dress, 'i': img, 'c': capi, 'tg': tag, 'm': mio, 'p': pref};
  String? get immagine => app.uomo && !_fotoUomo.contains(img) ? null : img;
  Outfit copy({String? id}) => Outfit.from(jsonDecode(jsonEncode(toJson())))..id = id ?? this.id;
}

class Casa {
  String nome, desc;
  double lat, lon;
  Casa(this.nome, this.desc, this.lat, this.lon);
  factory Casa.from(Map m) => Casa(m['n'], m['d'], m['a'] * 1.0, m['o'] * 1.0);
  Map toJson() => {'n': nome, 'd': desc, 'a': lat, 'o': lon};
}

/// What each style looks like, by profile and age group (under 25, 25-44, 45 and over). Demo garments only.
const _stiliDonna = [
  {'Casual': 'felpa_panna jeans_chiari sneakers_bianche', 'Elegante': 'pelliccia abito_nero stivali_neri borsa_rossa', 'Formale': 'blazer_bordeaux camicia_bianca pantaloni_neri mocassini_neri', 'Sportivo': 'felpa_bianca cargo_verde sneakers_running'},
  {'Casual': 'giacca_denim tshirt_bianca pantaloni_bianchi sneakers_bianche', 'Elegante': 'blusa_panna gonna_bordeaux decollete borsa_rossa', 'Formale': 'blazer_antracite camicia_bianca pantaloni_grigi decollete', 'Sportivo': 'felpa_zip_grigia tshirt_bianca cargo_verde sneakers_running'},
  {'Casual': 'giacca_scamosciata maglione_sabbia jeans_scuri sneakers_bianche', 'Elegante': 'trench blusa_azzurra pantaloni_panna decollete borsa_azzurra', 'Formale': 'blazer_bordeaux blusa_panna pantaloni_grigi decollete', 'Sportivo': 'felpa_beige cargo_beige sneakers_blu'},
];
const _stiliUomo = [ // also for "Altro" and for who does not say: nothing here belongs to one sex only
  {'Casual': 'varsity tshirt_bianca jeans_chiari sneakers_bianche', 'Elegante': 'cappotto_navy dolcevita_nero pantaloni_grigi mocassini_neri', 'Formale': 'blazer_antracite camicia_azzurra pantaloni_neri mocassini_neri', 'Sportivo': 'felpa_grigia cargo_verde sneakers_running'},
  {'Casual': 'giacca_denim tshirt_bianca chino_beige sneakers_bianche', 'Elegante': 'trench dolcevita_nero pantaloni_neri mocassini_bordeaux', 'Formale': 'blazer_antracite camicia_oxford pantaloni_grigi mocassini_bordeaux', 'Sportivo': 'felpa_zip_grigia tshirt_nera cargo_beige sneakers_blu'},
  {'Casual': 'giacca_oliva polo_navy chino_beige mocassini_marroni', 'Elegante': 'cappotto_marrone dolcevita_nero pantaloni_marroni mocassini_bordeaux', 'Formale': 'blazer_antracite camicia_oxford pantaloni_neri mocassini_neri', 'Sportivo': 'felpa_blu cargo_beige sneakers_blu'},
];

/// Demo garments and looks before their dresscode was corrected: saves made then are updated once, except what the user changed.
const _dressPrima = {'trench_corto': 'ce', 'giacca_scamosciata': 'ce', 'denim_indaco': 'ce', 'chino_beige': 'ce', 'velluto_marrone': 'ce', 'gonna_nera': 'ce', 'gonna_plisse': 'ce', 'gonna_leo': 'ce', 'top_rosa': 'ce', 'maglione_navy': 'ce', 'maglione_bordeaux': 'ce', 'maglione_panna': 'ce', 'maglione_sabbia': 'ce', 'dolcevita_lilla': 'ce', 'cardigan_rosa': 'ce', 'cardigan_antracite': 'ce', 'mocassini_marroni': 'ce', 'stivaletti_cuoio': 'ce', 'chelsea': 'ce', 'basco_verde': 'ce', 'shopper_panna': 'ce', 'borsa_lilla': 'ce', 'abito_fiori': 'ce', 'abito_portafoglio': 'ce', 'polo_navy': 'ce', 'dolcevita_nero': 'ef', 'stivali_neri': 'ef', 'abito_verde': 'ef', 'abito_rosso': 'ef', 'camicia_azzurra': 'ce'};
const _lookPrima = {
  'colloquio': ('Colloquio', 'Elegante', 'blazer_bordeaux tshirt_bianca pantaloni_panna mocassini_bordeaux'),
  'lezione': ('Lezione', 'Elegante', 'trench_corto maglione_panna denim_indaco stivaletti_cuoio'),
  'softblue': ('Soft blue', 'Formale', 'camicia_azzurra gonna_plisse mocassini_bordeaux'),
  'uni_sport': ('Cardigan rosa', 'Sportivo', 'cardigan_rosa pantaloni_neri sneakers_running'),
  'blazer': ('Blazer antracite', 'Formale', 'blazer_antracite maglione_bordeaux cargo_verde sneakers_bianche'),
  'uff_form': ('Completo grigio', 'Formale', 'blazer_antracite dolcevita_nero pantaloni_grigi decollete'),
  'aperitivo': ('Aperitivo del venerdì', 'Elegante', 'abito_verde texani'),
  'ser_sport': ('Scamosciata e denim', 'Sportivo', 'giacca_scamosciata maglione_panna denim_indaco sneakers_bianche'),
  'spo_eleg': ('Azzurro e chino', 'Elegante', 'camicia_azzurra chino_beige sneakers_bianche'),
  'spo_sport': ('Allenamento', 'Sportivo', 'tshirt_bianca gonna_denim sneakers_running'),
  'look4': ('Look per te 3', 'Elegante', 'cappotto_bordeaux maglione_panna pantaloni_marroni mocassini_neri'),
  'uomo_lezione': ('Cappotto e denim', 'Elegante', 'cappotto_navy maglione_panna denim_indaco chelsea'),
  'uomo_sport': ('Varsity', 'Sportivo', 'varsity felpa_grigia jeans_chiari sneakers_running'),
  'uomo_colloquio': ('Colloquio', 'Elegante', 'blazer_antracite camicia_oxford chino_beige mocassini_bordeaux'),
  'uomo_completo': ('Completo grigio', 'Formale', 'blazer_antracite dolcevita_nero pantaloni_grigi mocassini_neri'),
  'uomo_scamosciata': ('Giacca scamosciata', 'Casual', 'giacca_scamosciata dolcevita_nero pantaloni_neri chelsea'),
  'uomo_look': ('Look per te 3', 'Elegante', 'cappotto_navy maglione_panna pantaloni_marroni mocassini_neri'),
};

/// Glasses or mirror of the user. `tipo` is what the 3D room knows: 'occhiali' or 'specchio'.
class Dispositivo {
  final String id, tipo, nome;
  const Dispositivo(this.id, this.tipo, this.nome);
  factory Dispositivo.from(Map m) => Dispositivo(m['i'], m['t'], m['n']);
  Map toJson() => {'i': id, 't': tipo, 'n': nome};
}

const tipiDispositivo = {'occhiali': ('Occhiali see-through', 'Il camerino nello spazio attorno a te'), 'specchio': ('Smart Mirror', 'Prova i look davanti allo specchio')};
List<Dispositivo> _dispositiviIniziali() => [for (final e in tipiDispositivo.entries) Dispositivo(e.key, e.key, e.value.$1)];

/// Shop item: not owned until bought.
class Prodotto {
  final String id, nome, brand, capo;
  final double prezzo;
  final String? img;
  final List<String> pezzi;
  final String foto, url; // photo and page on the shop's site
  final List<Prodotto> articoli; // a complete look: the single products to buy
  final bool nuovo; // `capo` is only a stand-in for the 3D: the demo wardrobe has nothing like it
  const Prodotto(this.id, this.nome, this.brand, this.prezzo, this.capo, {this.img, this.pezzi = const [], this.foto = '', this.url = '', this.articoli = const [], this.nuovo = false});
  String get euro => '€${prezzo.toStringAsFixed(prezzo % 1 == 0 ? 0 : 2).replaceAll('.', ',')}';
}

/// Real products from the public catalogues of the shops (photos stay on their servers). Prices read on 29/12/2026.
/// `capo` and `pezzi` are the closest demo garments: the 3D room and the try-on use those.
const negozio = [
  Prodotto('p_gilet', 'Gilet grigio', 'Ecoalf', 179.9, 'piumino_verde', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCWGAHYSINT00642W26-338_1.jpg?width=500', url: 'https://ecoalf.com/products/sintre-chaleco-reversible-hybrid-mujer-gris-oscuro-melange-aw26', nuovo: true),
  Prodotto('p_righe', 'Maglia a righe', 'Armedangels', 69.9, 'maglione_panna', foto: 'https://cdn.shopify.com/s/files/1/0915/0850/6949/files/30009279-1716_101.jpg?width=500&height=500&crop=center', url: 'https://www.armedangels.com/en-eu/products/iconic-a-bold-stripe-ls-undyed-black', nuovo: true),
  Prodotto('p_jeans', 'Jeans neri', 'Armedangels', 99.9, 'pantaloni_neri', foto: 'https://cdn.shopify.com/s/files/1/0915/0850/6949/files/30008709-105_101.jpg?width=500&height=500&crop=center', url: 'https://www.armedangels.com/en-eu/products/mairaa-mom-jean-black', nuovo: true),
  Prodotto('p_ballerine', 'Ballerine nere', 'Superga', 75, 'mocassini_neri', foto: 'https://cdn.shopify.com/s/files/1/0653/4224/3073/files/UBS5141IW___917_973dd540-5838-416b-869d-a61a6214a060.jpg?width=500', url: 'https://www.superga.com/it/products/ballerine-woman-2441-velvet-ballerina-total-black-s5141iw-917', nuovo: true),
  Prodotto('p_baguette', 'Borsa marrone', 'Ecoalf', 79.9, 'shopper_panna', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCWACHBTIKBAYR07W26-939_1.jpg?width=500', url: 'https://ecoalf.com/products/tika-baguette-ajustable-otto-bolso-mujer-oscuro-marron-aw26', nuovo: true),
  Prodotto('p_sciarpa', 'Sciarpa bordeaux', 'Armedangels', 79.9, 'maglione_bordeaux', foto: 'https://cdn.shopify.com/s/files/1/0915/0850/6949/files/30006522-3639_101.jpg?width=500&height=500&crop=center', url: 'https://www.armedangels.com/en-eu/products/iconic-a-claasas-cotton-velvet-red', nuovo: true),
  Prodotto('p_trench', 'Trench cammello', 'Laagam', 71.98, 'trench', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/2-PRAGUE-CAMEL-TRENCH_jpg.jpg?width=500', url: 'https://laagam.com/products/prague-camel-trench'),
  Prodotto('p_borsa', 'Borsa gialla', 'Alohas', 245, 'borsa_gialla', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/vera-studs-patent-pale-yellow-leather-bag-6.jpg?width=500', url: 'https://alohas.com/products/vera-studs-patent-pale-yellow-leather-bag'),
  Prodotto('p_camicia', 'Camicia azzurra', 'Ecoalf', 99.9, 'camicia_azzurra', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCWGASRCRESP0175W26-147_1.jpg?width=500', url: 'https://ecoalf.com/products/crespo-camisa-mujer-celeste-azul-aw26'),
  Prodotto('p_sneakers', 'Sneakers rosa', 'Superga', 75, 'sneakers_rosa', foto: 'https://cdn.shopify.com/s/files/1/0653/4224/3073/files/UBS000010___AX5_46ae50ef-3434-49c5-bfc3-c61c3f303e85.jpg?width=500', url: 'https://www.superga.com/products/le-superga-unisex-2750-cotu-classic-pink-lilac-favorio-s000010-ax5'),
  Prodotto('p_gonna', 'Gonna denim', 'Alohas', 72.5, 'gonna_denim', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/Carmina-Light-Blue-Denim-Skirt-1.jpg?width=500', url: 'https://alohas.com/products/carmina-light-blue-denim-skirt'),
  Prodotto('p_plisse', 'Gonna lunga bianca', 'Laagam', 55.97, 'gonna_bianca', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/LILA-WHITE-MIDI-SKIRT-4M.jpg?width=500', url: 'https://laagam.com/products/lila-white-midi-skirt'),
];
const negozioLook = [
  Prodotto('l_trench', 'Trench e denim', 'Laagam · Colorful Standard · Alohas', 369.98, '', img: 'lezione', pezzi: ['trench_corto', 'maglione_panna', 'denim_indaco', 'stivaletti_cuoio'], articoli: [
    Prodotto('l_trench_0', 'Trench cammello', 'Laagam', 71.98, '', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/2-PRAGUE-CAMEL-TRENCH_jpg.jpg?width=500', url: 'https://laagam.com/products/prague-camel-trench'),
    Prodotto('l_trench_1', 'Maglione avorio', 'Colorful Standard', 120, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS5088_Female_OversizedMerinoWoolCrew-IvoryWhite_2_8ff804c9-7c43-497c-8fe7-e40edc00d323.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/oversized-merino-wool-crew-ivory-white-female'),
    Prodotto('l_trench_2', 'Jeans indaco', 'Alohas', 62.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/E-COM-5-7_0849fbda-20ef-48a3-8028-dd7ca55298e0.jpg?width=500', url: 'https://alohas.com/products/magda-indigo-denim-trousers'),
    Prodotto('l_trench_3', 'Mocassini marroni', 'Alohas', 115.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/aven-patent-brown-leather-loafers-6.jpg?width=500', url: 'https://alohas.com/products/aven-patent-brown-leather-loafers'),
  ]),
  Prodotto('l_oliva', 'Giacca verde e crema', 'Laagam · Colorful Standard · Alohas', 445.15, '', img: 'weekend', pezzi: ['piumino_verde', 'maglione_panna', 'pantaloni_neri', 'mocassini_neri'], articoli: [
    Prodotto('l_oliva_0', 'Giacca verde', 'Laagam', 149.95, '', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/IMG_8530_2.png?width=500', url: 'https://laagam.com/products/lorette-khaki-serge-jacket'),
    Prodotto('l_oliva_1', 'T-shirt bianca', 'Colorful Standard', 35, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS2056_Female_OversizedOrganicT-Shirt-OpticalWhite_2_8fd1bf33-9a94-4849-b164-6f590b10e950.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/women-oversized-organic-t-shirt-women-oversized-t-shirt-optical-white-female'),
    Prodotto('l_oliva_2', 'Pantaloni crema', 'Laagam', 119.95, '', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/FW26_Laagam_ecomm_00017.jpg?width=500', url: 'https://laagam.com/products/noosa-ecru-pants'),
    Prodotto('l_oliva_3', 'Mocassini neri', 'Alohas', 140.25, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/aven-nappa-black-leather-loafers-2.jpg?width=500', url: 'https://alohas.com/products/aven-nappa-black-leather-loafers'),
  ]),
  Prodotto('l_cardigan', 'Cardigan e gonna midi', 'Armedangels · Laagam · Alohas', 321.37, '', img: 'softblue', pezzi: ['camicia_azzurra', 'gonna_plisse', 'mocassini_bordeaux'], articoli: [
    Prodotto('l_cardigan_0', 'Cardigan panna', 'Armedangels', 149.9, '', foto: 'https://cdn.shopify.com/s/files/1/0915/0850/6949/files/30009225-3976_101.jpg?width=500', url: 'https://armedangels.com/products/cotton-vanise-knit-cardigan'),
    Prodotto('l_cardigan_1', 'Gonna midi bianca', 'Laagam', 55.97, '', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/LILA-WHITE-MIDI-SKIRT-4M.jpg?width=500', url: 'https://laagam.com/products/lila-white-midi-skirt'),
    Prodotto('l_cardigan_2', 'Mocassini marroni', 'Alohas', 115.5, '', foto: 'https://cdn.shopify.com/s/files/1/0762/7039/files/aven-patent-brown-leather-loafers-6.jpg?width=500', url: 'https://alohas.com/products/aven-patent-brown-leather-loafers'),
  ]),
  Prodotto('l_denim', 'Denim e pantaloni écru', 'Laagam · Colorful Standard · Thinking Mu · Superga', 369.85, '', img: 'denim', pezzi: ['giacca_denim', 'tshirt_bianca', 'pantaloni_bianchi', 'mocassini_marroni'], articoli: [
    Prodotto('l_denim_0', 'Giacca di jeans', 'Laagam', 139.95, '', foto: 'https://cdn.shopify.com/s/files/1/2277/5843/files/DALSTON_INDIGO_DENIM_JACKET_M3.jpg?width=500', url: 'https://laagam.com/products/dalston-indigo-denim-jacket'),
    Prodotto('l_denim_1', 'T-shirt bianca', 'Colorful Standard', 35, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS2056_Female_OversizedOrganicT-Shirt-OpticalWhite_2_8fd1bf33-9a94-4849-b164-6f590b10e950.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/women-oversized-organic-t-shirt-women-oversized-t-shirt-optical-white-female'),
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

/// The men's line. Same rules as above.
const negozioUomo = [
  Prodotto('m_righe', 'Camicia a righe', 'Ecoalf', 99.9, 'camicia_azzurra', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCMGASRALFRS0712W26-020_1.jpg?width=500', url: 'https://ecoalf.com/products/alfredo-rayas-camisa-hombre-blanco-marino-rayas-aw26', nuovo: true),
  Prodotto('m_jeans', 'Jeans neri', 'Armedangels', 99.9, 'pantaloni_neri', foto: 'https://cdn.shopify.com/s/files/1/0915/0850/6949/files/30007716-105_101.jpg?width=500&height=500&crop=center', url: 'https://www.armedangels.com/en-eu/products/dylaano-black', nuovo: true),
  Prodotto('m_gilet', 'Gilet verde', 'Ecoalf', 159.9, 'piumino_verde', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCMGAJKSANTO0775W26-500_1.jpg?width=500', url: 'https://ecoalf.com/products/santono-chaleco-hombre-cipres-aw26', nuovo: true),
  Prodotto('m_sciarpa', 'Sciarpa marrone', 'Ecoalf', 85, 'maglione_bordeaux', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCUACSFSIERS0680W26-378_4.jpg?width=500&height=500&crop=center', url: 'https://ecoalf.com/products/sierra-lana-bufanda-unisex-marron-melange-aw26', nuovo: true),
  Prodotto('m_giacca', 'Cappotto blu', 'Ecoalf', 275, 'cappotto_navy', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCMGAJKPASU00774W26-161_2.jpg?width=500', url: 'https://ecoalf.com/products/pasu-chaqueta-hombre-azul-marino-aw26'),
  Prodotto('p_polo', 'Polo verde', 'Ecoalf', 89.9, 'polo_verde', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCMGAPOPATRI0845W26-500_1.jpg?width=500', url: 'https://ecoalf.com/products/patrick-polo-hombre-cipres-aw26'),
  Prodotto('m_sneakers', 'Sneakers blu', 'Superga', 75, 'sneakers_blu', foto: 'https://cdn.shopify.com/s/files/1/0653/4224/3073/files/UBS000010___933_23bfa48a-2cd9-4a9c-861e-1b55303c53c4.jpg?width=500', url: 'https://www.superga.com/it/products/le-superga-unisex-2750-cotu-classic-blue-navy-s000010-933'),
  Prodotto('m_cargo', 'Cargo tortora', 'Ecoalf', 129.9, 'cargo_beige', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCMGAPAETHIC0755W26-357_1.jpg?width=500', url: 'https://ecoalf.com/products/ethicargo-pantalon-hombre-duna-aw26'),
  Prodotto('m_felpa', 'Felpa grigia', 'Colorful Standard', 95, 'felpa_zip_grigia', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS1016_Male_OrganicOversizedZipHood-HeatherGrey_2___new.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/organic-oversized-zip-hood-heather-grey-male'),
  Prodotto('m_zaino', 'Zaino blu', 'Ecoalf', 99.9, 'shopper_panna', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCMACBPBERGE0261W26-161_1.jpg?width=500', url: 'https://ecoalf.com/products/bergen-mochila-hombre-azul-marino-aw26', nuovo: true),
];
const negozioLookUomo = [
  Prodotto('lm_cappotto', 'Cappotto blu e avorio', 'Ecoalf · Colorful Standard · Armedangels · Superga', 554.9, '', pezzi: ['cappotto_navy', 'maglione_panna', 'denim_indaco', 'sneakers_blu'], articoli: [
    Prodotto('lm_cappotto_0', 'Cappotto blu', 'Ecoalf', 275, '', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCMGAJKPASU00774W26-161_2.jpg?width=500', url: 'https://ecoalf.com/products/pasu-chaqueta-hombre-azul-marino-aw26'),
    Prodotto('lm_cappotto_1', 'Maglione avorio', 'Colorful Standard', 105, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS5083_Male_ClassicMerinoWoolCrew-IvoryWhite_2_22f80f87-3a05-4eba-8085-df5ed024d828.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/merino-wool-crew-crewneck-ivory-white-male'),
    Prodotto('lm_cappotto_2', 'Chino blu', 'Armedangels', 99.9, '', foto: 'https://cdn.shopify.com/s/files/1/0915/0850/6949/files/30006964-1237_101.jpg?width=500', url: 'https://www.armedangels.com/products/aaster-night-sky'),
    Prodotto('lm_cappotto_3', 'Sneakers blu', 'Superga', 75, '', foto: 'https://cdn.shopify.com/s/files/1/0653/4224/3073/files/UBS000010___933_23bfa48a-2cd9-4a9c-861e-1b55303c53c4.jpg?width=500', url: 'https://www.superga.com/it/products/le-superga-unisex-2750-cotu-classic-blue-navy-s000010-933'),
  ]),
  Prodotto('lm_giacca', 'Giacca marrone e jeans', 'Colorful Standard · Armedangels · Superga', 489.9, '', pezzi: ['giacca_scamosciata', 'maglione_panna', 'jeans_blu', 'chelsea'], articoli: [
    Prodotto('lm_giacca_0', 'Giacca marrone', 'Colorful Standard', 135, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS4008_Male_WorkwearJacket-CedarBrown_2_eae25bb5-946d-4903-ab73-bba153fef370.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/organic-workwear-jacket-cedar-brown'),
    Prodotto('lm_giacca_1', 'Maglione avorio', 'Colorful Standard', 105, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS5083_Male_ClassicMerinoWoolCrew-IvoryWhite_2_22f80f87-3a05-4eba-8085-df5ed024d828.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/merino-wool-crew-crewneck-ivory-white-male'),
    Prodotto('lm_giacca_2', 'Jeans blu', 'Armedangels', 109.9, '', foto: 'https://cdn.shopify.com/s/files/1/0915/0850/6949/files/30008780-3672_101.jpg?width=500', url: 'https://www.armedangels.com/products/maadox-classic-straight-jeans-ligure'),
    Prodotto('lm_giacca_3', 'Scarponcini marroni', 'Superga', 140, '', foto: 'https://cdn.shopify.com/s/files/1/0653/4224/3073/files/UBS11C18W___APP_c0efe6f5-d0fd-4922-993f-b3c99c2b120d.jpg?width=500', url: 'https://www.superga.com/it/products/ankle-boots-unisex-2341-alpina-suede-total-dk-chocolate-s11c18w-no-team-app'),
  ]),
  Prodotto('lm_denim', 'Denim e écru', 'Armedangels · Colorful Standard · Ecoalf · Superga', 359.8, '', pezzi: ['giacca_denim', 'tshirt_bianca', 'pantaloni_bianchi', 'sneakers_bianche'], articoli: [
    Prodotto('lm_denim_0', 'Giacca di jeans', 'Armedangels', 119.9, '', foto: 'https://cdn.shopify.com/s/files/1/0915/0850/6949/files/30008779-3672_101.jpg?width=500', url: 'https://www.armedangels.com/products/aashton-jeansjacke-ligure'),
    Prodotto('lm_denim_1', 'T-shirt bianca', 'Colorful Standard', 35, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS1001_Male_ClassicOrganicTee-OpticalWhite_2_9c415287-e5c1-4a31-9405-b524ab40a4ba.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/classic-organic-tee-t-shirt-optical-white-male'),
    Prodotto('lm_denim_2', 'Jeans écru', 'Ecoalf', 129.9, '', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/ARIZONAALF-PANTS-MAN-725_1.jpg?width=500', url: 'https://ecoalf.com/products/arizonaalf-pants-man-off-white-denim-ss26'),
    Prodotto('lm_denim_3', 'Sneakers bianche', 'Superga', 75, '', foto: 'https://cdn.shopify.com/s/files/1/0653/4224/3073/files/UBS000010___901_37c50af0-c975-49a5-b932-1d187c2d91ba.jpg?width=500', url: 'https://www.superga.com/it/products/le-superga-unisex-2750-cotu-classic-white-s000010-901'),
  ]),
  Prodotto('lm_chino', 'Giacca blu e chino', 'Colorful Standard · Armedangels · Superga', 474.9, '', pezzi: ['cappotto_navy', 'camicia_azzurra', 'chino_beige', 'sneakers_bianche'], articoli: [
    Prodotto('lm_chino_0', 'Giacca blu', 'Colorful Standard', 135, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS4008_Male_WorkwearJacket-NavyBlue_2_ae68ad87-673b-4b07-aab6-6bbec85c9c60.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/organic-workwear-jacket-navy-blue'),
    Prodotto('lm_chino_1', 'Camicia azzurra', 'Colorful Standard', 100, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS4006_Male_OrganicFlannelShirt-PolarBlue_2.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/organic-flannel-shirt-polar-blue-male'),
    Prodotto('lm_chino_2', 'Chino beige', 'Armedangels', 99.9, '', foto: 'https://cdn.shopify.com/s/files/1/0915/0850/6949/files/30006964-2248_101.jpg?width=500', url: 'https://www.armedangels.com/products/aaster-sand-stone'),
    Prodotto('lm_chino_3', 'Sneakers camoscio', 'Superga', 140, '', foto: 'https://cdn.shopify.com/s/files/1/0653/4224/3073/files/UBS3148NW___AOA_2ee84cd5-89cb-46df-8be5-4a3b1fd828c8.jpg?width=500', url: 'https://www.superga.com/it/products/sneakers-unisex-2432-works-suede-flesh-out-brown-brique-off-white-s3148nw-aoa'),
  ]),
  Prodotto('lm_felpa', 'Felpa e cargo', 'Colorful Standard · Ecoalf', 349.8, '', pezzi: ['felpa_zip_grigia', 'tshirt_bianca', 'cargo_verde', 'sneakers_bianche'], articoli: [
    Prodotto('lm_felpa_0', 'Felpa grigia', 'Colorful Standard', 95, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS1016_Male_OrganicOversizedZipHood-HeatherGrey_2___new.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/organic-oversized-zip-hood-heather-grey-male'),
    Prodotto('lm_felpa_1', 'T-shirt bianca', 'Colorful Standard', 35, '', foto: 'https://cdn.shopify.com/s/files/1/0053/5615/9064/files/CS1001_Male_ClassicOrganicTee-OpticalWhite_2_9c415287-e5c1-4a31-9405-b524ab40a4ba.jpg?width=500', url: 'https://colorfulstandard.com/en-it/products/classic-organic-tee-t-shirt-optical-white-male'),
    Prodotto('lm_felpa_2', 'Cargo verdi', 'Ecoalf', 129.9, '', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCMGAPAETHIC0755W26-500_1_98910513-b8d4-42fc-8f9c-7cbd5e903f56.jpg?width=500', url: 'https://ecoalf.com/products/ethicargo-pantalon-hombre-cipres-aw26'),
    Prodotto('lm_felpa_3', 'Sneakers bianche', 'Ecoalf', 89.9, '', foto: 'https://cdn.shopify.com/s/files/1/0553/2804/7279/files/MCMSHSNSTREN0072W26-000_1_4b74309c-fc5a-42a4-b676-1ca9482e51c0.jpg?width=500', url: 'https://ecoalf.com/products/strenk-zapatilla-hombre-blanco-aw26'),
  ]),
];

Outfit _o(String id, String nome, String occ, String dress, String capi, {bool mio = false, bool pref = false}) =>
    Outfit(id: id, nome: nome, occ: occ, dress: dress, img: _fotoDiverse.contains(id) || id.startsWith('uomo_') ? null : id, capi: capi.split(' '), mio: mio, pref: pref, tag: [occ, dress]);

List<Outfit> _seedOutfit() => [
      _o('oggi', 'Piumino e pantaloni', 'Università', 'Casual', 'piumino_crema maglione_navy pantaloni_marroni mocassini_neri berretto_panna'),
      _o('lezione', 'Lezione', 'Università', 'Casual', 'trench_corto maglione_panna denim_indaco stivaletti_cuoio', mio: true, pref: true),
      _o('weekend', 'Weekend', 'Università', 'Casual', 'piumino_verde maglione_panna pantaloni_neri mocassini_neri', mio: true),
      _o('softblue', 'Soft blue', 'Università', 'Elegante', 'camicia_azzurra pantaloni_bianchi mocassini_bordeaux', mio: true),
      _o('denim', 'Denim layer', 'Università', 'Casual', 'giacca_denim tshirt_bianca pantaloni_bianchi mocassini_marroni', mio: true),
      _o('uni_sport', 'Felpa e cargo', 'Università', 'Sportivo', 'felpa_grigia cargo_verde sneakers_running'),
      _o('colloquio', 'Colloquio', 'Ufficio', 'Elegante', 'blazer_bordeaux blusa_panna pantaloni_panna mocassini_bordeaux', mio: true),
      _o('blazer', 'Blazer antracite', 'Ufficio', 'Formale', 'blazer_antracite camicia_bianca pantaloni_grigi mocassini_neri', mio: true),
      _o('cognac', 'Giacca scamosciata', 'Ufficio', 'Casual', 'giacca_scamosciata dolcevita_nero gonna_nera stivali_neri', mio: true, pref: true),
      _o('uff_eleg', 'Blusa e tubino', 'Ufficio', 'Elegante', 'blusa_panna gonna_bordeaux decollete'),
      _o('uff_form', 'Completo nero', 'Ufficio', 'Formale', 'blazer_antracite camicia_bianca pantaloni_neri decollete'),
      _o('bordeaux', 'Bordeaux chic', 'Serata', 'Casual', 'maglione_bordeaux pantaloni_grigi sneakers_bianche', mio: true),
      _o('aperitivo', 'Aperitivo del venerdì', 'Serata', 'Elegante', 'abito_verde sandali', mio: true, pref: true),
      _o('ser_eleg', 'Abito Eden', 'Serata', 'Elegante', 'abito_eden sandali'),
      _o('ser_form', 'Abito Bordeaux', 'Serata', 'Formale', 'abito_bordeaux sandali'),
      _o('ser_sport', 'Felpa e cargo', 'Serata', 'Sportivo', 'felpa_zip_grigia tshirt_nera cargo_beige sneakers_bianche'),
      _o('felpa', 'Felpa perla', 'Sport', 'Casual', 'felpa_zip_grigia tshirt_bianca cargo_beige sneakers_running', mio: true),
      _o('spo_eleg', 'Azzurro e bianco', 'Sport', 'Elegante', 'camicia_azzurra pantaloni_bianchi mocassini_bordeaux'),
      _o('spo_sport', 'Allenamento', 'Sport', 'Sportivo', 'felpa_bianca cargo_beige sneakers_running'),
      _o('look1', 'Look per te 1', 'Look', 'Casual', 'cappotto_navy maglione_panna pantaloni_marroni mocassini_neri berretto_panna'),
      _o('look2', 'Look per te 2', 'Look', 'Casual', 'giacca_scamosciata maglione_panna pantaloni_marroni sneakers_bianche'),
      _o('look4', 'Look per te 3', 'Look', 'Elegante', 'cappotto_bordeaux blusa_panna pantaloni_neri mocassini_neri'),
    ];

/// Looks for a man's profile where the ones above need women's garments. The others are shared.
List<Outfit> _seedUomo() => [
      _o('uomo_lezione', 'Cappotto e dolcevita', 'Università', 'Elegante', 'cappotto_navy dolcevita_nero pantaloni_grigi mocassini_neri', mio: true, pref: true),
      _o('uomo_formale', 'Blazer e camicia', 'Università', 'Formale', 'blazer_antracite camicia_azzurra pantaloni_grigi mocassini_bordeaux', mio: true),
      _o('uomo_sport', 'Zip grigia', 'Università', 'Sportivo', 'felpa_zip_grigia tshirt_nera cargo_verde sneakers_running'),
      _o('uomo_colloquio', 'Colloquio', 'Ufficio', 'Elegante', 'blazer_antracite camicia_oxford pantaloni_marroni mocassini_bordeaux', mio: true),
      _o('uomo_completo', 'Completo grigio', 'Ufficio', 'Formale', 'blazer_antracite camicia_azzurra pantaloni_grigi mocassini_neri'),
      _o('uomo_scamosciata', 'Giacca scamosciata', 'Ufficio', 'Casual', 'giacca_scamosciata maglione_sabbia denim_indaco chelsea', mio: true, pref: true),
      _o('uomo_aperitivo', 'Aperitivo del venerdì', 'Serata', 'Elegante', 'cappotto_marrone dolcevita_nero pantaloni_neri mocassini_neri', mio: true, pref: true),
      _o('uomo_serata', 'Serata formale', 'Serata', 'Formale', 'blazer_antracite camicia_oxford pantaloni_neri mocassini_neri'),
      _o('uomo_corsa', 'Allenamento', 'Sport', 'Sportivo', 'tshirt_bianca cargo_verde sneakers_running'),
      _o('uomo_look', 'Look per te 3', 'Look', 'Elegante', 'cappotto_navy dolcevita_nero pantaloni_marroni mocassini_neri'),
    ];
final _idUomo = {for (final o in _seedUomo()) o.id}, _idComuni = {for (final o in _seedOutfit()) o.id};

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
final _reTinte = <String, RegExp>{};
bool haTinta(String capo, String tinta) => (_reTinte[tinta] ??= RegExp(tinte[tinta]?.$2 ?? RegExp.escape(tinta.toLowerCase()))).hasMatch(capo.toLowerCase());

/// Colour season palettes, 0xAARRGGBB.
const palette = {
  'Primavera': [0xfff48c6c, 0xfff6c453, 0xff8bc168, 0xff5bc0bc, 0xffffb7a0, 0xfffbe3a2, 0xffe8604c, 0xffc89b5a],
  'Estate': [0xffa7b8dc, 0xffd9a5b3, 0xff9bb0a0, 0xff836f96, 0xffc4cfe0, 0xffb7879a, 0xff6f87a8, 0xffe5d5dc],
  'Autunno': [0xff994c21, 0xffb8821b, 0xff6b7532, 0xff6b1937, 0xff1d5b5a, 0xff8c3226, 0xffd3b282, 0xff4b3222],
  'Inverno': [0xff111111, 0xffb0002a, 0xff1f3d8f, 0xfff3f4f8, 0xff006b54, 0xff5b1a6e, 0xffd6005f, 0xff8b98a8],
};
String _esa(int c) => (c & 0xffffff).toRadixString(16).padLeft(6, '0');
/// Colours that suit each season of the colour analysis.
const armocromie = {
  'Primavera': ['Corallo', 'Pesca', 'Arancione', 'Vaniglia', 'Giallo', 'Menta', 'Lime', 'Beige', 'Cammello', 'Panna'],
  'Estate': ['Azzurro', 'Denim', 'Navy', 'Lilla', 'Lavanda', 'Cipria', 'Rosa', 'Malva', 'Grigio'],
  'Autunno': ['Mattone', 'Bordeaux', 'Terracotta', 'Ruggine', 'Senape', 'Ocra', 'Verde oliva', 'Beige', 'Cammello', 'Marrone', 'Cacao', 'Panna'],
  'Inverno': ['Rosso', 'Verde', 'Blu', 'Navy', 'Viola', 'Prugna', 'Fucsia', 'Bianco', 'Grigio', 'Nero'],
};

class Store extends ChangeNotifier {
  String nome = '', email = '', casa = '', stagione = '', stagioneFatta = '', occ = 'Università', dress = '', sesso = '', eta = '';
  bool avviato = false, casaAuto = false, notMattina = true, notStagione = true, notLavare = true, esempio = true;
  String taglieTop = 'M', tagliePant = '42', taglieScarpe = '39', oraMattina = '7:30';
  int freddo = 2;
  List<String> stili = [], colori = [], posti = [], occasioniSue = []; // only what the user chose, in order: the first is the main one
  List<Capo> capi = [];
  List<Outfit> outfit = [];
  List<Casa> case_ = [];
  List<String> desideri = [], scartati = [];
  List<Dispositivo> dispositivi = _dispositiviIniziali();
  String? oggiId, oggiGiorno;
  Map<String, List<int>> prima = {}; // garments counted by today's confirmations: id -> [last use before, 1 if that put it in the wash list]
  List<List<String>> storia = []; // [day, outfit id], newest first: what was actually worn
  Map<String, Map<String, int>> passati = {}; // garments added afterwards: day -> garment id -> its last use before that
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
    outfit.insertAll(0, [..._seedUomo(), ..._seedOutfit()]);
    desideri = ['p_trench', 'l_trench', 'm_giacca', 'lm_cappotto'];
    if (storia.isEmpty) storia = [for (final (i, id) in const ['lezione', 'weekend', 'denim', 'softblue', 'colloquio', 'aperitivo'].indexed) [DateTime.now().subtract(Duration(days: 1 + i * 2)).toIso8601String().substring(0, 10), id]];
    // The same days for a man: each profile sees only its own looks in the history.
    const suoi = {'lezione': 'uomo_lezione', 'softblue': 'uomo_formale', 'colloquio': 'uomo_colloquio', 'aperitivo': 'uomo_aperitivo'};
    storia = [for (final x in storia) ...[x, if (suoi[x[1]] case final id?) if (!storia.any((y) => y[1] == id)) [x[0], id]]];
    esempio = true;
    if (uomo) _taglie();
    taglieEsempio();
  }

  /// The demo garments take the user's own sizes (the first chosen for each kind).
  void taglieEsempio() {
    String prima(String s) => s.split(' · ').first;
    for (final c in capi) {
      final v = c.cat == 5 || !_idCapi.contains(c.id) ? '' : prima(c.cat == 1 ? tagliePant : c.cat == 4 ? taglieScarpe : taglieTop);
      if (v.isNotEmpty) c.taglia = v;
    }
  }

  /// End of the sign-up questions: Oggi opens on the user's main occasion, the demo garments get the user's sizes.
  void applicaQuestionario() {
    occ = occasioneMia;
    dress = '';
    taglieEsempio();
  }

  /// Wardrobe, looks and shopping follow the profile. Nothing is deleted: going back shows everything again.
  void cambiaSesso(String v) {
    final era = uomo;
    sesso = v;
    if (era != uomo) _taglie();
  }

  /// Default sizes (never a choice made by the user), and those of the demo garments.
  void _taglie() {
    final (pd, sd) = uomo ? ('42', '39') : ('48', '43');
    final (pa, sa) = uomo ? ('48', '43') : ('42', '39');
    if (tagliePant == pd && taglieScarpe == sd) {
      tagliePant = pa;
      taglieScarpe = sa;
    }
    for (final c in capi) {
      if (_idCapi.contains(c.id) && c.taglia == (c.cat == 1 ? pd : c.cat == 4 ? sd : '')) c.taglia = c.cat == 1 ? pa : sa;
    }
  }
  static final _demo = capiEsempio();
  Map<String, String> get _stili => (sesso == 'Donna' ? _stiliDonna : _stiliUomo)[eta.isEmpty ? 1 : fasceEta.indexOf(eta) ~/ 2];

  /// The garments that show [stile] to this user, also when the demo wardrobe is out.
  List<Capo> esempioStile(String stile) => [for (final id in _stili[stile]!.split(' ')) _demo.firstWhere((c) => c.id == id)];

  /// The garments seen in those pictures weigh a little in the proposals: what was chosen is what comes.
  bool _daStile(Capo c, String stile) => (eta.isNotEmpty || sesso.isNotEmpty) && (_stili[stile]?.split(' ').contains(c.id) ?? false);
  static final _idCapi = {for (final c in capiEsempio()) c.id};

  void reset() {
    capi = [];
    viste = [];
    outfit = [];
    storia = [];
    passati = {};
    case_ = [];
    casa = '';
    nome = email = sesso = eta = stagioneFatta = stagione = '';
    stili = [];
    colori = [];
    posti = [];
    occasioniSue = [];
    freddo = 2;
    taglieTop = 'M';
    tagliePant = '42';
    taglieScarpe = '39';
    caricaEsempio();
    scartati = [];
    dispositivi = _dispositiviIniziali();
    chat = [];
    oggiId = oggiGiorno = null;
    prima = {};
    occ = 'Università';
    dress = '';
    avviato = casaAuto = false;
  }

  Map toJson() => {'nome': nome, 'sesso': sesso, 'eta': eta, 'storia': storia, 'pa': passati, 'email': email, 'casa': casa, 'stagione': stagione, 'sf': stagioneFatta, 'occ': occ, 'dress': dress, 'avviato': avviato, 'casaAuto': casaAuto, 'nm': notMattina, 'ns': notStagione, 'nl': notLavare, 'es': esempio, 'tt': taglieTop, 'tp': tagliePant, 'ts': taglieScarpe, 'om': oraMattina, 'fr': freddo, 'stili': stili, 'colori': colori, 'posti': posti, 'os': occasioniSue, 'capi': capi, 'outfit': outfit, 'case': case_, 'des': desideri, 'sca': scartati, 'dis': const [], 'dv': dispositivi, 'oi': oggiId, 'og': oggiGiorno, 'pr': prima, 'chat': chat, 'nv': viste, 'mu': true, 'dc': true};
  void _from(Map m) {
    sesso = m['sesso'] ?? ''; eta = m['eta'] ?? ''; storia = [for (final x in m['storia'] ?? const []) [...x]]; passati = {for (final e in ((m['pa'] ?? const {}) as Map).entries) e.key: {...e.value}};
    nome = m['nome']; email = m['email']; casa = m['casa']; stagione = m['stagione']; occ = m['occ']; dress = m['dress'];
    avviato = m['avviato']; casaAuto = m['casaAuto']; notMattina = m['nm']; notStagione = m['ns']; notLavare = m['nl']; esempio = m['es'];
    taglieTop = m['tt']; tagliePant = m['tp']; taglieScarpe = m['ts']; oraMattina = m['om']; freddo = m['fr'];
    stili = [...m['stili']]; colori = [...m['colori']]; posti = [...m['posti']]; occasioniSue = [...?m['os']];
    capi = [for (final x in m['capi']) Capo.from(x)];
    outfit = [for (final x in m['outfit']) Outfit.from(x)];
    case_ = [for (final x in m['case']) Casa.from(x)];
    // Saves from the first release came with invented homes: drop them, keep the garments.
    for (final c in [...case_]) {
      if (const ['casa principale', 'casa genitori', 'casa al mare'].contains(c.desc)) eliminaCasa(c.nome, case_.where((x) => x.nome != c.nome).firstOrNull?.nome ?? '');
    }
    desideri = [...m['des']]; scartati = [...m['sca']]; dispositivi = m['dv'] == null ? _dispositiviIniziali() : [for (final x in m['dv']) Dispositivo.from(x)];
    viste = [...?m['nv']];
    oggiId = m['oi']; oggiGiorno = m['og'];
    prima = {for (final e in ((m['pr'] ?? const {}) as Map).entries) e.key: [...e.value]};
    if (m['pr'] == null && oggiGiorno == _oggi) prima = {for (final id in look(oggiId)?.capi ?? const <String>[]) id: [capo(id)?.ultimo ?? 0, 1]}; // older saves: the last use before is unknown
    chat = [for (final x in m['chat']) [...x]];
    // Older saves: no looks for a man, and wished garments kept as if they were favourites.
    if (esempio && m['mu'] != true) {
      outfit.insertAll(0, [for (final o in _seedUomo()) if (look(o.id) == null && o.capi.every((id) => capo(id) != null)) o]);
      desideri.addAll([for (final id in ['m_giacca', 'lm_cappotto']) if (!desideri.contains(id)) id]);
      if (uomo) _taglie();
    }
    if (m['dc'] != true) {
      for (final c in capi) {
        final p = c.foto ? null : _dressPrima[c.id];
        if (p != null && setEquals(c.dress.toSet(), {for (final x in p.split('')) dresscode[_drK.indexOf(x)]})) c.dress = [..._demo.firstWhere((d) => d.id == c.id).dress];
      }
      final nuovi = {for (final o in [..._seedOutfit(), ..._seedUomo()]) o.id: o};
      for (final o in outfit) {
        final p = _lookPrima[o.id], n = nuovi[o.id];
        if (p == null || n == null || o.dress != p.$2 || o.capi.join(' ') != p.$3 || !n.capi.every((id) => capo(id) != null)) continue;
        if (o.nome == p.$1) o.nome = n.nome;
        o.tag = [for (final x in o.tag) x == p.$2 ? n.dress : x];
        o..dress = n.dress..capi = [...n.capi]..img = n.img;
      }
    }
    for (final c in capi) {
      if (c.desiderato) c..deposito = true..salvato = false;
    }
    stagioneFatta = m['sf'] ?? (nelDeposito.isNotEmpty ? stagioneOra() : '');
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
    final lav = daLavare.length, fer = fermi, st = stagioneOra(), fuori = stagioneFatta == st ? 0 : attivi.where((c) => !fer.contains(c) && c.stag.isNotEmpty && !c.stag.contains(st)).length;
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

  bool get uomo => sesso == 'Uomo';
  bool _nascosto(Capo c) => uomo && !c.foto && _soloDonna.contains(c.id);
  bool _nascosta(Outfit o) => uomo ? _idComuni.contains(o.id) && pezzi(o).any(_nascosto) : _idUomo.contains(o.id);
  /// The user's garments, stored ones included: no wishes, no demo garments of the other profile.
  List<Capo> get posseduti => [for (final c in capi) if (!c.desiderato && !_nascosto(c)) c];
  List<Capo> get desiderati => [for (final c in capi) if (c.desiderato) c];
  int get quantiDesideri => desiderati.length + [...capiShop, ...lookShop].where((p) => desideri.contains(p.id)).length;
  List<Outfit> get looks => [for (final o in outfit) if (!_nascosta(o)) o];
  /// Shop products for the profile; without a choice, or with "Altro", both lines.
  List<Prodotto> get capiShop => [if (!uomo) ...negozio, if (sesso != 'Donna') ...negozioUomo];
  /// What Shopping proposes: nothing that looks like a garment already owned.
  List<Prodotto> get nuoviShop => _ordina([for (final p in capiShop) if (!scartati.contains(p.id) && (p.nuovo || !posseduti.any((c) => c.id == p.capo))) p], _amati);
  List<Prodotto> get lookShop => _ordina([if (!uomo) ...negozioLook, if (sesso != 'Donna') ...negozioLookUomo], _amati);

  // ---- the user's answers
  /// Highest score first; equal scores keep their order.
  static List<T> _ordina<T>(List<T> l, double Function(T) voto) {
    final v = [for (final (i, x) in l.indexed) (voto(x), i, x)]..sort((a, b) => a.$1 == b.$1 ? a.$2 - b.$2 : b.$1.compareTo(a.$1));
    return [for (final x in v) x.$3];
  }

  /// Favourite colours among the products to buy.
  double _amati(Prodotto p) => colori.where((k) => [p, ...p.articoli].any((x) => haTinta(x.nome, k))).length * 1.0;

  /// The user's places first, then the others.
  List<String> get occasioniMie => [...posti.where(occasioni.contains), ...occasioniSue, ...occasioni.where((o) => !posti.contains(o))];

  /// The menu in Oggi: only the chosen places and the user's own occasions (all of them when nothing was chosen).
  List<String> get occasioniMenu => [if (posti.any(occasioni.contains)) ...posti.where(occasioni.contains) else ...occasioni, ...occasioniSue];

  /// Adds an occasion to the menu and returns its name there; one that already exists is not duplicated. Null = empty text.
  String? aggiungiOccasione(String testo) {
    final s = testo.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (s.isEmpty) return null;
    final gia = [...occasioni, ...occasioniSue].where((o) => o.toLowerCase() == s.toLowerCase()).firstOrNull, n = gia ?? s[0].toUpperCase() + s.substring(1);
    if (!occasioniMenu.contains(n)) (gia == null ? occasioniSue : posti).add(n);
    return n;
  }

  /// Adds a device; without a name it takes the one of its kind. Two devices never share a name.
  Dispositivo aggiungiDispositivo(String tipo, String nome) {
    final base = nome.trim().isEmpty ? tipiDispositivo[tipo]!.$1 : nome.trim();
    var n = base;
    for (var i = 2; dispositivi.any((d) => d.nome.toLowerCase() == n.toLowerCase()); i++) {
      n = '$base $i';
    }
    final d = Dispositivo('d${DateTime.now().microsecondsSinceEpoch}', tipo, n);
    dispositivi.add(d);
    return d;
  }

  void togliOccasione(String n) {
    occasioniSue.remove(n);
    if (occ == n) occ = occasioneMia;
  }

  /// Where the user goes most; without an answer the age decides between university and work.
  String get occasioneMia => posti.where(occasioni.contains).firstOrNull ?? (eta.isEmpty || eta == fasceEta[0] || eta == fasceEta[1] ? 'Università' : 'Ufficio');
  String get stileMio => stili.firstOrNull ?? 'Casual';

  /// Changes whenever an answer that reorders the proposals changes.
  String get gusti => '$stili$colori$stagione$freddo$sesso$eta';

  /// How much a garment matches favourite colours (up to 2) and colour season (up to .8).
  double gusto(Capo c) => (_amato(c) ? 2 : 0) + _inPalette(c);
  static final _nomi = <String, bool>{}; // does the name say a colour? Then it wins over the measured one
  bool _amato(Capo c) => colori.any((k) => haTinta(c.nome, k) || (tinte[k] != null && !(_nomi[c.nome] ??= tinte.keys.any((t) => haTinta(c.nome, t))) && distanza(c.hex, _esa(tinte[k]!.$1)) < 30));
  double _inPalette(Capo c) => (palette[stagione] ?? const <int>[]).any((k) => distanza(c.hex, _esa(k)) < 45) || (armocromie[stagione] ?? const <String>[]).any((k) => haTinta(c.nome, k)) ? .8 : 0;

  /// Season of the clothes for this temperature, as the user feels it.
  int get _gradi => meteo.ora + (freddo - 2) * 2;
  String get _stagioneClima => _gradi < 9 ? 'Inverno' : _gradi < 16 ? 'Autunno' : _gradi < 22 ? 'Primavera' : 'Estate';

  /// Order of the looks in Oggi: main style, colours, weather. No answers and no weather = no preference.
  double _votoLook(Outfit o) {
    final p = pezzi(o), s = stili.indexOf(o.dress);
    if (p.isEmpty) return 0;
    double media(double Function(Capo) f) => p.fold(0.0, (a, c) => a + f(c)) / p.length;
    final n = p.where(_amato).length; // one or two garments in a favourite colour, not a head-to-toe look
    return (s < 0 ? 0 : 2 - s * .3) + (n == 0 ? 0 : n <= 2 ? 1 + n / 2 : 1) + media(_inPalette) * 2 + (meteo.noto || freddo != 2 ? media((c) => c.stag.contains(_stagioneClima) ? 1.5 : 0) - (p.any((c) => c.slot == 'fuori') == _gradi < 17 ? 0 : 1) : 0);
  }
  String categoria(int i) => uomo && i == 1 ? 'Pantaloni' : categorie[i];
  List<Capo> get attivi => [for (final c in posseduti) if (!c.deposito) c];
  List<Capo> get nelDeposito => [for (final c in posseduti) if (c.deposito) c];
  List<Capo> get daLavare => [for (final c in posseduti) if (c.lavare) c];
  List<Capo> get inAttesa => [for (final c in posseduti) if (c.attesa.isNotEmpty) c];
  List<Capo> get fermi => [for (final c in attivi) if (c.fermoGiorni > 90 && c.attesa.isEmpty) c]..sort((a, b) => b.fermoGiorni - a.fermoGiorni);
  List<Outfit> get miei => [for (final o in looks) if (o.mio) o];
  List<(String, Outfit)> get indossati => [for (final [g, id] in storia) if (look(id) case final o?) if (!_nascosta(o)) (g, o)];
  int get usatiPct => attivi.isEmpty ? 0 : (100 * attivi.where((c) => c.fermoGiorni <= 90).length / attivi.length).round();
  int inCasa(String n) => attivi.where((c) => c.casa == n).length;
  List<Capo> pezzi(Outfit o) => [for (final id in o.capi) ?capo(id)];
  /// Days filled in by hand with the garments still owned, newest first.
  List<(String, List<Capo>)> get giorniPassati => [
        for (final g in passati.keys.toList()..sort((a, b) => b.compareTo(a)))
          if ([for (final id in passati[g]!.keys) ?capo(id)] case final l when l.any(posseduti.contains)) (g, l),
      ];
  int get nIndossati => indossati.length + giorniPassati.length;
  static String get _oggi => DateTime.now().toIso8601String().substring(0, 10);
  Outfit? get confermato => switch (oggiGiorno == _oggi ? look(oggiId) : null) { final o? when !_nascosta(o) => o, _ => null };

  /// Every look confirmed today, latest first.
  List<Outfit> get diOggi => [if (oggiGiorno == _oggi) for (final (g, o) in indossati) if (g == _oggi) o];

  /// What a look lacks to be worn, empty when complete: a saved look loses the garments that leave the wardrobe.
  String manca(Outfit o) {
    bool ha(String s) => pezzi(o).any((c) => c.slot == s);
    return [
      if (!ha('abito') && !ha('sopra')) 'un sopra',
      if (!ha('abito') && !ha('sotto')) 'un sotto',
      if (!ha('scarpe') && attivi.any((c) => c.slot == 'scarpe')) 'le scarpe',
    ].join(' e ');
  }

  /// Automatic proposals only: whatever the user picks by hand is never filtered.
  bool _adatto(Capo c) => !uomo || !(c.slot == 'abito' || c.pk == 'skirt');
  bool _ok(Outfit o) => o.capi.every((id) => capo(id) != null) && pezzi(o).every((c) => c.libero) && manca(o).isEmpty;

  /// Looks for the current occasion, best match with the user's answers first. Without a dresscode the demo looks
  /// follow the chosen styles; generated ones fill in so there are always three.
  List<Outfit> proposte() {
    final tutti = [for (final o in looks) if (o.occ == occ && (dress.isEmpty || o.dress == dress) && _ok(o) && (o.mio || pezzi(o).every(_adatto))) o];
    bool suo(Outfit o) => dress.isNotEmpty || stili.isEmpty || stili.contains(o.dress) || !(_idComuni.contains(o.id) || _idUomo.contains(o.id));
    final r = tutti.where(suo).toList();
    final ord = _ordina(r, _votoLook);
    // No look with a favourite colour: one place is left for a generated one that has it.
    final colorati = colori.isEmpty || r.any((o) => pezzi(o).any(_amato));
    r..clear()..addAll(dress.isEmpty ? ord.take(colorati ? 3 : 2) : ord);
    for (var i = 0; r.length < 3 && i < 16; i++) {
      final g = genera(occ, dress.isNotEmpty ? dress : stili.isEmpty ? 'Casual' : stili[i % stili.length], seed: i + 1, pesoGusto: colorati ? 1 : 2.5);
      if (g != null && !r.any((o) => setEquals(o.capi.toSet(), g.capi.toSet()))) {
        final base = g.nome;
        for (var n = 2; r.any((o) => o.nome == g.nome); n++) {
          g.nome = '$base $n';
        }
        r.add(look(g.id) ?? g);
      }
    }
    final l = _ordina(r, _votoLook);
    r..clear()..addAll(l)..addAll(_ordina(tutti.where((o) => !suo(o)).toList(), _votoLook).take(max(0, 3 - l.length))); // demo looks of other styles only fill the gaps
    for (final c in diOggi.reversed) {
      if (c.occ == occ && !r.any((o) => o.id == c.id)) r.insert(0, c);
    }
    return r;
  }

  String stagioneOra() {
    final m = DateTime.now().month;
    return m >= 3 && m <= 5 ? 'Primavera' : m >= 6 && m <= 8 ? 'Estate' : m >= 9 && m <= 11 ? 'Autunno' : 'Inverno';
  }

  /// Rule-based stylist: scores garments by occasion, dresscode, weather, palette and rest time.
  Outfit? genera(String occ, String dress, {int seed = 0, List<String> con = const [], String? colore, bool cappotto = false, double pesoGusto = 1}) {
    final r = Random(seed * 97 + occ.hashCode % 1000 + dress.hashCode % 100);
    final t = _gradi, st = _stagioneClima, come = occasioni.contains(occ) ? occ : occasioneSimile(occ), inCasa = come == 'Casa';
    var amati = 0; // garments in a favourite colour picked so far: the first counts in full, the second less, then no more
    double voto(Capo c) => ((inCasa ? c.dress.contains('Casual') || c.dress.contains('Sportivo') : c.occ.contains(occ) || c.occ.contains(come)) ? 3 : 0) + (c.dress.contains(dress) ? 3 : c.dress.isEmpty ? 0 : -8) + (c.stag.contains(st) ? 2.5 : 0) + (c.casa == casa ? 1.5 : 0) + (_amato(c) ? const [2, .6, -2][min(amati, 2)] * pesoGusto : 0) + _inPalette(c) + (_daStile(c, dress) ? 1.5 : 0) + (colore != null && c.nome.toLowerCase().contains(colore.toLowerCase()) ? 5 : 0) + min(c.fermoGiorni, 60) / 60 + r.nextDouble() * 2.4;
    final fissi = [for (final id in con) ?capo(id)];
    Capo? best(bool Function(Capo) f) {
      final l = [for (final c in attivi) if (c.libero && _adatto(c) && f(c)) c];
      if (l.isEmpty) return null;
      final v = {for (final c in l) c: voto(c)};
      final x = l.reduce((a, b) => v[a]! >= v[b]! ? a : b);
      if (_amato(x)) amati++;
      return x;
    }
    amati = fissi.where(_amato).length;
    Capo? s(String slot, [bool Function(Capo)? f]) => fissi.where((c) => c.slot == slot).firstOrNull ?? best((c) => c.slot == slot && (f == null || f(c)));
    final abito = fissi.any((c) => c.slot == 'abito') || (!fissi.any((c) => c.slot == 'sopra' || c.slot == 'sotto') && dress != 'Sportivo' && !uomo && ['Serata', 'Cerimonia', 'Festa'].contains(come) && r.nextBool());
    final out = <Capo?>[
      if ((t < 17 && !inCasa) || cappotto || fissi.any((c) => c.slot == 'fuori')) s('fuori', cappotto ? (c) => c.pk == 'coat' : null)
      else if (dress == 'Formale' && !inCasa && !abito && t < 27) s('fuori', (c) => c.pk == 'jacket' && c.dress.contains('Formale')), // a formal look has its blazer
      if (abito) s('abito') else ...[s('sopra'), s('sotto')],
      s('scarpe'),
      if ((t < 8 && !inCasa) || fissi.any((c) => c.slot == 'testa')) s('testa', (c) => c.dress.contains(dress)),
      if (fissi.any((c) => c.slot == 'borsa') || (dress == 'Elegante' && !inCasa)) s('borsa', (c) => c.dress.contains(dress)),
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

  /// Confirms a look for today, next to the ones already confirmed or, with [sostituisci], in their place.
  void indossa(Outfit o, {bool sostituisci = false}) {
    if (look(o.id) == null) outfit.add(o);
    if (oggiGiorno != _oggi) prima = {};
    if (sostituisci) {
      for (final x in diOggi) {
        annulla(x.id);
      }
    }
    oggiId = o.id;
    oggiGiorno = _oggi;
    storia..removeWhere((x) => x[0] == _oggi && x[1] == o.id)..insert(0, [_oggi, o.id]);
    for (final c in pezzi(o)) {
      if (prima.containsKey(c.id)) continue; // worn in two looks on the same day: one use
      prima[c.id] = [c.ultimo, !c.lavare && c.usi >= 2 && ['sopra', 'sotto', 'abito'].contains(c.slot) ? 1 : 0];
      c.volte++;
      c.usi++;
      c.ultimo = DateTime.now().millisecondsSinceEpoch;
      if (c.usi >= 3 && ['sopra', 'sotto', 'abito'].contains(c.slot)) c.lavare = true; // "Entrano in lista dopo 3 utilizzi"
    }
  }

  /// Takes back one of today's looks: its garments return as they were, except those worn in another look of today.
  void annulla(String id) {
    storia.removeWhere((x) => x[0] == _oggi && x[1] == id);
    final altri = {for (final o in diOggi) ...o.capi};
    for (final k in [...prima.keys]) {
      if (altri.contains(k)) continue;
      final [ultimo, lavato] = prima.remove(k)!;
      final c = capo(k);
      if (c == null) continue;
      if (c.volte > 0) c.volte--;
      if (c.usi > 0) c.usi--;
      if (lavato == 1 && c.usi < 3) c.lavare = false;
      final ora = c.ultimo;
      c.ultimo = ultimo;
      for (final MapEntry(key: g, value: m) in passati.entries) { // past days added after the confirmation
        if (m[k] == null) continue;
        if (m[k] == ora) m[k] = ultimo;
        c.ultimo = max(c.ultimo, _ore12(g));
      }
    }
    oggiId = diOggi.firstOrNull?.id;
    if (oggiId == null) oggiGiorno = null;
  }

  static int _ore12(String giorno) => DateTime.parse('$giorno 12:00').millisecondsSinceEpoch;

  /// Garments already registered on [giorno], with an outfit or by hand.
  Set<String> usatiIl(String giorno) => {for (final x in storia) if (x[0] == giorno) ...?look(x[1])?.capi, ...?passati[giorno]?.keys};

  /// Past uses count and move the last use forward, never back. The wash list stays as it is: a wash may have come after.
  void registraPassato(String giorno, Iterable<String> ids) {
    final gia = usatiIl(giorno);
    for (final id in ids) {
      final c = capo(id);
      if (c == null || gia.contains(id)) continue;
      (passati[giorno] ??= {})[id] = c.ultimo;
      c.volte++;
      if (_ore12(giorno) > c.ultimo) c.ultimo = _ore12(giorno);
    }
  }

  void togliPassato(String giorno) {
    final ms = _ore12(giorno);
    for (final MapEntry(key: id, value: prima) in (passati.remove(giorno) ?? const <String, int>{}).entries) {
      for (final g in passati.values) {
        if (g[id] == ms) g[id] = prima;
      }
      final c = capo(id);
      if (c == null) continue;
      if (c.volte > 0) c.volte--;
      if (c.ultimo == ms) c.ultimo = prima;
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

  List<Capo> cerca(String q, {bool deposito = false}) {
    final w = q.toLowerCase().split(RegExp(r'\s+')).where((x) => x.isNotEmpty);
    return [for (final c in deposito ? posseduti : attivi) if (w.every((x) => '${c.nome} ${categorie[c.cat]} ${c.casa} ${c.stag.join(' ')} ${c.occ.join(' ')} ${c.dress.join(' ')} ${c.tag.join(' ')} ${c.brand}'.toLowerCase().contains(x))) c];
  }

  /// Owned garments that could replace a scanned one: same kind (jeans with jeans, never with skirts or trousers) and same colour.
  /// Nothing else is shown to fill the list: an empty one means the garment would be new in the wardrobe.
  List<(Capo, String)> simili(Capo n) {
    final f = famiglia(n), l = <(Capo, String, double)>[];
    for (final c in posseduti) {
      final g = famiglia(c);
      if (c.id == n.id || (g != f && !_affini(f, g))) continue;
      if (!coloreVicino(n, c)) continue;
      l.add((c, g == f ? 'Molto simile' : 'Simile', distanzaLab(n.hex, c.hex) + (_stessaTinta(n, c) ? 0 : 100) + (g == f ? 0 : 1000)));
    }
    l.sort((a, b) => a.$3.compareTo(b.$3));
    return [for (final x in l.take(3)) (x.$1, x.$2)];
  }

  /// Garments worth showing to Relook AI next to a scanned one: those worn in the same place, the likeliest first.
  List<Capo> candidati(Capo n, {bool Function(Capo)? visibile}) {
    final f = famiglia(n);
    double d(Capo c) => distanzaLab(c.hex, n.hex) + (famiglia(c) == f ? 0 : _affini(f, famiglia(c)) ? 100 : 200);
    final l = [for (final c in posseduti) if (c.id != n.id && (visibile == null || visibile(c)) && (c.slot == n.slot || famiglia(c) == f)) c]..sort((a, b) => d(a).compareTo(d(b)));
    return l.take(20).toList();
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

/// Words that tell the kind of a garment. In Italian the noun comes first: the earliest match in the name wins, then the order here.
final _famiglie = [
  for (final (re, f) in const [
    (r'gilet|panciott|smanicat|\bveste?\b', 'gilet'), ('blazer', 'blazer'), ('piumin|parka', 'piumino'), ('montone', 'montone'), ('trench|impermeabil', 'trench'), ('cappott', 'cappotto'), ('pellicc', 'pelliccia'),
    (r'(giacc|giubb)\w* .*(denim|jeans)', 'giacca denim'), (r'(giacc|giubb)\w* .*(pelle|scamosciat)|chiodo', 'giacca pelle'), (r'(giacc|giubb)\w* .*(varsity|bomber)|bomber|varsity', 'bomber'), ('giacc|giubb', 'giacca'),
    ('short|bermuda|pantaloncin', 'shorts'), ('gonn|minigonn', 'gonna'), (r'pantalon\w* .*cargo|cargo', 'cargo'), (r'pantalon\w* .*(denim|jeans)|jeans|denim', 'jeans'), ('leggings', 'leggings'), ('pantalon|chino|velluto', 'pantaloni'),
    (r't-?shirt|magliett', 't-shirt'), (r'\btop\b|canott', 'top'), (r'\bpolo\b', 'polo'), ('camici', 'camicia'), ('blus', 'blusa'),
    (r'felp|hoodie|\bzip\b', 'felpa'), ('cardigan', 'cardigan'), ('dolcevit|lupett', 'dolcevita'), (r'maglion|pullover|\bmaglia\b', 'maglione'),
    (r'(scarpe )?.*(sneaker|running|ginnastica)', 'sneakers'), ('stivalett|anfib|chelsea', 'stivaletti'), ('texan', 'texani'), ('stival', 'stivali'), ('mocassin', 'mocassini'), ('sandal', 'sandali'), (r'd[eé]collet|(scarpe )?.*tacc', 'tacchi'), ('scarp', 'scarpe'),
    ('cuffi|berrett', 'cuffia'), ('basco', 'basco'), ('cappellin', 'cappellino'), ('bucket|pescator', 'bucket'), ('cappell', 'cappello'),
    ('zain', 'zaino'), ('marsupi', 'marsupio'), ('shopper|tote', 'shopper'), ('bors', 'borsa'),
    ('abit|vestit', 'abito'),
  ]) (RegExp(re), f),
];

/// The kind of a garment, finer than its category. The name of a scanned garment comes from Relook AI.
/// A noun that is not listed is a kind of its own: it must never pass for something else of its category.
String famiglia(Capo c) {
  final n = c.nome.toLowerCase().trim();
  var dove = n.length, f = n.split(' ').first;
  for (final (re, k) in _famiglie) {
    final i = n.indexOf(re);
    if (i >= 0 && i < dove) (dove, f) = (i, k);
  }
  return f;
}

/// Kinds easily mistaken for each other in a photo, or a generic name ("scarpe") and its exact kinds.
bool _affini(String a, String b) => const [
      {'blazer', 'giacca'}, {'maglione', 'cardigan'}, {'maglione', 'dolcevita'}, {'camicia', 'blusa'}, {'t-shirt', 'top'}, {'borsa', 'shopper'},
      {'scarpe', 'sneakers'}, {'scarpe', 'stivaletti'}, {'scarpe', 'mocassini'}, {'scarpe', 'sandali'}, {'scarpe', 'tacchi'},
      {'cappello', 'cuffia'}, {'cappello', 'basco'}, {'cappello', 'cappellino'}, {'cappello', 'bucket'},
    ].any((x) => x.contains(a) && x.contains(b));

/// Colours named in the garment's name. "Jeans" is a kind here, not a colour.
Set<String> _tinteDi(Capo c) => {for (final k in tinte.keys) if (k != 'Denim' && haTinta(c.nome, k)) k};
bool _stessaTinta(Capo a, Capo b) => _tinteDi(a).intersection(_tinteDi(b)).isNotEmpty;

/// Same colour to the eye. The name counts more than the pixels, which depend on the light of the photo and miss the details:
/// white sneakers with red stripes are "rosse". Two different colour names never match, unless they are neighbours.
bool coloreVicino(Capo a, Capo b) {
  const vicine = [{'Bianco', 'Panna'}, {'Marrone', 'Cacao'}, {'Blu', 'Navy'}, {'Beige', 'Cammello'}, {'Rosa', 'Cipria'}, {'Lilla', 'Lavanda'}, {'Verde', 'Verde oliva'}];
  final x = _tinteDi(a), y = _tinteDi(b), d = distanzaLab(a.hex, b.hex);
  if (x.intersection(y).isNotEmpty) return d < 22; // the light is forgiven, but sage and bottle green are both "verde"
  if (x.isEmpty || y.isEmpty) return d < (famiglia(a) == famiglia(b) ? 13 : 8);
  return d < 13 && vicine.any((v) => v.any(x.contains) && v.any(y.contains));
}

/// Colour distance in Lab with lightness weighing less: unlike [distanza], black and dark blue are not neighbours. Same weights as nomeCol in relook.js.
double distanzaLab(String a, String b) {
  List<double> lab(String h) {
    final v = int.parse(h, radix: 16);
    final [r, g, l] = [for (final s in const [16, 8, 0]) (v >> s & 255) / 255].map((x) => x > .04045 ? pow((x + .055) / 1.055, 2.4).toDouble() : x / 12.92).toList();
    double f(double x) => x > .008856 ? pow(x, 1 / 3).toDouble() : 7.787 * x + 16 / 116;
    final y = f(r * .2126 + g * .7152 + l * .0722);
    return [116 * y - 16, 500 * (f((r * .4124 + g * .3576 + l * .1805) / .9505) - y), 200 * (y - f((r * .0193 + g * .1192 + l * .9505) / 1.089))];
  }

  final p = lab(a), q = lab(b);
  return sqrt(pow(p[0] - q[0], 2) * .3 + pow(p[1] - q[1], 2) + pow(p[2] - q[2], 2));
}

double distanza(String a, String b) {
  final x = int.parse(a, radix: 16), y = int.parse(b, radix: 16);
  final r = (x >> 16) - (y >> 16), g = (x >> 8 & 255) - (y >> 8 & 255), l = (x & 255) - (y & 255);
  return sqrt(r * r * .9 + g * g * 1.2 + l * l * .9);
}

final app = Store();
