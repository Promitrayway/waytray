import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../engine/events.dart';

/// Board sprite cache (assets/art). Every image is decoded once and kept for
/// the life of the app. Board sprites are drawn at 3 px per dp for a 64 dp
/// tile; the painter scales them to the real tile size.
abstract final class Sprites {
  /// Tests set this to false: nothing is loaded and the painter draws simple
  /// shapes instead.
  static bool enabled = true;

  static const terraces = ['bakery', 'fountain', 'garden', 'harbor'];
  static const aprons = ['teal', 'tomato', 'butter', 'gingham', 'night', 'sachet'];

  static final Map<String, ui.Image> _images = {};
  static Future<void>? _loading;
  static bool _loaded = false;

  static List<String> get _names => [
        for (final t in terraces) 'floor_$t',
        'planter', 'table', 'table_reserved', 'hatch', 'dessert_bar', 'puddle',
        for (final a in aprons) 'juno_$a',
        for (var i = 0; i < 6; i++) 'guest_$i',
        'vip_bowtie', 'cat', 'plate', 'quick_cup', 'bus', 'receipt_edge',
        for (final d in Dish.values) 'dish_${d.name}',
      ];

  /// True once every image is decoded (always true when disabled).
  /// A sprite that failed to decode stays missing (the painter draws its
  /// fallback shape) instead of holding the board back forever.
  static bool get ready => !enabled || _loaded;

  /// Loads every board image once; later calls return the same future.
  static Future<void> load() {
    if (!enabled) return Future.value();
    return _loading ??= () async {
      await Future.wait(_names.map((n) async {
        try {
          final data = await rootBundle.load('assets/art/$n.png');
          final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
          final frame = await codec.getNextFrame();
          _images[n] = frame.image;
        } catch (_) {
          // missing/corrupt image: the painter's fallback shape is drawn
        }
      }));
      _loaded = true;
    }();
  }

  /// The decoded image, or null when disabled / not loaded yet.
  static ui.Image? get(String name) => enabled ? _images[name] : null;

  static ui.Image? dish(Dish d) => get('dish_${d.name}');
}
