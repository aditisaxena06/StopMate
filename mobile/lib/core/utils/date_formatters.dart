/// Formatting helpers for distances, durations, and timestamps.
class Formatters {
  const Formatters._();

  static String distance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    final km = meters / 1000.0;
    return km >= 10 ? '${km.toStringAsFixed(1)} km' : '${km.toStringAsFixed(2)} km';
  }

  static String etaMinutes(double? minutes) {
    if (minutes == null || minutes.isNaN || minutes.isInfinite) {
      return 'Calculating...';
    }
    if (minutes < 1) {
      return '< 1 min';
    }
    final rounded = minutes.round();
    if (rounded < 60) {
      return '$rounded min';
    }
    final hours = rounded ~/ 60;
    final remMins = rounded % 60;
    return remMins == 0 ? '${hours}h' : '${hours}h ${remMins}m';
  }

  static String duration(Duration d) {
    final mins = d.inMinutes;
    if (mins < 1) {
      return '${d.inSeconds}s';
    }
    if (mins < 60) {
      return '$mins min';
    }
    final hours = mins ~/ 60;
    final rem = mins % 60;
    return rem == 0 ? '${hours}h' : '${hours}h ${rem}m';
  }

  static String shortDateTime(DateTime dt) {
    final local = dt.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final min = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '${local.day} ${months[local.month - 1]}, $hour12:$min $period';
  }

  static String timeOnly(DateTime dt) {
    final local = dt.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final min = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }
}
