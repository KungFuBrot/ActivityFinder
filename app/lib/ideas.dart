/// Ideas for the day and the choice of those that suit weather, season and company.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'kinds.dart';
import 'weather.dart';

enum Company {
  all('Alle', 'Everyone'),
  kids('Mit Kindern', 'With kids'),
  two('Zu zweit', 'As a couple'),
  solo('Allein', 'On my own');

  const Company(this.de, this.en);
  final String de, en;
}

enum Setting { outside, inside, home }

class Idea {
  const Idea(this.icon, this.setting, this.de, this.en, this.textDe, this.textEn,
      {this.places = const [], this.only, this.not = const {}, this.minutes = 120, this.months = const (1, 12), this.warm = -30, this.cold = 50, this.rain = false, this.snow = false, this.dark = false, this.free = false});

  final IconData icon;
  final Setting setting;
  final String de, en, textDe, textEn;

  /// Kinds of places where this can be done; the nearest one is shown along with the idea.
  final List<PlaceKind> places;

  /// Only for this company, or not for these.
  final Company? only;
  final Set<Company> not;
  final int minutes;

  /// First and last month; may go over the turn of the year, as in (11, 2).
  final (int, int) months;

  /// Only from [warm] and only up to [cold] degrees.
  final int warm, cold;

  /// Only in rain, only with snow, only when it is dark.
  final bool rain, snow, dark;
  final bool free;

  bool inSeason(int month) => months.$1 <= months.$2 ? month >= months.$1 && month <= months.$2 : month >= months.$1 || month <= months.$2;

  bool suits({required DateTime now, required Outlook? weather, required Company company}) {
    if (!inSeason(now.month)) return false;
    if (company != Company.all && (only != null && only != company || not.contains(company))) return false;
    final night = Weather.darkAt(now) || now.hour < 6;
    if (dark && now.hour < 14) return false;
    if (setting == Setting.outside && !dark && night) return false;
    if (weather == null) return !snow;
    if (snow != (weather.snowy && snow)) return false;
    if (setting != Setting.outside) return true;
    if (weather.high < warm || weather.high > cold || weather.sky == Sky.storm) return false;
    return snow || rain == weather.wet;
  }
}

/// The ideas for a day in an order that stays the same all day; [round] gives another one.
/// In bad weather those under a roof come first, in good weather those outside.
List<Idea> ideasFor({required DateTime now, required Outlook? weather, required Company company, int round = 0}) {
  final random = Random(now.year * 10000 + now.month * 100 + now.day + round * 7919);
  final fitting = [for (final i in ideas) if (i.suits(now: now, weather: weather, company: company)) i]..shuffle(random);
  final outsideFirst = weather == null || !weather.wet && weather.high >= 8;
  int rank(Idea i) => switch (i.setting) {
    Setting.outside => outsideFirst || i.rain || i.snow ? 0 : 1,
    Setting.inside => outsideFirst ? 1 : 0,
    Setting.home => 1,
  };
  final first = fitting.where((i) => rank(i) == 0).toList(), second = fitting.where((i) => rank(i) == 1).toList();
  // Two that suit the weather best, then one of the others, so that the list stays varied.
  final result = <Idea>[];
  while (first.isNotEmpty || second.isNotEmpty) {
    for (var n = 0; n < 2 && first.isNotEmpty; n++) {
      result.add(first.removeAt(0));
    }
    if (second.isNotEmpty) result.add(second.removeAt(0));
  }
  return result;
}

const _o = Setting.outside, _i = Setting.inside, _h = Setting.home;

const ideas = <Idea>[
  // ------------------------------------------------------------ outside
  Idea(Icons.pedal_bike, _o, 'Radtour mit Ziel', 'Bike ride with a goal', 'Sucht euch ein Café oder einen Aussichtspunkt in 10 bis 20 Kilometern und fahrt auf einem anderen Weg zurück.', 'Pick a café or a viewpoint 10 to 20 kilometres away and take another way back.', warm: 10, minutes: 180, free: true),
  Idea(Icons.outdoor_grill, _o, 'Picknick im Grünen', 'Picnic outdoors', 'Decke, Brot, Obst und etwas zu trinken einpacken. Mehr braucht es nicht.', 'Pack a blanket, bread, fruit and something to drink. That is all you need.', warm: 17, months: (4, 9), free: true),
  Idea(Icons.pool, _o, 'Ab ins Wasser', 'Into the water', 'Baden im See oder Freibad, am schönsten am frühen Abend, wenn es leerer wird.', 'Swim in a lake or an outdoor pool, best in the early evening when it gets quieter.', warm: 23, months: (5, 9), places: [PlaceKind.see, PlaceKind.bad]),
  Idea(Icons.landscape, _o, 'Einmal von oben schauen', 'See it from above', 'Auf einen Turm oder Hügel steigen und Orte suchen, die ihr kennt.', 'Climb a tower or hill and look for places you know.', warm: 3, places: [PlaceKind.turm], minutes: 90),
  Idea(Icons.castle, _o, 'Burg oder Schloss entdecken', 'Explore a castle', 'Mauern, Keller, Aussicht: Viele Burghöfe sind frei zugänglich.', 'Walls, cellars, views: many castle courtyards are open to everyone.', warm: 5, places: [PlaceKind.burg], minutes: 150),
  Idea(Icons.explore, _o, 'Geocaching', 'Geocaching', 'Schatzsuche mit dem Handy. Kleine Verstecke gibt es fast überall, auch bei euch um die Ecke.', 'A treasure hunt with your phone. There are caches almost everywhere, even around your corner.', warm: 3, minutes: 90, free: true),
  Idea(Icons.pets, _o, 'Tiere besuchen', 'Visit the animals', 'Kleine Tierparks und Wildgehege sind oft ruhiger und günstiger als der große Zoo.', 'Small animal parks are often quieter and cheaper than the big zoo.', warm: 2, places: [PlaceKind.zoo], minutes: 180),
  Idea(Icons.golf_course, _o, 'Eine Runde Minigolf', 'A round of mini golf', 'Wer verliert, zahlt das Eis.', 'The loser buys the ice cream.', warm: 14, months: (4, 10), places: [PlaceKind.minigolf], minutes: 90),
  Idea(Icons.camera_alt, _o, 'Foto-Spaziergang', 'Photo walk', 'Eine Stunde, ein Thema: nur Rotes, nur Türen oder nur Spiegelungen fotografieren.', 'One hour, one theme: only red things, only doors or only reflections.', warm: 0, minutes: 60, free: true),
  Idea(Icons.route, _o, 'Den unbekannten Weg nehmen', 'Take the unknown path', 'An jeder Kreuzung dorthin gehen, wo ihr noch nie wart. Nach einer Stunde umkehren.', 'At every crossing go where you have never been. Turn back after an hour.', warm: 2, minutes: 120, free: true),
  Idea(Icons.sunny_snowing, _o, 'Sonnenaufgang anschauen', 'Watch the sunrise', 'Morgen früh mit einer Thermoskanne an einen Ort mit freiem Blick nach Osten.', 'Tomorrow morning, take a flask to a place with an open view to the east.', dark: true, warm: -5, not: {Company.kids}, minutes: 60, free: true),
  Idea(Icons.nightlight, _o, 'Sterne schauen', 'Stargazing', 'Raus aus dem Licht der Stadt, zehn Minuten warten, bis sich die Augen gewöhnt haben.', 'Leave the city lights and wait ten minutes until your eyes adjust.', dark: true, warm: -5, minutes: 60, free: true),
  Idea(Icons.flashlight_on, _o, 'Taschenlampen-Wanderung', 'Torch walk', 'Im Dunkeln wirkt der bekannte Weg ganz neu. Kinder dürfen vorgehen.', 'In the dark a familiar path feels brand new. Let the children lead.', dark: true, months: (10, 3), warm: -5, minutes: 60, only: Company.kids, free: true),
  Idea(Icons.umbrella, _o, 'Pfützen-Runde', 'Puddle walk', 'Gummistiefel an und raus. Wer die tiefste Pfütze findet, gewinnt.', 'Put your wellies on and go. Whoever finds the deepest puddle wins.', rain: true, warm: 4, only: Company.kids, minutes: 45, free: true),
  Idea(Icons.forest, _o, 'Waldspaziergang im Regen', 'Forest walk in the rain', 'Unter Bäumen kommt wenig an, und es riecht nach Erde. Danach heißer Tee.', 'Little rain gets through the trees and it smells of earth. Hot tea afterwards.', rain: true, warm: 6, minutes: 75, free: true),
  Idea(Icons.nature_people, _o, 'Stöcke, Zapfen, Moos', 'Sticks, cones, moss', 'Im Wald eine Hütte für Zwerge bauen und nächste Woche nachsehen, ob sie noch steht.', 'Build a hut for gnomes in the forest and check next week whether it still stands.', warm: 5, only: Company.kids, minutes: 120, free: true),
  Idea(Icons.child_friendly, _o, 'Ein neuer Spielplatz', 'A new playground', 'Nicht den üblichen nehmen, sondern einen, den ihr noch nicht kennt.', 'Not the usual one, but one you have never been to.', warm: 5, places: [PlaceKind.spielplatz], only: Company.kids, minutes: 90, free: true),
  Idea(Icons.sailing, _o, 'Schiffchen bauen', 'Build little boats', 'Aus Rinde, Blatt und Stöckchen, dann Wettrennen im Bach.', 'From bark, leaves and twigs, then race them down a stream.', warm: 14, months: (4, 10), only: Company.kids, minutes: 90, free: true),
  Idea(Icons.sledding, _o, 'Schlitten raus', 'Get the sledge', 'Der erste Hügel zählt. Danach Kakao.', 'The first hill counts. Hot chocolate afterwards.', snow: true, months: (11, 3), minutes: 120, free: true),
  Idea(Icons.ac_unit, _o, 'Schneefiguren', 'Snow creatures', 'Kein Schneemann, sondern ein Tier. Mit etwas Lebensmittelfarbe im Sprühwasser wird es bunt.', 'Not a snowman but an animal. A little food colouring in spray water makes it colourful.', snow: true, months: (11, 3), minutes: 60, free: true),
  Idea(Icons.storefront, _o, 'Über den Markt bummeln', 'Stroll across the market', 'Etwas kaufen, das ihr noch nie gegessen habt, und es heute Abend kochen.', 'Buy something you have never eaten and cook it tonight.', warm: 0, not: {Company.kids}, minutes: 75),
  Idea(Icons.waves, _o, 'Am Wasser entlang', 'Along the water', 'Einem Fluss oder Bach folgen, so weit ihr Lust habt. Flach und immer schön.', 'Follow a river or stream as far as you like. Flat and always pretty.', warm: 3, minutes: 100, free: true),
  Idea(Icons.icecream, _o, 'Eis-Test', 'Ice cream test', 'Dieselbe Sorte in zwei Eisdielen probieren und Punkte vergeben.', 'Try the same flavour at two parlours and give points.', warm: 18, months: (4, 9), minutes: 60),
  Idea(Icons.eco, _o, 'Kräuter und Beeren sammeln', 'Gather herbs and berries', 'Nur mitnehmen, was ihr sicher kennt. Brennnesselspitzen und Brombeeren sind ein guter Anfang.', 'Only take what you know for sure. Nettle tips and blackberries are a good start.', warm: 14, months: (5, 9), not: {Company.solo}, minutes: 90, free: true),
  Idea(Icons.park, _o, 'Blätter und Kastanien', 'Leaves and conkers', 'Die schönsten Blätter pressen, aus Kastanien Tiere basteln.', 'Press the prettiest leaves and make animals from conkers.', warm: 6, months: (9, 11), only: Company.kids, minutes: 90, free: true),

  // ------------------------------------------------------------ inside, somewhere else
  Idea(Icons.museum, _i, 'Museum, aber nur drei Räume', 'A museum, but only three rooms', 'Lieber wenig und in Ruhe. Jeder sucht sich ein Lieblingsstück aus und erklärt es.', 'Better little and slowly. Everyone picks a favourite piece and explains it.', places: [PlaceKind.museum], minutes: 120),
  Idea(Icons.pool, _i, 'Hallenbad oder Therme', 'Indoor pool or spa', 'Warmes Wasser hilft gegen graues Wetter.', 'Warm water helps against grey weather.', places: [PlaceKind.bad], cold: 22, minutes: 180),
  Idea(Icons.terrain, _i, 'Klettern oder Bouldern', 'Climbing or bouldering', 'Beim Bouldern braucht ihr weder Seil noch Vorkenntnisse, Schuhe gibt es zum Leihen.', 'Bouldering needs neither rope nor experience, and you can rent the shoes.', places: [PlaceKind.klettern], minutes: 150),
  Idea(Icons.sports_baseball, _i, 'Eine Runde Bowling', 'A round of bowling', 'Vorher anrufen, abends sind die Bahnen oft belegt.', 'Call ahead, the lanes are often taken in the evening.', places: [PlaceKind.bowling], minutes: 120, not: {Company.solo}),
  Idea(Icons.ac_unit, _i, 'Eislaufen', 'Ice skating', 'Schlittschuhe lassen sich fast überall ausleihen. Handschuhe nicht vergessen.', 'You can rent skates almost everywhere. Do not forget your gloves.', places: [PlaceKind.eis], months: (10, 3), minutes: 120),
  Idea(Icons.movie, _i, 'Kino am Nachmittag', 'Afternoon cinema', 'Leerer und oft günstiger als am Abend.', 'Quieter and often cheaper than in the evening.', places: [PlaceKind.kino], minutes: 150),
  Idea(Icons.toys, _i, 'Austoben im Trockenen', 'Let off steam indoors', 'Indoor-Spielplätze sind unter der Woche und gleich am Morgen am leersten.', 'Indoor playgrounds are quietest on weekdays and first thing in the morning.', places: [PlaceKind.indoor], only: Company.kids, minutes: 180),
  Idea(Icons.local_library, _i, 'Bücherei-Beute', 'Library loot', 'Jeder leiht ein Buch für jemand anderen aus.', 'Everyone borrows a book for somebody else.', minutes: 75, free: true),
  Idea(Icons.lock_open, _i, 'Escape Room', 'Escape room', 'Eine Stunde, ein Rätselraum. Ab zwei Personen, am besten zu viert.', 'One hour, one room full of riddles. For two or more, best with four.', places: [PlaceKind.escape], not: {Company.solo, Company.kids}, minutes: 90),
  Idea(Icons.local_cafe, _i, 'Café mit Brettspiel', 'Café with a board game', 'Ein kleines Spiel in die Tasche stecken und in ein Café setzen, das ihr noch nicht kennt.', 'Put a small game in your bag and sit in a café you do not know yet.', not: {Company.solo}, minutes: 90),
  Idea(Icons.menu_book, _i, 'Allein im Café lesen', 'Read alone in a café', 'Handy in die Tasche, ein Buch auf den Tisch, zwei Stunden für dich.', 'Phone in your bag, a book on the table, two hours for yourself.', only: Company.solo, minutes: 120),
  Idea(Icons.auto_awesome, _i, 'Ins Planetarium', 'To the planetarium', 'Sternenhimmel auch bei Wolken, viele Häuser haben eigene Vorstellungen für Kinder.', 'A starry sky even with clouds; many have special shows for children.', places: [PlaceKind.stern], minutes: 120),
  Idea(Icons.theater_comedy, _i, 'Spontan ins Theater', 'To the theatre on a whim', 'An der Abendkasse gibt es oft Restkarten zum kleinen Preis.', 'The box office often has cheap last-minute tickets.', places: [PlaceKind.theater], not: {Company.kids}, minutes: 180),

  // ------------------------------------------------------------ at home
  Idea(Icons.local_pizza, _h, 'Pizza-Abend', 'Pizza night', 'Teig selbst machen, jeder belegt sein Stück. Der seltsamste Belag bekommt einen Preis.', 'Make the dough yourselves and let everyone top their own piece. The oddest topping wins a prize.', not: {Company.solo}, minutes: 120),
  Idea(Icons.cake, _h, 'Backen ohne Plan', 'Bake without a plan', 'Nachsehen, was da ist, und daraus ein Rezept suchen.', 'See what is in the cupboard and find a recipe for it.', minutes: 90),
  Idea(Icons.chair, _h, 'Höhle im Wohnzimmer', 'Den in the living room', 'Decken, Stühle, Taschenlampe. Abendessen gibt es drinnen.', 'Blankets, chairs, a torch. Dinner is served inside.', only: Company.kids, minutes: 90, free: true),
  Idea(Icons.casino, _h, 'Spieleturnier', 'Games tournament', 'Drei kurze Spiele, Punkte an der Tafel, der Letzte wählt das nächste Spiel.', 'Three short games, scores on a board, whoever is last picks the next one.', not: {Company.solo}, minutes: 120, free: true),
  Idea(Icons.science, _h, 'Küchen-Experimente', 'Kitchen experiments', 'Vulkan aus Backpulver und Essig, tanzende Rosinen im Sprudel, Geheimschrift mit Zitronensaft.', 'A volcano from baking powder and vinegar, dancing raisins in sparkling water, secret writing with lemon juice.', only: Company.kids, minutes: 60, free: true),
  Idea(Icons.photo_album, _h, 'Fotos sortieren', 'Sort your photos', 'Die zwanzig besten des Jahres aussuchen und endlich drucken lassen.', 'Pick the twenty best of the year and finally have them printed.', minutes: 90, free: true),
  Idea(Icons.ramen_dining, _h, 'Kochen aus einem anderen Land', 'Cook from another country', 'Mit dem Finger auf die Weltkarte tippen und ein Gericht von dort kochen.', 'Point at a world map and cook a dish from there.', minutes: 120),
  Idea(Icons.mail_outline, _h, 'Einen Brief schreiben', 'Write a letter', 'Mit der Hand, an jemanden, von dem du lange nichts gehört hast.', 'By hand, to someone you have not heard from in a long time.', only: Company.solo, minutes: 45, free: true),
  Idea(Icons.brush, _h, 'Zusammen malen', 'Paint together', 'Ein großes Blatt, jeder malt fünf Minuten, dann dreht ihr es weiter.', 'One large sheet, everyone paints for five minutes, then turn it round.', not: {Company.solo}, minutes: 60, free: true),
  Idea(Icons.podcasts, _h, 'Hörspiel im Dunkeln', 'Audio play in the dark', 'Licht aus, Decke drüber, zuhören.', 'Lights off, a blanket over you, listen.', dark: true, minutes: 60, free: true),
  Idea(Icons.kitchen, _h, 'Frühstück am Abend', 'Breakfast for dinner', 'Pfannkuchen, Rührei, Obst, und alle im Schlafanzug.', 'Pancakes, scrambled eggs, fruit, and everyone in pyjamas.', dark: true, minutes: 60),
  Idea(Icons.savings, _h, 'Flohmarkt-Kiste packen', 'Fill a box for the flea market', 'Jeder findet zehn Dinge, die ein anderer besser gebrauchen kann.', 'Everyone finds ten things that someone else could use more.', minutes: 60, free: true),
];
