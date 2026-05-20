import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Displays a single extracted field with label, value, icon, and copy button.
class ResultField extends StatelessWidget {
  final String label;
  final String? value;
  final IconData icon;
  final String placeholder;

  const ResultField({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.placeholder = 'Not found',
  });

  @override
  Widget build(BuildContext context) {
    final bool hasValue = value != null && value!.isNotEmpty;

    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFF1A2035),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon,
              color: hasValue ? const Color(0xFF6C63FF) : const Color(0xFF3A4460),
              size: 18),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF7A8099),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                hasValue ? value! : placeholder,
                style: TextStyle(
                  color: hasValue ? Colors.white : const Color(0xFF3A4460),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        if (hasValue)
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: value!));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('$label copied'),
                  duration: const Duration(seconds: 1),
                  backgroundColor: const Color(0xFF1E2640),
                ),
              );
            },
            child: const Icon(Icons.copy_rounded,
                size: 16, color: Color(0xFF7A8099)),
          ),
      ],
    );
  }
}
