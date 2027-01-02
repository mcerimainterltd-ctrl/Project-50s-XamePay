// lib/screens/search_picker.dart
// XAMEPAY_LIST_SEARCH_V1: one search picker for every list in XamePay. Use SearchPick for a list that opens, and ListSearchBox above a list on a page.
import 'dart:math';
import 'package:flutter/material.dart';

const _card = Color(0xFF0A3327);
const _bg = Color(0xFF04231B);
const _muted = Color(0xFF8FB5A5);
const _teal = Color(0xFF0FA66F);

// Every word typed must be found, in any order, so "agbor cov" finds "Covenant Agbor"
bool searchFits(String query, String text) {
  final t = text.toLowerCase();
  return query.toLowerCase().split(RegExp(r'\s+')).every(t.contains);
}

class PickItem<T> {
  final T value;
  final String title, subtitle, leading;
  final bool enabled;
  const PickItem(this.value, this.title, {this.subtitle = '', this.leading = '', this.enabled = true});
}

class ListSearchBox extends StatefulWidget {
  final String hint, initial; // initial: the words already typed, for when the box scrolls away and comes back
  final ValueChanged<String> onChanged;
  const ListSearchBox({super.key, this.hint = 'Search', this.initial = '', required this.onChanged});
  @override
  State<ListSearchBox> createState() => _ListSearchBoxState();
}

class _ListSearchBoxState extends State<ListSearchBox> {
  late final _text = TextEditingController(text: widget.initial);
  @override
  void dispose() { _text.dispose(); super.dispose(); }
  OutlineInputBorder _line(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c));
  @override
  Widget build(BuildContext context) => TextField(
        controller: _text, textInputAction: TextInputAction.search,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        onChanged: (v) { setState(() {}); widget.onChanged(v.trim()); },
        decoration: InputDecoration(
          hintText: widget.hint, hintStyle: const TextStyle(color: _muted, fontSize: 14),
          filled: true, fillColor: _bg, isDense: true,
          prefixIcon: const Icon(Icons.search, color: _muted, size: 20),
          suffixIcon: _text.text.isEmpty ? null : IconButton(
            tooltip: 'Clear search', icon: const Icon(Icons.close, color: _muted, size: 18),
            onPressed: () { _text.clear(); setState(() {}); widget.onChanged(''); }),
          border: _line(Colors.white24), enabledBorder: _line(Colors.white24), focusedBorder: _line(_teal),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      );
}

const nothingFound = Padding(
    padding: EdgeInsets.all(24),
    child: Center(child: Text('Nothing found. Try another word.', textAlign: TextAlign.center, style: TextStyle(color: _muted, fontSize: 13))));

Future<PickItem<T>?> pickFromList<T>(BuildContext context, {required String title, required List<PickItem<T>> items, T? selected}) {
  var q = '';
  return showModalBottomSheet<PickItem<T>>(
    context: context, isScrollControlled: true, backgroundColor: _card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => StatefulBuilder(builder: (ctx, set) {
      final hits = items.where((i) => searchFits(q, '${i.title} ${i.subtitle}')).toList();
      final h = MediaQuery.of(ctx).size.height, keys = MediaQuery.of(ctx).viewInsets.bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: keys),
        child: SizedBox(height: max(220.0, min(h * 0.75, h - keys - 80)), child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 12, 8, 4), child: Row(children: [
            Expanded(child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
            IconButton(tooltip: 'Close', icon: const Icon(Icons.close, color: _muted), onPressed: () => Navigator.pop(ctx)),
          ])),
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: ListSearchBox(onChanged: (v) => set(() => q = v))),
          Expanded(child: hits.isEmpty ? nothingFound : Material(type: MaterialType.transparency, child: ListView.builder(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: hits.length,
            itemBuilder: (_, i) {
              final x = hits[i], on = selected != null && x.value == selected;
              return ListTile(
                enabled: x.enabled,
                leading: x.leading.isEmpty ? null : Text(x.leading, style: const TextStyle(fontSize: 20)),
                title: Text(x.title, style: TextStyle(color: x.enabled ? Colors.white : _muted, fontSize: 14, fontWeight: on ? FontWeight.w700 : FontWeight.w400)),
                subtitle: x.subtitle.isEmpty ? null : Text(x.subtitle, style: const TextStyle(color: _muted, fontSize: 12)),
                trailing: on ? const Icon(Icons.check, color: _teal) : null,
                onTap: () => Navigator.pop(ctx, x),
              );
            },
          ))),
        ])),
      );
    }),
  );
}

// Looks like the old drop-down field, but opens a list with a search box.
class SearchPick<T> extends StatelessWidget {
  final T? value;
  final List<PickItem<T>> items;
  final String title, hint;
  final InputDecoration decoration;
  final Color color, hintColor;
  final ValueChanged<T>? onChanged; // null: cannot be changed now
  const SearchPick({super.key, required this.value, required this.items, required this.title, required this.onChanged,
      this.hint = 'Choose', this.decoration = const InputDecoration(), this.color = Colors.white, this.hintColor = _muted});
  @override
  Widget build(BuildContext context) {
    PickItem<T>? now;
    for (final i in items) { if (value != null && i.value == value) { now = i; break; } }
    final change = onChanged;
    return Semantics(button: true, child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: change == null ? null : () async {
        FocusScope.of(context).unfocus();
        final x = await pickFromList<T>(context, title: title, items: items, selected: value);
        if (x != null) change(x.value);
      },
      child: InputDecorator(
        decoration: decoration,
        child: Row(children: [
          if (now != null && now.leading.isNotEmpty) ...[Text(now.leading, style: const TextStyle(fontSize: 18)), const SizedBox(width: 10)],
          Expanded(child: Text(now?.title ?? hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: now == null ? hintColor : color, fontSize: 14))),
          Icon(Icons.arrow_drop_down, color: hintColor),
        ]),
      ),
    ));
  }
}
