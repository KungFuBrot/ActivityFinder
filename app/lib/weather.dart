/// The rest of today's weather in a few words, from hourly values.
library;

import 'package:material_ui/material_ui.dart';

import 'days.dart';
import 'texts.dart';

enum Sky {
  sunny(Icons.wb_sunny, Color(0xFFFFD166), 'sonnig', 'sunny'),
  cloudy(Icons.cloud, Color(0xFFA3ABBB), 'bewölkt', 'cloudy'),
  fog(Icons.foggy, Color(0xFFA3ABBB), 'neblig', 'foggy'),
  wind(Icons.air, Color(0xFF9FD3E8), 'windig', 'windy'),
  rain(Icons.umbrella, Color(0xFF6BB8FF), 'nass', 'wet'),
  snow(Icons.ac_unit, Color(0xFFCFE8FF), 'Schnee', 'snow'),
  storm(Icons.thunderstorm, Color(0xFFB79CFF), 'Gewitter', 'thunderstorms');

  const Sky(this.icon, this.color, this.de, this.en);

  final IconData icon;
  final Color color;
  final String de, en;
}

class Outlook {
  const Outlook(this.sky, this.low, this.high, this.rain);

  final Sky sky;

  /// Degrees Celsius.
  final int low, high;

  /// Millimetres in the hours looked at.
  final double rain;

  bool get wet => rain >= 0.6 || sky == Sky.rain || sky == Sky.storm;
  bool get snowy => sky == Sky.snow;

  String text(Texts t) {
    final degrees = low == high ? '$high' : t('$low bis $high', '$low to $high');
    return '$degrees\u00a0°C, ${t(sky.de, sky.en)}';
  }
}

class _Hour {
  _Hour(this.stamp, this.temperature, this.rain, this.icon);
  final String stamp, icon;
  final double temperature, rain;
}

class Weather {
  Weather.fromJson(Map<String, dynamic> j)
    : _hours = [
        for (final h in (j['weather'] as List).cast<Map<String, dynamic>>())
          if (h['temperature'] is num)
            _Hour((h['timestamp'] as String).substring(0, 16), (h['temperature'] as num).toDouble(), (h['precipitation'] as num?)?.toDouble() ?? 0, h['icon'] as String? ?? ''),
      ];

  final List<_Hour> _hours;

  /// Today from now until nine in the evening; late in the day the hours that are left.
  Outlook? today(DateTime now) => _between(stampOf(DateTime(now.year, now.month, now.day, now.hour)), now.hour < 19 ? '${dayOf(now)}T21:00' : '${dayOf(now)}T23:59');

  Outlook? onDay(String day) => _between('${day}T09:00', '${day}T21:00');

  Outlook? _between(String from, String to) {
    final hours = _hours.where((h) => h.stamp.compareTo(from) >= 0 && h.stamp.compareTo(to) <= 0).toList();
    if (hours.isEmpty) return null;
    int count(String icon) => hours.where((h) => h.icon.startsWith(icon)).length;
    final rain = hours.fold(0.0, (sum, h) => sum + h.rain);
    final part = hours.length / 4;
    final Sky sky;
    if (count('thunderstorm') + count('hail') > 0) {
      sky = Sky.storm;
    } else if (count('snow') + count('sleet') > part) {
      sky = Sky.snow;
    } else if (count('rain') > part || rain >= 2) {
      sky = Sky.rain;
    } else if (count('fog') > hours.length / 2) {
      sky = Sky.fog;
    } else if (count('wind') > hours.length / 2) {
      sky = Sky.wind;
    } else {
      sky = count('clear') + count('partly-cloudy') > hours.length / 2 ? Sky.sunny : Sky.cloudy;
    }
    final degrees = hours.map((h) => h.temperature).toList()..sort();
    return Outlook(sky, degrees.first.round(), degrees.last.round(), rain);
  }

  /// About when it gets dark in Germany, by month.
  static bool darkAt(DateTime time) => time.hour + time.minute / 60 >= const [16.8, 17.6, 18.5, 20.3, 21.0, 21.6, 21.5, 20.8, 19.7, 18.6, 16.7, 16.3][time.month - 1];
}
