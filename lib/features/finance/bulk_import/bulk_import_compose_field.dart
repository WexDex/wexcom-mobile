import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/providers.dart';
import '../../../theme/app_theme.dart';
import 'bulk_import_autocomplete.dart';
import 'bulk_import_syntax_panel.dart';

class BulkImportComposeField extends ConsumerStatefulWidget {
  const BulkImportComposeField({
    super.key,
    required this.controller,
    this.maxLines = 14,
  });

  final TextEditingController controller;
  final int maxLines;

  @override
  ConsumerState<BulkImportComposeField> createState() => _BulkImportComposeFieldState();
}

class _BulkImportComposeFieldState extends ConsumerState<BulkImportComposeField> {
  final _focusNode = FocusNode();
  BulkImportAutocompleteMatch? _match;
  List<BulkImportAutocompleteSuggestion> _suggestions = const [];
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
    _focusNode.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final text = widget.controller.text;
    final offset = widget.controller.selection.isValid
        ? widget.controller.selection.baseOffset
        : text.length;
    final match = detectBulkImportAutocomplete(text, offset);
    if (match == null) {
      if (_match != null) {
        setState(() {
          _match = null;
          _suggestions = const [];
        });
      }
      return;
    }

    final clients = ref.read(activeClientsProvider).valueOrNull ?? [];
    final expenses = ref.read(expenseCategoriesProvider('expense')).valueOrNull ?? [];
    final gains = ref.read(expenseCategoriesProvider('gain')).valueOrNull ?? [];
    final wallets = ref.read(walletAccountsProvider).valueOrNull ?? [];
    final suggestions = bulkImportAutocompleteSuggestions(
      match: match,
      clients: clients,
      expenseCategories: expenses,
      gainCategories: gains,
      wallets: wallets,
    );

    setState(() {
      _match = match;
      _suggestions = suggestions;
      _selectedIndex = 0;
    });
  }

  void _applySuggestion(BulkImportAutocompleteSuggestion suggestion) {
    final match = _match;
    if (match == null) return;
    final next = applyBulkImportAutocompleteSuggestion(
      text: widget.controller.text,
      match: match,
      insertText: suggestion.insertText,
    );
    final cursor = match.replaceStart + suggestion.insertText.length;
    widget.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: cursor),
    );
    setState(() {
      _match = null;
      _suggestions = const [];
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_suggestions.isEmpty || _match == null) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() => _selectedIndex = (_selectedIndex + 1).clamp(0, _suggestions.length - 1));
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() => _selectedIndex = (_selectedIndex - 1).clamp(0, _suggestions.length - 1));
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.tab ||
        event.logicalKey == LogicalKeyboardKey.enter) {
      _applySuggestion(_suggestions[_selectedIndex]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Focus(
          onKeyEvent: _onKey,
          child: TextField(
            controller: widget.controller,
            focusNode: _focusNode,
            maxLines: widget.maxLines,
            decoration: const InputDecoration(
              hintText: bulkImportComposeHint,
              hintStyle: TextStyle(color: AppTheme.mutedFg, fontSize: 12, height: 1.35),
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
        ),
        if (_suggestions.isNotEmpty && _match != null)
          Material(
            elevation: 2,
            borderRadius: BorderRadius.circular(AppTheme.radius),
            color: AppTheme.surface,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: _suggestions.length,
                itemBuilder: (context, index) {
                  final s = _suggestions[index];
                  final selected = index == _selectedIndex;
                  return ListTile(
                    dense: true,
                    selected: selected,
                    title: Text(s.label, style: const TextStyle(fontSize: 13)),
                    subtitle: s.subtitle != null
                        ? Text(s.subtitle!, style: const TextStyle(fontSize: 11))
                        : null,
                    onTap: () => _applySuggestion(s),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}