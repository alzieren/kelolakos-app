import 'package:flutter/material.dart';

/// Maps a facility name to a representative Material icon.
IconData facilityIconFor(String name) {
  final lower = name.toLowerCase();
  if (lower.contains('ac')) return Icons.ac_unit_rounded;
  if (lower.contains('wifi')) return Icons.wifi_rounded;
  if (lower.contains('queen') || lower.contains('king')) {
    return Icons.king_bed_rounded;
  }
  if (lower.contains('kasur') || lower.contains('bed')) {
    return Icons.single_bed_rounded;
  }
  if (lower.contains('kamar mandi') ||
      lower.contains('toilet') ||
      lower.contains('wc')) {
    return Icons.shower_rounded;
  }
  if (lower.contains('heater') || lower.contains('air hangat')) {
    return Icons.hot_tub_rounded;
  }
  if (lower.contains('tv')) return Icons.tv_rounded;
  if (lower.contains('balkon')) return Icons.balcony_rounded;
  if (lower.contains('kulkas')) return Icons.kitchen_rounded;
  if (lower.contains('meja') || lower.contains('belajar')) {
    return Icons.desk_rounded;
  }
  if (lower.contains('lemari')) return Icons.checkroom_rounded;
  return Icons.check_circle_outline_rounded;
}
