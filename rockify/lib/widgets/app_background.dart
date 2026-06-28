import 'package:flutter/material.dart';

class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: Color(0xFFF2EDE9)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -96,
            right: -72,
            child: _BackgroundGlow(
              size: 260,
              color: Color(0xFFFFD7A8).withValues(alpha: 0.38),
            ),
          ),
          Positioned(
            left: -96,
            bottom: 80,
            child: _BackgroundGlow(
              size: 300,
              color: Color(0xFF9FD8FF).withValues(alpha: 0.28),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _BackgroundGlow extends StatelessWidget {
  const _BackgroundGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}
