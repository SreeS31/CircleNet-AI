import 'package:flutter/material.dart';
import '../../../core/models/network_models.dart';

bool isFamilyChild(String type) =>
    const ['son', 'daughter', 'child'].contains(type.toLowerCase());
bool isFamilyParent(String type) =>
    const ['father', 'mother', 'parent'].contains(type.toLowerCase());

class FamilyParentChoice extends StatelessWidget {
  const FamilyParentChoice(
      {super.key,
      required this.options,
      required this.value,
      required this.onChanged});
  final List<Person> options;
  final String? value;
  final ValueChanged<String?> onChanged;
  @override
  Widget build(BuildContext context) => options.length < 2
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: DropdownButtonFormField<String>(
            initialValue: value,
            isExpanded: true,
            decoration: const InputDecoration(
                labelText: 'Other parent',
                helperText: 'Choose the parent pair for this child.'),
            items: [
              for (final person in options)
                DropdownMenuItem(
                    value: '${person.id}',
                    child: Text(person.displayName,
                        overflow: TextOverflow.ellipsis)),
              const DropdownMenuItem(
                  value: 'unknown', child: Text('Parent not specified'))
            ],
            onChanged: onChanged,
          ),
        );
}
