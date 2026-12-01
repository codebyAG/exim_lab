import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

// 🎨 HELPER FOR RENDERING BOTH MATERIAL & FONTAWESOME ICONS
class SafePremiumIcon extends StatelessWidget {
  final dynamic icon;
  final double? size;
  final Color? color;

  const SafePremiumIcon({super.key, required this.icon, this.size, this.color});

  @override
  Widget build(BuildContext context) {
    if (icon is FaIconData) {
      return FaIcon(icon as FaIconData, size: size, color: color);
    }
    return Icon(icon as IconData?, size: size, color: color);
  }
}

