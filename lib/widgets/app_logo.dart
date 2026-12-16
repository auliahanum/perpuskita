import 'package:flutter/material.dart';

/// Logo sederhana buatan sendiri (ubah supaya unik).
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 100});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.primary,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(Icons.auto_stories, size: size * 0.6, color: c.onPrimary),
    );
  }
}
