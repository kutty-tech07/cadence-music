import 'dart:io';

import 'package:flutter/material.dart';

class CoverArt extends StatelessWidget {
  const CoverArt({
    super.key,
    required this.seed,
    this.coverPath,
    this.size = 48,
    this.borderRadius = 10,
    this.iconSize,
  });

  final String seed;
  final String? coverPath;
  final double size;
  final double borderRadius;
  final double? iconSize;

  static const List<List<Color>> _palettes = [
    [Color(0xFF3E2F21), Color(0xFFB36A3A)],
    [Color(0xFF1D3238), Color(0xFF347C7A)],
    [Color(0xFF2B2430), Color(0xFF8C4E5D)],
    [Color(0xFF1E2B24), Color(0xFF4F7D5B)],
    [Color(0xFF2A2D38), Color(0xFF5D6B8E)],
    [Color(0xFF382820), Color(0xFFC48244)],
  ];

  @override
  Widget build(BuildContext context) {
    final hasFile = coverPath != null &&
        coverPath!.isNotEmpty &&
        File(coverPath!).existsSync();

    if (hasFile) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.file(
          File(coverPath!),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(),
        ),
      );
    }
    return _fallback();
  }

  Widget _fallback() {
    final hash = seed.codeUnits.fold<int>(0, (acc, c) => acc + c * 31);
    final colors = _palettes[hash.abs() % _palettes.length];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          color: Colors.white.withValues(alpha: 0.85),
          size: iconSize ?? (size * 0.44),
        ),
      ),
    );
  }
}
