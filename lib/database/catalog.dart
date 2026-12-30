import 'package:sqflite/sqflite.dart';

const _categories = {
  'Topuri': 'Tricou,Top,Maiou,Bluză,Cămașă,Body,Polo',
  'Tricotaje': 'Pulover,Cardigan,Vestă tricotată,Maletă',
  'Pantaloni':
      'Blugi,Pantaloni eleganți,Cargo,Colanți,Pantaloni scurți,Joggers',
  'Fuste': 'Fustă dreaptă,Fustă plisată,Fustă creion,Fustă evazată',
  'Rochii și salopete': 'Rochie,Salopetă',
  'Îmbrăcăminte exterioară': 'Geacă,Palton,Trench,Sacou,Jachetă,Vestă',
  'Îmbrăcăminte sport': 'Hanorac,Trening,Bustieră,Pantaloni sport',
  'Încălțăminte': 'Sneakers,Ghete,Cizme,Sandale,Pantofi,Balerini,Mocasini',
  'Genți': 'Geantă,Rucsac,Clutch,Crossbody',
  'Accesorii': 'Curea,Eșarfă,Pălărie,Șapcă,Mănuși,Ochelari',
};

const _lists = {
  'materials': 'Bumbac,Poliester,Lână,Cașmir,Mătase,In,Vâscoză,Elastan,Poliamidă,Acril,Piele naturală,Piele sintetică,Lyocell,Modal',
  'styles': 'Casual,Smart casual,Elegant,Business,Sport,Streetwear,Minimalist,Romantic,Boho,Vintage,Clasic,Glam',
  'seasons': 'Primăvară,Vară,Toamnă,Iarnă',
  'patterns': 'Uni,Dungi,Carouri,Floral,Animal print,Geometric,Grafic',
  'fits': 'Slim,Regular,Relaxed,Oversized,Fitted',
  'occasions': 'Facultate,Birou,Ieșire în oraș,Eveniment,Sport,Vacanță',
  'brands': 'Zara,H&M,Mango,Reserved,Bershka,Pull&Bear,Nike,Adidas',
};

const _colors = {
  'Alb': 'Alb:FFFFFF,Ivory:FFFFF0,Crem:FFFDD0',
  'Negru': 'Negru:000000,Negru cărbune:222222',
  'Gri': 'Gri deschis:D3D3D3,Gri:808080,Antracit:383E42',
  'Maro': 'Maro:804000,Ciocolatiu:5C3317,Camel:C19A6B,Coniac:9A463D',
  'Bej': 'Bej:F5F5DC,Nisipiu:C2B280,Taupe:8B8589',
  'Albastru': 'Bleu:ADD8E6,Albastru:0000FF,Bleumarin:000080,Denim:1560BD',
  'Verde': 'Verde:008000,Olive:808000,Kaki:BDB76B,Mentă:98FF98,Smarald:50C878',
  'Roșu': 'Roșu:FF0000,Bordo:800020,Vișiniu:722F37',
  'Roz': 'Roz pudrat:E4BFCF,Roz:FFC0CB,Fuchsia:FF00FF',
  'Mov': 'Mov:800080,Lila:C8A2C8,Lavandă:E6E6FA,Violet:8F00FF',
  'Galben': 'Galben:FFFF00,Muștar:FFDB58',
  'Portocaliu': 'Portocaliu:FFA500,Corai:FF7F50,Teracotă:E2725B',
  'Metalic': 'Auriu:FFD700,Argintiu:C0C0C0',
};

void seedCatalog(Batch batch) {
  void add(String table, String name) => batch.insert(table, {
    'name': name,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  _categories.forEach((category, types) {
    add('categories', category);
    for (final type in types.split(',')) {
      batch.rawInsert(
        'INSERT OR IGNORE INTO subcategories(category_id,name) SELECT id,? FROM categories WHERE name=?',
        [type, category],
      );
    }
  });
  _lists.forEach((table, values) {
    for (final value in values.split(',')) {
      add(table, value);
    }
  });
  _colors.forEach((family, values) {
    for (final value in values.split(',')) {
      final parts = value.split(':');
      add('colors', parts.first);
      batch.update(
        'colors',
        {'family': family, 'hex': '#${parts.last}'},
        where: 'name=?',
        whereArgs: [parts.first],
      );
    }
  });
}
