import 'package:flutter/material.dart';

import 'games/bubble_pop_game.dart';
import 'games/colour_breathing_game.dart';
import 'games/breath_tide_game.dart';
import 'games/chime_stones_game.dart';
import 'games/ink_embers_game.dart';
import 'games/lantern_drift_game.dart';
import 'games/sand_hue_game.dart';

class WellnessGameScreen extends StatelessWidget {
  final String gameId;

  const WellnessGameScreen({super.key, required this.gameId});

  @override
  Widget build(BuildContext context) {
    return switch (gameId) {
      'colour_breathing' => const ColourBreathingGame(),
      'breath_tide' => const BreathTideGame(),
      'ink_embers' => const InkEmbersGame(),
      'lantern_drift' => const LanternDriftGame(),
      'sand_hue' => const SandHueGame(),
      'chime_stones' => const ChimeStonesGame(),
      'bubble_pop' => const BubblePopGame(),
      _ => const BubblePopGame(),
    };
  }
}
