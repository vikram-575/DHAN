import 'package:flutter/material.dart';

import '../../../domain/models/party.dart';
import '../../core/theme/app_theme.dart';

/// "Ramdas Yadav, Rampur": tells apart people with the same name.
String partyLabel(Party p) => p.village.trim().isEmpty ? p.name : '${p.name}, ${p.village.trim()}';

String _clean(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'[\s,]+'), ' ');

/// People whose name, village or mobile matches every word typed. Names that
/// start with the typed text come first; the given order is kept otherwise.
List<Party> searchParties(List<Party> parties, String typed) {
  final query = _clean(typed);
  if (query.isEmpty) return parties;
  final words = query.split(' ');
  final starts = <Party>[];
  final others = <Party>[];
  for (final p in parties) {
    final text = _clean('${p.name} ${p.village} ${p.phone}');
    if (!words.every(text.contains)) continue;
    (_clean(p.name).startsWith(query) ? starts : others).add(p);
  }
  return [...starts, ...others];
}

/// Type a name to pick a farmer, buyer or mill: matching people are suggested
/// with their village and mobile number, with "Add new" when nobody fits.
class PartySearchField extends StatefulWidget {
  const PartySearchField({
    super.key,
    required this.parties,
    required this.selectedId,
    required this.onChanged,
    required this.onAddNew,
    required this.label,
    required this.icon,
    required this.addLabel,
  });

  final List<Party> parties;
  final int? selectedId;
  final ValueChanged<int?> onChanged;

  /// Opens the "add" form with the typed name.
  final ValueChanged<String> onAddNew;
  final String label;
  final IconData icon;
  final String addLabel;

  @override
  State<PartySearchField> createState() => _PartySearchFieldState();
}

/// One suggestion; no [party] means "Add new".
class _Option {
  const _Option(this.party);
  final Party? party;
}

class _PartySearchFieldState extends State<PartySearchField> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  Party? get _selected {
    for (final p in widget.parties) {
      if (p.id == widget.selectedId) return p;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final p = _selected;
    if (p != null) _text.text = partyLabel(p);
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(PartySearchField old) {
    super.didUpdateWidget(old);
    final p = _selected;
    if (p == null || old.selectedId == widget.selectedId) return;
    // Picked from outside, e.g. a farmer who was just added.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selected?.id == p.id && !_isNameOf(p, _text.text)) _text.text = partyLabel(p);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      // Typing replaces the old name.
      _text.selection = TextSelection(baseOffset: 0, extentOffset: _text.text.length);
    } else {
      final p = _selected;
      if (p != null && _text.text != partyLabel(p)) _text.text = partyLabel(p);
    }
  }

  static bool _isNameOf(Party p, String typed) {
    final t = _clean(typed);
    return t == _clean(p.name) || t == _clean(partyLabel(p));
  }

  void _onTyped(String typed) {
    // A full name typed by hand counts as picked when only one person has it.
    final same = widget.parties.where((p) => _isNameOf(p, typed)).toList();
    final id = same.length == 1 ? same.first.id : null;
    if (id != widget.selectedId) widget.onChanged(id);
  }

  Iterable<_Option> _options(TextEditingValue value) {
    final p = _selected;
    final typed = p != null && value.text == partyLabel(p) ? '' : value.text;
    final found = searchParties(widget.parties, typed);
    return [
      for (final p in found) _Option(p),
      if (typed.trim().isNotEmpty || found.isEmpty) const _Option(null),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => RawAutocomplete<_Option>(
        textEditingController: _text,
        focusNode: _focus,
        optionsBuilder: _options,
        displayStringForOption: (o) => o.party == null ? _text.text : partyLabel(o.party!),
        onSelected: (o) {
          final p = o.party;
          _focus.unfocus();
          if (p == null) {
            widget.onAddNew(_text.text.trim());
          } else {
            widget.onChanged(p.id);
          }
        },
        fieldViewBuilder: (context, text, focus, submit) => TextFormField(
          controller: text,
          focusNode: focus,
          textCapitalization: TextCapitalization.words,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: 'Type name, village or mobile',
            prefixIcon: Icon(widget.icon),
            suffixIcon: const Icon(Icons.search, size: 20),
          ),
          onChanged: _onTyped,
          onFieldSubmitted: (_) => submit(),
          validator: (_) => _selected == null ? 'Pick a name from the list' : null,
        ),
        optionsViewBuilder: (context, onSelected, options) {
          final highlighted = AutocompleteHighlightedOption.of(context);
          final list = options.toList();
          return Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 6,
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: 280, maxWidth: box.maxWidth),
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final p = list[i].party;
                    if (p == null) {
                      final name = _text.text.trim();
                      return ListTile(
                        dense: true,
                        selected: i == highlighted,
                        leading: const Icon(Icons.person_add_alt_1_outlined, color: AppColors.primary),
                        title: Text(
                          name.isEmpty ? widget.addLabel : '${widget.addLabel} "$name"',
                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary),
                        ),
                        onTap: () => onSelected(list[i]),
                      );
                    }
                    return PartySuggestionTile(
                      party: p,
                      highlighted: i == highlighted,
                      onTap: () => onSelected(list[i]),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Name, with village and mobile number below it.
class PartySuggestionTile extends StatelessWidget {
  const PartySuggestionTile({super.key, required this.party, this.highlighted = false, this.onTap});
  final Party party;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final village = party.village.trim();
    return ListTile(
      dense: true,
      selected: highlighted,
      selectedTileColor: AppColors.primaryLight,
      title: Text(party.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      subtitle: Row(
        children: [
          const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 3),
          Expanded(
            child: Text(
              [village.isEmpty ? 'No village' : village, if (party.phone.trim().isNotEmpty) party.phone.trim()].join('  •  '),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}
