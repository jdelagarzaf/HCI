// Demo wardrobe: id;name;category;3D preset;hex;seasons;occasions;dresscode;home
const seedCapi = '''
giacca_denim;Giacca denim;0;jacket;8699aa;PA;UAV;c;M
trench_corto;Trench corto;0;jacket;b28b66;PA;UOA;ce;M
piumino_crema;Piumino crema;0;jacket;d5cfc7;AI;UV;cs;M
blazer_bordeaux;Blazer bordeaux;0;jacket;3b1c25;PAI;OSC;ef;M
blazer_antracite;Blazer antracite;0;jacket;282725;PAI;OSC;ef;M
felpa_zip_grigia;Felpa con zip grigia;0;hoodie;b0b0b2;PA;PUV;cs;M
varsity;Giacca varsity;0;jacket;1b1d22;PA;UFP;cs;M
giacca_pelle;Giacca pelle;0;jacket;4d372c;PA;SFA;c;M
trench;Trench;0;coat;c9ae8c;PA;OAC;ef;M
cappotto_bordeaux;Cappotto bordeaux;0;coat;4f1c27;AI;OSC;ef;M
cappotto_navy;Cappotto navy;0;coat;22242c;AI;OSC;ef;B
cappotto_marrone;Cappotto marrone;0;coat;382d27;AI;OU;ce;B
pelliccia;Pelliccia;0;coat;e2d8c9;I;SFC;e;B
montone;Montone;0;jacket;c89158;I;UV;c;M
piumino_nero;Piumino nero;0;jacket;302f2f;I;UPV;cs;M
piumino_verde;Piumino verde;0;jacket;333528;I;UV;cs;B
bomber_ruggine;Bomber ruggine;0;jacket;b74d24;PA;UA;c;S
giacca_scamosciata;Giacca scamosciata;0;jacket;38261c;AI;UASO;ce;M
giacca_oliva;Giacca oliva;0;coat;847259;PA;UV;c;B
pantaloni_marroni;Pantaloni marroni;1;pants;705342;AI;UOA;ce;M
jeans_chiari;Jeans chiari;1;pants;8698a9;PEA;UAV;c;M
jeans_scuri;Jeans scuri;1;pants;2a394f;PAI;UAV;c;M
jeans_blu;Jeans blu;1;pants;596574;PAI;UV;c;M
denim_indaco;Denim indaco;1;pants;252a33;PAI;UA;ce;M
pantaloni_bianchi;Pantaloni bianchi;1;pants;e8e3dc;PE;UA;ce;S
pantaloni_panna;Pantaloni panna;1;pants;e2d6c6;PEA;OC;ef;M
pantaloni_grigi;Pantaloni grigi;1;pants;3c3c3c;AI;OS;ef;M
pantaloni_neri;Pantaloni neri;1;pants;232322;PAI;OSF;ef;M
pantaloni_rosa;Pantaloni rosa;1;pants;e8aeb0;PE;AF;ce;S
pantaloni_cacao;Pantaloni cacao;1;pants;7a5944;AI;UO;ce;B
cargo_beige;Cargo beige;1;pants;dcc7a9;PEA;PUV;cs;M
cargo_verde;Cargo verde;1;pants;71724d;PEA;PUV;cs;M
chino_beige;Chino beige;1;pants;bbab93;PEA;OUA;ce;M
velluto_marrone;Velluto marrone;1;pants;2e221b;AI;UO;ce;B
gonna_nera;Gonna nera;1;skirt;31302f;PAI;SF;ce;M
gonna_plisse;Gonna a pieghe nera;1;skirt;191919;PAI;USF;ce;M
gonna_bordeaux;Gonna a tubino bordeaux;1;skirt;491d27;AI;OSC;ef;M
gonna_bianca;Gonna bianca;1;skirt;ede9e4;PE;AF;c;S
gonna_denim;Shorts denim;1;skirt;6f849a;E;UV;c;S
gonna_leo;Gonna leopardata;1;skirt;cdaf8f;PE;SF;ce;M
gonna_rossa;Gonna rossa;1;skirt;ad1029;PEA;SF;e;M
tshirt_bianca;T-shirt bianca;2;tee;d8d7d6;PEAI;UOPASV;cs;M
tshirt_nera;T-shirt nera;2;tee;252527;PEAI;UPSFV;cs;M
tshirt_lilla;T-shirt lilla;2;tee;c9b6da;PE;UA;c;M
top_giallo;Top giallo;2;tee;f5e17b;E;AFV;c;M
top_rosa;Top rosa;2;tee;e9b1b2;E;SF;ce;S
blusa_azzurra;Blusa azzurra;2;shirt;a5b9dc;PE;AC;e;S
maglione_navy;Maglione navy;3;tee;222a3a;AI;UOA;ce;M
maglione_bordeaux;Maglione bordeaux e camicia;3;tee;4b1b24;AI;SOU;ce;M
maglione_panna;Maglione panna;3;tee;e5dbca;AI;UOA;ce;M
maglione_blu;Maglione blu;3;tee;194e98;AI;UV;c;M
maglione_rosso;Maglione rosso;3;tee;b72626;AI;UF;c;B
maglione_sabbia;Maglione sabbia;3;tee;c3bbad;AI;UOV;ce;M
dolcevita_lilla;Dolcevita lilla;3;tee;c6add3;AI;UA;ce;B
dolcevita_nero;Dolcevita nero;3;tee;141414;AI;OSC;ef;M
zip_lime;Zip lime;3;tee;a6b351;PA;PU;s;B
felpa_grigia;Felpa grigia;3;hoodie;6d6d6f;PAI;PUV;cs;M
felpa_bianca;Felpa bianca;3;hoodie;e6e5e6;PAI;PU;cs;M
felpa_beige;Felpa beige;3;hoodie;c9b399;PAI;UPV;cs;M
felpa_gialla;Felpa gialla;3;hoodie;f6d154;PA;PU;cs;S
felpa_blu;Felpa blu;3;hoodie;0a4d96;PAI;PU;cs;B
felpa_panna;Felpa panna;3;hoodie;e4dbd0;PAI;PUV;cs;M
cardigan_rosa;Cardigan rosa;3;tee;e88da6;PA;UA;ce;M
cardigan_verde;Maglione verde;3;tee;197843;AI;UA;c;M
cardigan_antracite;Cardigan antracite;3;tee;2c2b2b;AI;OU;ce;M
sneakers_bianche;Sneakers bianche;4;shoes;d8d1c7;PEAI;UASV;cs;M
sneakers_running;Sneakers running;4;shoes;d1d0ce;PEAI;PV;s;M
sneakers_blu;Sneakers blu;4;shoes;d8d4cf;PEA;UP;cs;M
sneakers_gialle;Sneakers gialle;4;shoes;eeca56;PE;UF;c;S
sneakers_rosa;Sneakers rosa;4;shoes;e6d3d0;PE;UA;c;M
sneakers_rosse;Sneakers rosse;4;shoes;dad4cd;PEA;UP;cs;B
mocassini_neri;Mocassini neri;4;shoes;2d2b2a;PAI;UOA;cef;M
mocassini_marroni;Mocassini chunky;4;shoes;2a2a2a;PAI;UO;ce;M
mocassini_bordeaux;Mocassini bordeaux;4;shoes;2c1712;PAI;OAC;ef;M
stivaletti_cuoio;Stivaletti cuoio;4;shoes;532b13;AI;UA;ce;M
stivali_neri;Stivali neri;4;shoes;121312;AI;SF;ef;M
anfibi;Anfibi;4;shoes;131312;AI;UF;c;B
sandali;Sandali;4;shoes;d7c6b3;E;SCA;ef;S
decollete;Décolleté;4;shoes;111111;PEA;SCO;ef;M
chelsea;Chelsea;4;shoes;302e2b;AI;UOV;ce;M
texani;Texani;4;shoes;734a31;PA;AF;c;S
berretto_panna;Berretto panna;5;;e6d7c9;I;UV;cs;M
cuffia_gialla;Cuffia gialla;5;;edc437;I;PV;cs;B
basco_verde;Basco verde;5;;30562e;AI;UA;ce;M
cappellino;Cappellino;5;;4777b4;PE;PV;cs;S
bucket_rosa;Bucket rosa;5;;ebaeb4;PE;FV;c;S
shopper_panna;Shopper panna;5;;e5daca;PEAI;UOV;ce;M
borsa_gialla;Borsa gialla;5;;e6b519;PE;AF;ce;M
borsa_fucsia;Borsa fucsia;5;;c82858;PE;SF;e;M
borsa_azzurra;Borsa azzurra;5;;98adc7;PE;AC;e;M
borsa_verde;Borsa verde;5;;579445;PEA;SA;e;M
borsa_rossa;Borsa rossa;5;;b51523;PEAI;OSC;ef;M
borsa_arancio;Borsa arancio;5;;ed791b;PE;AF;c;S
borsa_lilla;Borsa lilla;5;;c4b6d7;PE;AF;ce;M
abito_rosso;Abito rosso;6;dress;981b22;PEA;SCF;ef;S
abito_fiori;Abito fiori;6;dress;eecb70;PE;AC;ce;S
abito_azzurro;Abito azzurro;6;dress;b6c8e2;PE;AV;c;S
abito_verde;Abito verde;6;dress;748f4e;PE;SCA;ef;M
abito_fucsia;Abito fucsia;6;dress;d3346d;PE;SF;e;M
abito_nero;Abito nero;6;dress;262425;PAI;SOC;ef;M
abito_panna;Abito panna;6;dress;ece4d5;PA;AO;e;M
abito_portafoglio;Abito a portafoglio;6;dress;cdced2;PE;AV;ce;S
abito_bordeaux;Abito midi bordeaux;6;dress;491824;PAI;SC;ef;M
abito_eden;Abito midi verde Eden;6;dress;17312d;PAI;SC;ef;M
camicia_bianca;Camicia bianca;7;shirt;d8d1ce;PEAI;OUC;ef;M
camicia_oxford;Camicia oxford;7;shirt;9aabc5;PEA;OU;ef;M
camicia_azzurra;Camicia azzurra;7;shirt;b2c3e2;PEA;OUA;ce;M
blusa_panna;Blusa panna con fiocco;7;shirt;e4d9cb;PEA;OSC;ef;M
polo_navy;Polo navy;7;shirt;171a27;PE;UOP;ce;M
polo_arancio;Polo arancio;7;shirt;e88225;PE;AV;c;S
polo_verde;Polo verde;7;shirt;117444;PE;UP;c;M''';
