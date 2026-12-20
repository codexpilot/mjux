import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';

import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

export 'package:jcore/metax.dart' show DomainSelectorMode;

/// Selects a domain by name while keeping its ID in the record draft.
class DomainSelector extends StatefulWidget {
  const DomainSelector({
    super.key,
    required this.client,
    required this.value,
    required this.label,
    required this.onChanged,
    this.readOnly = false,
    this.mode = DomainSelectorMode.templateAndSolution,
    this.channelId,
  });

  final IDomainSource client;
  final int? value;
  final String label;
  final ValueChanged<int?> onChanged;
  final bool readOnly;
  final DomainSelectorMode mode;
  final int? channelId;

  @override
  State<DomainSelector> createState() => _DomainSelectorState();
}

class _DomainSelectorState extends State<DomainSelector> {
  List<DomainXEntry>? _domains;
  bool _failed = false;
  int _requestGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadDomains();
  }

  @override
  void didUpdateWidget(DomainSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) _loadDomains();
  }

  Future<void> _loadDomains({bool refresh = false}) async {
    final generation = ++_requestGeneration;
    setState(() {
      _domains = null;
      _failed = false;
    });
    try {
      final domains = await widget.client.getDomains(refresh: refresh);
      if (!mounted || generation != _requestGeneration) return;
      setState(() => _domains = domains);
    } catch (_) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final domains = _domains
        ?.where(
          (domain) => matchesDomain(domain, widget.mode, widget.channelId),
        )
        .toList();
    if (_failed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            key: ValueKey(widget.value),
            initialValue: widget.value?.toString() ?? '',
            readOnly: true,
            decoration: InputDecoration(
              labelText: widget.label,
              border: const OutlineInputBorder(),
              errorText: resolveSharedMessage(
                context,
                'domain.failed',
                fallback: 'Failed to load domains',
              ),
            ),
          ),
          TextButton(
            onPressed: () => _loadDomains(refresh: true),
            child: Text(resolveSharedMessage(context, 'field.retry')),
          ),
        ],
      );
    }
    if (domains == null) {
      return TextFormField(
        key: ValueKey(widget.value),
        initialValue: widget.value?.toString() ?? '',
        enabled: false,
        decoration: InputDecoration(
          labelText: widget.label,
          border: const OutlineInputBorder(),
          suffixIcon: const Padding(
            padding: EdgeInsets.all(12),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    }

    if (domains.isEmpty && widget.value == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            enabled: false,
            decoration: InputDecoration(
              labelText: widget.label,
              border: const OutlineInputBorder(),
              helperText: resolveSharedMessage(
                context,
                'domain.empty',
                fallback: 'No domains available',
              ),
            ),
          ),
          TextButton(
            onPressed: () => _loadDomains(refresh: true),
            child: Text(resolveSharedMessage(context, 'field.retry')),
          ),
        ],
      );
    }

    final value = widget.value;
    final currentIsMissing =
        value != null && !domains.any((d) => d.id == value);
    return UxNativeControl(
      target: UxBindingScope.maybeOf(context)?.target.append(['choose']),
      child: DropdownButtonFormField<int>(
        key: ValueKey((widget.mode, widget.channelId, value)),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: widget.label,
          border: const OutlineInputBorder(),
        ),
        items: [
          if (currentIsMissing)
            DropdownMenuItem(
              value: value,
              enabled: false,
              child: Text(
                resolveSharedMessage(
                  context,
                  'domain.unavailable',
                  fallback: 'Domain {id} (unavailable)',
                  args: {'id': '$value'},
                ),
              ),
            ),
          for (final domain in domains)
            DropdownMenuItem(value: domain.id, child: Text(domain.name)),
        ],
        onChanged: widget.readOnly ? null : widget.onChanged,
      ),
    );
  }
}
