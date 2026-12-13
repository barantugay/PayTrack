import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

String formatMoney(double value) {
  return '₺${value.toStringAsFixed(2).replaceAll('.', ',')}';
}

String formatPeriod(String period) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Ayg',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final parts = period.split('-');
  if (parts.length != 2) return period;
  final month = int.tryParse(parts[1]);
  if (month == null || month < 1 || month > 12) return period;
  return '${months[month - 1]} ${parts[0]}';
}

String initialsOf(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return '?';
  return words.take(2).map((w) => w[0].toUpperCase()).join();
}

class MemberAvatar extends StatelessWidget {
  final String name;
  final double radius;

  const MemberAvatar({super.key, required this.name, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primaryLight,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Text(
        initialsOf(name),
        style: TextStyle(
          fontSize: radius * 0.8,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
      ),
    );
  }
}
