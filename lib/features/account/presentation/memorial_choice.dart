import '../../content/data/religious_content_policy.dart';

import 'package:flutter/material.dart';

class MemorialChoice extends StatelessWidget {
  const MemorialChoice({
    super.key,
    required this.controller,
    required this.label,
    this.title = false,
    this.onChanged,
  });
  final TextEditingController controller;
  final String label;
  final bool title;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) {
    final choices = {
      if (!title) '',
      if (controller.text.isNotEmpty) controller.text,
      ...title
          ? ReligiousContentPolicy.dedications.take(5)
          : ReligiousContentPolicy.dedications,
    };
    return DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: title && controller.text.isEmpty ? null : controller.text,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final value in choices)
          DropdownMenuItem(
            value: value,
            child: Text(
              value.isEmpty ? 'بدون' : value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      validator: (value) =>
          title && (value ?? '').trim().isEmpty ? 'اختر عنوانًا للصفحة' : null,
      onChanged: (value) {
        if (value == null) return;
        controller.text = value;
        onChanged?.call();
      },
    );
  }
}
