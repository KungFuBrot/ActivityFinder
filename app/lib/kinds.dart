/// Names, icons and colours for kinds of events and places. The keys are those of the data files.
library;

import 'package:material_ui/material_ui.dart';

import 'texts.dart';
import 'ui.dart';

enum Kind {
  musik(Icons.music_note, Color(0xFFB79CFF), 'Musik & Party', 'Music & parties'),
  buehne(Icons.theater_comedy, Color(0xFFFF8F8F), 'Bühne, Kino & Lesung', 'Stage, film & readings'),
  feste(Icons.celebration, Color(0xFFFFB86B), 'Feste & Märkte', 'Festivals & markets'),
  sport(Icons.sports_soccer, Color(0xFF5DD39E), 'Sport', 'Sport'),
  natur(Icons.hiking, Color(0xFF8ED06C), 'Touren & Natur', 'Tours & nature'),
  kunst(Icons.palette, Color(0xFF6BB8FF), 'Ausstellungen', 'Exhibitions'),
  kurse(Icons.lightbulb, Color(0xFFF2D266), 'Kurse & Vorträge', 'Courses & talks'),
  essen(Icons.restaurant, Color(0xFFFF9F7A), 'Essen & Trinken', 'Food & drink'),
  sonst(Icons.groups, Color(0xFFA3ABBB), 'Treffs & mehr', 'Meetups & more');

  const Kind(this.icon, this.color, this.de, this.en);

  final IconData icon;
  final Color color;
  final String de, en;

  static Kind of(String? key) => values.asNameMap()[key] ?? sonst;
}

/// Kinds of places are filtered in these groups.
enum PlaceGroup {
  sport(Icons.sports_tennis, Color(0xFF5DD39E), 'Sport & Bewegung', 'Sport & action'),
  water(Icons.pool, Palette.rain, 'Baden', 'Swimming'),
  animals(Icons.pets, Color(0xFFFFB86B), 'Tiere & Parks', 'Animals & parks'),
  play(Icons.toys, Palette.kids, 'Spielplätze', 'Playgrounds'),
  culture(Icons.museum, Color(0xFFB79CFF), 'Museen & Burgen', 'Museums & castles'),
  shows(Icons.movie, Color(0xFFFF8F8F), 'Kino & Theater', 'Cinema & theatre'),
  views(Icons.landscape, Color(0xFF8ED06C), 'Aussicht & Gärten', 'Views & gardens');

  const PlaceGroup(this.icon, this.color, this.de, this.en);

  final IconData icon;
  final Color color;
  final String de, en;
}

enum PlaceKind {
  zoo(Icons.pets, PlaceGroup.animals, 'Zoo & Tierpark', 'Zoo'),
  park(Icons.attractions, PlaceGroup.animals, 'Freizeitpark', 'Theme park'),
  bad(Icons.pool, PlaceGroup.water, 'Schwimmbad', 'Swimming pool'),
  see(Icons.beach_access, PlaceGroup.water, 'Badestelle', 'Bathing spot'),
  indoor(Icons.toys, PlaceGroup.play, 'Indoor-Spielplatz', 'Indoor playground'),
  spielplatz(Icons.child_friendly, PlaceGroup.play, 'Spielplatz', 'Playground'),
  klettern(Icons.terrain, PlaceGroup.sport, 'Klettern', 'Climbing'),
  minigolf(Icons.golf_course, PlaceGroup.sport, 'Minigolf', 'Mini golf'),
  bowling(Icons.sports_baseball, PlaceGroup.sport, 'Bowling & Kegeln', 'Bowling'),
  eis(Icons.ac_unit, PlaceGroup.sport, 'Eislaufen', 'Ice skating'),
  kart(Icons.sports_motorsports, PlaceGroup.sport, 'Kartbahn', 'Go-karts'),
  rodeln(Icons.downhill_skiing, PlaceGroup.sport, 'Rodelbahn', 'Toboggan run'),
  escape(Icons.lock_open, PlaceGroup.sport, 'Escape Room', 'Escape room'),
  museum(Icons.museum, PlaceGroup.culture, 'Museum', 'Museum'),
  burg(Icons.castle, PlaceGroup.culture, 'Burg & Schloss', 'Castle'),
  kino(Icons.movie, PlaceGroup.shows, 'Kino', 'Cinema'),
  theater(Icons.theater_comedy, PlaceGroup.shows, 'Theater', 'Theatre'),
  stern(Icons.auto_awesome, PlaceGroup.shows, 'Planetarium', 'Planetarium'),
  turm(Icons.cell_tower, PlaceGroup.views, 'Aussichtsturm', 'Lookout tower'),
  garten(Icons.local_florist, PlaceGroup.views, 'Botanischer Garten', 'Botanical garden');

  const PlaceKind(this.icon, this.group, this.de, this.en);

  final IconData icon;
  final PlaceGroup group;
  final String de, en;

  Color get color => group.color;

  /// Good for an outing with children.
  static const family = [zoo, park, bad, indoor, spielplatz, see, eis, minigolf, rodeln, klettern, burg, stern, turm];
}

/// Equipment of camp sites; the letters are those of the data file.
enum Equipment {
  tents('t', Icons.cabin, 'Zelte', 'Tents'),
  caravans('c', Icons.rv_hookup, 'Wohnwagen', 'Caravans'),
  cabins('h', Icons.house, 'Hütten', 'Cabins'),
  power('e', Icons.power, 'Strom', 'Electricity'),
  showers('s', Icons.shower, 'Duschen', 'Showers'),
  washing('w', Icons.local_laundry_service, 'Waschmaschine', 'Washing machine'),
  internet('i', Icons.wifi, 'WLAN', 'Wi-Fi'),
  dogs('d', Icons.pets, 'Hunde erlaubt', 'Dogs allowed'),
  wheelchair('r', Icons.accessible, 'Barrierearm', 'Wheelchair access'),
  dump('o', Icons.water_damage, 'Entsorgung', 'Waste disposal'),
  water('v', Icons.water_drop, 'Trinkwasser', 'Drinking water'),
  pool('b', Icons.pool, 'Schwimmbecken', 'Pool'),
  playground('k', Icons.child_friendly, 'Spielplatz', 'Playground'),
  fire('f', Icons.outdoor_grill, 'Feuerstelle oder Grill', 'Campfire or barbecue');

  const Equipment(this.letter, this.icon, this.de, this.en);

  final String letter, de, en;
  final IconData icon;

  /// Offered as filters; the others are too rarely recorded.
  static const filters = [power, showers, internet, dogs, water, dump, wheelchair];
}

/// Countries with camp sites, German and English. The codes are those of the data files.
const countries = {
  'DE': ('Deutschland', 'Germany'), 'FR': ('Frankreich', 'France'), 'IT': ('Italien', 'Italy'), 'ES': ('Spanien', 'Spain'), 'PT': ('Portugal', 'Portugal'),
  'AD': ('Andorra', 'Andorra'), 'AT': ('Österreich', 'Austria'), 'CH': ('Schweiz', 'Switzerland'), 'LI': ('Liechtenstein', 'Liechtenstein'),
  'GB': ('Großbritannien', 'United Kingdom'), 'IE': ('Irland', 'Ireland'), 'NL': ('Niederlande', 'Netherlands'), 'BE': ('Belgien', 'Belgium'), 'LU': ('Luxemburg', 'Luxembourg'),
  'DK': ('Dänemark', 'Denmark'), 'SE': ('Schweden', 'Sweden'), 'NO': ('Norwegen', 'Norway'), 'FI': ('Finnland', 'Finland'), 'IS': ('Island', 'Iceland'),
  'EE': ('Estland', 'Estonia'), 'LV': ('Lettland', 'Latvia'), 'LT': ('Litauen', 'Lithuania'), 'PL': ('Polen', 'Poland'), 'CZ': ('Tschechien', 'Czechia'),
  'SK': ('Slowakei', 'Slovakia'), 'HU': ('Ungarn', 'Hungary'), 'SI': ('Slowenien', 'Slovenia'), 'HR': ('Kroatien', 'Croatia'), 'BA': ('Bosnien und Herzegowina', 'Bosnia and Herzegovina'),
  'RS': ('Serbien', 'Serbia'), 'ME': ('Montenegro', 'Montenegro'), 'MK': ('Nordmazedonien', 'North Macedonia'), 'AL': ('Albanien', 'Albania'), 'XK': ('Kosovo', 'Kosovo'),
  'BG': ('Bulgarien', 'Bulgaria'), 'RO': ('Rumänien', 'Romania'), 'MD': ('Moldau', 'Moldova'), 'GR': ('Griechenland', 'Greece'), 'CY': ('Zypern', 'Cyprus'), 'MT': ('Malta', 'Malta'),
  'SM': ('San Marino', 'San Marino'), 'MC': ('Monaco', 'Monaco'), 'FO': ('Färöer', 'Faroe Islands'), 'IM': ('Isle of Man', 'Isle of Man'), 'JE': ('Jersey', 'Jersey'),
  'GG': ('Guernsey', 'Guernsey'), 'GI': ('Gibraltar', 'Gibraltar'), //
};

String countryName(String code, Texts t) => switch (countries[code]) {
  (final de, final en) => t(de, en),
  null => code,
};
