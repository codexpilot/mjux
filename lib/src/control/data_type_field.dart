import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';

/// DataTypeX includes thousands of parametrized TEXT and NUMERIC types.
/// The closed field only needs the current label. Build rows on demand.
class DataTypeField extends StatelessWidget {
  const DataTypeField({
    super.key,
    required this.choices,
    required this.value,
    required this.focusNode,
    required this.decoration,
    required this.onChanged,
  });

  final Map<Object, String> choices;
  final Object? value;
  final FocusNode focusNode;
  final InputDecoration decoration;
  final ValueChanged<Object>? onChanged;

  Future<void> _choose(BuildContext context) async {
    final entries = choices.entries.toList(growable: false);
    var matches = entries;
    final selected = await showDialog<Object>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(decoration.labelText ?? ''),
          content: SizedBox(
            width: 440,
            height: 480,
            child: Column(
              children: [
                TextField(
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: resolveSharedMessage(
                      context,
                      'selector.search',
                      fallback: 'Search name or ID',
                    ),
                  ),
                  onChanged: (text) {
                    final term = text.trim().toLowerCase();
                    update(() {
                      matches = term.isEmpty
                          ? entries
                          : entries
                                .where(
                                  (e) =>
                                      e.value.toLowerCase().contains(term) ||
                                      e.key.toString().contains(term),
                                )
                                .toList(growable: false);
                    });
                  },
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: matches.isEmpty
                      ? Center(
                          child: Text(
                            resolveSharedMessage(
                              context,
                              'selector.noMatch',
                              fallback: 'No matches',
                            ),
                          ),
                        )
                      : ListView.builder(
                          key: ObjectKey(matches),
                          itemCount: matches.length,
                          itemBuilder: (context, index) {
                            final item = matches[index];
                            return ListTile(
                              key: ValueKey('choice.datatypex.${item.key}'),
                              selected: item.key == value,
                              title: Text(item.value),
                              onTap: () => Navigator.pop(context, item.key),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
          ],
        ),
      ),
    );
    if (context.mounted && selected != null && selected != value) {
      onChanged?.call(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = choices[value];
    return InkWell(
      key: const ValueKey('choose.datatypex'),
      focusNode: focusNode,
      onTap: onChanged == null ? null : () => _choose(context),
      child: ListenableBuilder(
        listenable: focusNode,
        builder: (context, _) => InputDecorator(
          decoration: decoration.copyWith(
            enabled: onChanged != null,
            suffixIcon: const Icon(Icons.arrow_drop_down),
          ),
          isFocused: focusNode.hasFocus,
          isEmpty: label == null,
          child: Text(
            label ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
