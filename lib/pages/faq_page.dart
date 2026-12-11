import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../page_header.dart';

class _FaqEntry {
  final String category;
  final String question;
  final String answer;

  const _FaqEntry({
    required this.category,
    required this.question,
    required this.answer,
  });
}

const _faqEntries = [
  _FaqEntry(
    category: 'Inventory',
    question: 'How do I add ingredients to my Pantry, Fridge, or Freezer?',
    answer:
        'Open the Inventory page from the burger menu, select the storage area tab (Pantry, Fridge, or Freezer), and tap the Add button. You can enter a name, quantity (such as "2 cups" or "500 g"), and an optional expiration date.',
  ),
  _FaqEntry(
    category: 'Inventory',
    question: 'How do expiration reminders work?',
    answer:
        'When Expiration Reminders are enabled in Settings, Food Buddy highlights items expiring within your chosen warning window (default 7 days) so you can use them before they spoil.',
  ),
  _FaqEntry(
    category: 'Recipes',
    question: 'How does Food Buddy recommend recipes on the Home screen?',
    answer:
        'Recommendations are ranked by the current time of day (breakfast, lunch, snack, dinner, or dessert), how many required ingredients you already have in stock, your favorites, and recipes you open or cook frequently.',
  ),
  _FaqEntry(
    category: 'Recipes',
    question: 'What happens when I tap "Mark as Made" on a recipe?',
    answer:
        'Food Buddy increments the recipe\'s cooked counter and automatically subtracts matching ingredient quantities from your inventory. Any inventory item that reaches zero is removed.',
  ),
  _FaqEntry(
    category: 'Recipes',
    question: 'Why are some recipes hidden?',
    answer:
        'Recipes are automatically hidden if they do not match your selected Dietary Preferences or if they contain any ingredient in your Avoid Ingredients list. You can also hide individual recipes manually, or toggle the visibility icon in the Recipes search bar to view them.',
  ),
  _FaqEntry(
    category: 'Shopping List',
    question: 'Where do Shopping List suggestions come from?',
    answer:
        'Suggestions are automatically generated from missing ingredients in your top recommended recipes. You can add individual suggestions, tap "Add all", or add custom items manually.',
  ),
  _FaqEntry(
    category: 'Shopping List',
    question: 'What happens when I check off an item on the Shopping List?',
    answer:
        'Checking off a shopping list item opens a quick prompt to add that ingredient directly into your Pantry, Fridge, or Freezer inventory and removes it from your active list.',
  ),
  _FaqEntry(
    category: 'Settings & Data',
    question: 'Where is my data stored and how can I back it up?',
    answer:
        'All inventory items, custom recipes, shopping lists, and preferences are stored locally on your device in SQLite databases. You can export a JSON snapshot of your data anytime under Settings > Data & storage.',
  ),
  _FaqEntry(
    category: 'Settings & Data',
    question: 'How do US and Metric unit conversions work?',
    answer:
        'Switching between US and Metric in Settings automatically converts recognized ingredient quantities (such as oz, lb, cups, fl oz, g, kg, ml, and l) across your inventory and recipes.',
  ),
];

class FaqPage extends StatefulWidget {
  final VoidCallback? onOpenContact;
  const FaqPage({super.key, this.onOpenContact});

  @override
  State<FaqPage> createState() => _FaqPageState();
}

class _FaqPageState extends State<FaqPage> {
  final _searchController = TextEditingController();
  String _query = '';
  String _selectedCategory = 'All';

  static const _categories = [
    'All',
    'Inventory',
    'Recipes',
    'Shopping List',
    'Settings & Data',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    final q = _query.trim().toLowerCase();

    final filtered = _faqEntries.where((entry) {
      if (_selectedCategory != 'All' && entry.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return entry.question.toLowerCase().contains(q) ||
          entry.answer.toLowerCase().contains(q) ||
          entry.category.toLowerCase().contains(q);
    }).toList();

    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: pagePadding(context),
          children: [
            PageHeader(
              title: 'FAQ & Help',
              subtitle: 'Answers to common questions about using Food Buddy',
              action: widget.onOpenContact == null
                  ? null
                  : OutlinedButton.icon(
                      onPressed: widget.onOpenContact,
                      icon: const Icon(Icons.support_agent_outlined, size: 18),
                      label: const Text('Contact & Feedback'),
                    ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _query = val),
              decoration: InputDecoration(
                hintText: 'Search questions or keywords...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final cat in _categories) ...[
                    ChoiceChip(
                      label: Text(cat),
                      selected: _selectedCategory == cat,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (filtered.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(Icons.help_outline, size: 36, color: shades.muted),
                      const SizedBox(height: 8),
                      Text(
                        'No matching questions found.',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: shades.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Try a different search term or reach out on the Contact & Feedback page.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: shades.muted),
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < filtered.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        title: Text(
                          filtered[i].question,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: shades.ink,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            filtered[i].category,
                            style: TextStyle(fontSize: 12, color: shades.muted),
                          ),
                        ),
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              filtered[i].answer,
                              style: TextStyle(
                                color: shades.ink.withValues(alpha: 0.9),
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            if (widget.onOpenContact != null) ...[
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: const Text('Still need help or have a suggestion?'),
                  subtitle: const Text('Reach our team or send feedback directly.'),
                  trailing: FilledButton(
                    onPressed: widget.onOpenContact,
                    child: const Text('Contact us'),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}