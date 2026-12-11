import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../pdf_fonts.dart';

import '../app_state.dart';
import '../app_theme.dart';
import '../page_header.dart';
import 'inventory_page.dart';
import 'recipes_page.dart';

String _greeting(int hour) => switch (hour) {
  >= 5 && < 12 => 'Good morning',
  >= 12 && < 17 => 'Good afternoon',
  >= 17 && < 22 => 'Good evening',
  _ => 'Late-night cravings?',
};

class HomePage extends StatelessWidget {
  final AppState state;
  const HomePage({super.key, required this.state});

  void _open(BuildContext context, RecipeMatch m) {
    state.recordOpen(m.recipe);
    showDialog<void>(
      context: context,
      builder: (_) => RecipeDetailDialog(
        match: m,
        state: state,
        onFavorite: () => state.toggleFavorite(m.recipe),
        onHide: () => state.toggleHidden(m.recipe),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    final now = DateTime.now();
    final slot = mealForHour(now.hour);
    final picks = state.recommendations(now: now);

    Widget mainFeed({bool includeBottomShoppingList = false}) {
      return ListView(
        padding: pagePadding(context),
        children: [
          PageHeader(
            title: _greeting(now.hour),
            subtitle:
                "It's ${slot.label.toLowerCase()} time. Here's what fits right now.",
          ),
          const SizedBox(height: 24),
          const _Heading('Recommended for you'),
          const SizedBox(height: 12),
          if (picks.isEmpty)
            Text(
              'Add a few recipes and suggestions will show up here.',
              style: TextStyle(color: shades.muted),
            )
          else
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final m in picks)
                  _PickCard(
                    match: m,
                    slot: slot,
                    onTap: () => _open(context, m),
                  ),
              ],
            ),
          if (includeBottomShoppingList) ...[
            const SizedBox(height: 28),
            _ShoppingListPanel(state: state, isSidePanel: false),
          ],
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: mainFeed()),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 24, 24, 24),
                child: SizedBox(
                  width: 340,
                  child: _ShoppingListPanel(state: state, isSidePanel: true),
                ),
              ),
            ],
          );
        }

        return mainFeed(includeBottomShoppingList: true);
      },
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppShades.of(context).ink,
      ),
    );
  }
}

class _PickCard extends StatelessWidget {
  final RecipeMatch match;
  final MealType slot;
  final VoidCallback onTap;

  const _PickCard({
    required this.match,
    required this.slot,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final r = match.recipe;
    final total = r.ingredients.length;
    final fraction = total == 0 ? 0.0 : match.have.length / total;
    final fitsNow = r.meal == slot || r.type.toLowerCase() == slot.name;

    final reasons = [
      if (fitsNow) 'Good for ${slot.label.toLowerCase()}',
      if (r.favorite) 'Favorite',
      if (r.timesMade > 0) 'Made ${r.timesMade}×',
      if (r.clicks > 0) 'Opened ${r.clicks}×',
      '${match.have.length}/$total on hand',
    ];

    return SizedBox(
      width: 270,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        r.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: shades.ink,
                        ),
                      ),
                    ),
                    if (r.favorite)
                      Icon(Icons.star_rounded, color: primary, size: 20),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final reason in reasons)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          reason,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: shades.ink,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: fraction,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                  backgroundColor: shades.ink.withValues(alpha: 0.12),
                  color: fraction == 1
                      ? shades.matchComplete
                      : shades.matchPartial,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShoppingListPanel extends StatefulWidget {
  final AppState state;
  final bool isSidePanel;

  const _ShoppingListPanel({required this.state, required this.isSidePanel});

  @override
  State<_ShoppingListPanel> createState() => _ShoppingListPanelState();
}

class _ShoppingListPanelState extends State<_ShoppingListPanel> {
  final _customController = TextEditingController();

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  Future<void> _submitCustomItem() async {
    final text = _customController.text.trim();
    if (text.isEmpty) return;
    _customController.clear();
    await widget.state.addCustomShoppingItem(text);
  }

  Future<void> _shareShoppingList() async {
    final items = widget.state.shoppingList;
    if (items.isEmpty) return;

    final buffer = StringBuffer('Shopping List:\n');
    for (final item in items) {
      buffer.writeln('- ${item.name}');
    }

    // Required on iPad/macOS so the share popover knows where to anchor
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null
        ? box.localToGlobal(Offset.zero) & box.size
        : null;

    await SharePlus.instance.share(
      ShareParams(
        text: buffer.toString().trim(),
        subject: 'My Shopping List',
        sharePositionOrigin: origin,
      ),
    );
  }

  Future<void> _printShoppingList() async {
    final items = widget.state.shoppingList;
    if (items.isEmpty) return;

    await Printing.layoutPdf(
      name: 'Food_Buddy_Shopping_List',
      onLayout: (PdfPageFormat format) async {
        final doc = pw.Document(theme: await pdfTheme());

        doc.addPage(
          pw.MultiPage(
            pageFormat: format,
            margin: const pw.EdgeInsets.all(32),
            build: (pw.Context context) => [
              pw.Header(
                level: 0,
                child: pw.Text(
                  'Shopping List',
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Text(
                '${items.length} items · ${DateTime.now().month}/${DateTime.now().day}/${DateTime.now().year}',
                style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
              ),
              pw.SizedBox(height: 12),
              for (final item in items)
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 4),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Container(
                        width: 12,
                        height: 12,
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(width: 1.2),
                        ),
                      ),
                      pw.SizedBox(width: 10),
                      pw.Text(
                        item.name,
                        style: const pw.TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );

        return doc.save();
      },
    );
  }

  Future<void> _checkOffAndAddToInventory(ShoppingItem item) async {
    final added = await showDialog<Ingredient>(
      context: context,
      builder: (_) => AddIngredientDialog(initialName: item.name),
    );
    if (added != null) {
      await widget.state.addIngredient(added);
      await widget.state.dismissShoppingItem(item.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    final items = widget.state.shoppingList;
    final suggestions = widget.state.shoppingSuggestions;

    final sectionStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: shades.muted,
    );

    final content = <Widget>[
      if (items.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Your list is empty. Add items below or pick from the suggestions.',
            style: TextStyle(color: shades.muted, fontSize: 13.5),
          ),
        )
      else
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: Checkbox(
              value: false,
              onChanged: (_) => _checkOffAndAddToInventory(items[i]),
            ),
            title: Text(
              items[i].name,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            trailing: IconButton(
              tooltip: 'Remove from list',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => widget.state.dismissShoppingItem(items[i].name),
            ),
          ),
        ],
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _customController,
                decoration: const InputDecoration(
                  hintText: 'Add item...',
                  isDense: true,
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                onSubmitted: (_) => _submitCustomItem(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Add to shopping list',
              icon: const Icon(Icons.add),
              onPressed: _submitCustomItem,
            ),
          ],
        ),
      ),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
        child: Row(
          children: [
            Expanded(child: Text('Suggestions', style: sectionStyle)),
            TextButton(
              onPressed: suggestions.isEmpty
                  ? null
                  : () => widget.state.addAllShoppingSuggestions(),
              child: const Text('Add all'),
            ),
            IconButton(
              tooltip: 'Restore dismissed suggestions',
              icon: const Icon(Icons.refresh, size: 18),
              onPressed: () => widget.state.resetDismissedShoppingItems(),
            ),
          ],
        ),
      ),
      if (suggestions.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(
            'Missing ingredients from recommended recipes will show up here.',
            style: TextStyle(color: shades.muted, fontSize: 13),
          ),
        )
      else
        for (final item in suggestions)
          ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            contentPadding: const EdgeInsets.only(left: 16, right: 4),
            title: Text(item.name, style: TextStyle(color: shades.muted)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Add to list',
                  icon: const Icon(Icons.add_circle_outline, size: 20),
                  onPressed: () => widget.state.addCustomShoppingItem(item.name),
                ),
                IconButton(
                  tooltip: 'Dismiss suggestion',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => widget.state.dismissShoppingItem(item.name),
                ),
              ],
            ),
          ),
      const SizedBox(height: 8),
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: widget.isSidePanel ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                const Icon(Icons.shopping_cart_outlined, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    items.isEmpty ? 'Shopping List' : 'Shopping List (${items.length})',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: shades.ink,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Print shopping list',
                  icon: const Icon(Icons.print_outlined, size: 20),
                  onPressed: items.isEmpty ? null : _printShoppingList,
                ),
                IconButton(
                  tooltip: 'Share shopping list',
                  icon: const Icon(Icons.share_outlined, size: 20),
                  onPressed: items.isEmpty ? null : _shareShoppingList,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (widget.isSidePanel)
            Expanded(child: ListView(children: content))
          else
            ...content,
        ],
      ),
    );
  }
}