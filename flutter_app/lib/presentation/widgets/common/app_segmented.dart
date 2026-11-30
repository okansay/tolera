import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class AppSegmented extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.small = false,
  });

  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: Container(
                  margin: const EdgeInsets.all(1),
                  padding: small
                      ? const EdgeInsets.symmetric(horizontal: 4, vertical: 8)
                      : const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                  decoration: BoxDecoration(
                    color: i == selected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: i == selected
                        ? const [
                            BoxShadow(color: Color(0x14141928), blurRadius: 3),
                          ]
                        : null,
                  ),
                  child: Text(
                    options[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: small ? 12 : 14,
                      fontWeight: FontWeight.w700,
                      color: i == selected ? AppColors.ink : AppColors.ink3,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
