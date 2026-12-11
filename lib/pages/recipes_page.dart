import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:food_buddy/main.dart';

import '../app_state.dart';
import '../app_theme.dart';
import '../page_header.dart';
import '../pdf_fonts.dart';

enum _SearchBy { name, ingredient }

enum RecipeFilterAttribute {
  none('All Recipes'),
  meal('Meal'),
  type('Type'),
  difficulty('Difficulty'),
  servings('Servings'),
  duration('Duration (max)'),
  calories('Calories (max)'),
  protein('Protein (min)'),
  carbs('Carbs (max)'),
  fat('Fat (max)');

  final String label;
  const RecipeFilterAttribute(this.label);
}

extension on _SearchBy {
  String get label => switch (this) {
    _SearchBy.name => 'Name',
    _SearchBy.ingredient => 'Ingredient',
  };
    // input for ingredients: quantity, measurement + custom unit, and ingredient, ingredient notes (large clove, quality type)
    // dessert should have its own category, two different fields can get confusing
    //image upload to and personal 
  String get hint => switch (this) {
    _SearchBy.name => 'Search by recipe name',
    _SearchBy.ingredient => 'Search by included ingredients (separated by commas)',
  };
}

class RecipeFilterState {
  MealType? meal;
  String? type;
  Difficulty? difficulty;
  int? servings;
  double? maxDuration;
  double? maxCalories;
  double? minProtein;
  double? maxCarbs;
  double? maxFat;

  bool get hasActiveFilters =>
      meal != null ||
      (type != null && type!.isNotEmpty) ||
      difficulty != null ||
      servings != null ||
      maxDuration != null ||
      maxCalories != null ||
      minProtein != null ||
      maxCarbs != null ||
      maxFat != null;

  void clear() {
    meal = null;
    type = null;
    difficulty = null;
    servings = null;
    maxDuration = null;
    maxCalories = null;
    minProtein = null;
    maxCarbs = null;
    maxFat = null;
  }
}

class RecipesPage extends StatefulWidget {
  final AppState state;
  const RecipesPage({super.key, required this.state});

  @override
  State<RecipesPage> createState() => _RecipesPageState();
}

class _RecipesPageState extends State<RecipesPage> {
  final Set<MealType> _filters = {};
  bool _showHidden = false;
  bool _sortByExpiring = false;
  bool _useItUp = false;

  // Text search
  _SearchBy _searchBy = _SearchBy.name;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  // Attribute filtering
  final RecipeFilterState _activeFilters = RecipeFilterState();

  // Get matches for attribute filtering
  bool _matchesFilters(Recipe r) {
    if (_activeFilters.meal != null && r.meal != _activeFilters.meal) return false;
    if (_activeFilters.difficulty != null && r.difficulty != _activeFilters.difficulty) return false;
    
    if (_activeFilters.type != null && _activeFilters.type!.isNotEmpty) {
      if (r.type.toLowerCase() != _activeFilters.type!.toLowerCase()) return false;
    }
    
    if (_activeFilters.servings != null) {
      if (r.servingSize == null || r.servingSize != _activeFilters.servings) return false;
    }
    
    if (_activeFilters.maxDuration != null) {
      final duration = r.duration;
      if (duration == null || duration > _activeFilters.maxDuration!) return false;
    }
    
    if (_activeFilters.maxCalories != null) {
      if (r.calories < 0 || r.calories > _activeFilters.maxCalories!) return false;
    }
    
    if (_activeFilters.minProtein != null) {
      if (r.protein < 0 || r.protein < _activeFilters.minProtein!) return false;
    }
    
    if (_activeFilters.maxCarbs != null) {
      if (r.carbs < 0 || r.carbs > _activeFilters.maxCarbs!) return false;
    }
    
    if (_activeFilters.maxFat != null) {
      if (r.fat < 0 || r.fat > _activeFilters.maxFat!) return false;
    }
    
    return true;
  }

  // Get matches for text search
  bool _matchesSearch(Recipe r) {
    final q = _query.trim().toLowerCase();
    bool textMatch = true;
    
    // Only evaluate text matching if the user actually typed a query
    if (q.isNotEmpty) {
      textMatch = switch (_searchBy) {
        _SearchBy.name => r.name.toLowerCase().contains(q),
        _SearchBy.ingredient => q
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .every((wanted) => r.ingredients.any((i) => i.name.toLowerCase().contains(wanted))),
      };
    }
    
    // Always check both text search and the attribute filters
    return textMatch && _matchesFilters(r);
  }

  DateTime? _parseExpiration(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final iso = DateTime.tryParse(trimmed);
    if (iso != null) return iso;

    // Fallback for MM/DD/YYYY
    final parts = trimmed.split('/');
    if (parts.length == 3) {
      final month = int.tryParse(parts[0]);
      final day = int.tryParse(parts[1]);
      final year = int.tryParse(parts[2]);
      if (month != null && day != null && year != null) {
        return DateTime(year, month, day);
      }
    }
    return null;
  }

  // Higher score = uses more expiring ingredients, with sooner expirations weighted highest.
  int _expiringScore(RecipeMatch m) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final earliestExpiry = <String, DateTime>{};
    for (final inv in widget.state.ingredients) {
      final exp = _parseExpiration(inv.expiration);
      if (exp == null) continue;

      final key = inv.name.trim().toLowerCase();
      final existing = earliestExpiry[key];
      if (existing == null || exp.isBefore(existing)) {
        earliestExpiry[key] = exp;
      }
    }

    var score = 0;
    for (final name in m.have) {
      final recipeIng = name.trim().toLowerCase();

      // Match exact name first, then fall back to substring match (e.g. "milk" <-> "whole milk")
      DateTime? exp = earliestExpiry[recipeIng];
      if (exp == null) {
        for (final entry in earliestExpiry.entries) {
          if (entry.key.contains(recipeIng) || recipeIng.contains(entry.key)) {
            if (exp == null || entry.value.isBefore(exp)) {
              exp = entry.value;
            }
          }
        }
      }
      if (exp == null) continue;

      final expDay = DateTime(exp.year, exp.month, exp.day);
      final daysLeft = expDay.difference(today).inDays;

      // Any ingredient with an expiration date gets at least 1 pt;
      // items expiring within 14 days get up to 16 pts.
      final urgency = (15 - daysLeft).clamp(1, 20);
      score += urgency;
    }
    return score;
  }

  List<String> _availableTypes() {
    final types = <String>['Appetizer', 'Entree', 'Dessert', 'Drink'];
    for (final r in widget.state.recipes) {
      final t = r.type.trim();
      if (t.isNotEmpty && !types.any((x) => x.toLowerCase() == t.toLowerCase())) {
        types.add(t);
      }
    }
    return types;
  }

  @override
  void dispose() {
    _search.dispose();
    _activeFilters.clear();
    super.dispose();
  }

  Future<void> _openAddDialog() async {
    final recipe = await showDialog<Recipe>(
      context: context,
      builder: (_) => const AddRecipeDialog(),
    );
    if (recipe != null) widget.state.addRecipe(recipe);
  }

  Future<void> _openEditDialog(Recipe existing) async {
    final updated = await showDialog<Recipe>(
      context: context,
      builder: (_) => AddRecipeDialog(initialRecipe: existing), // Adjust param name to match your AddRecipeDialog
    );
    if (updated != null) {
      widget.state.updateRecipe(updated);
    }
  }

  void _openDetails(RecipeMatch match) {
    widget.state.recordOpen(match.recipe);
    showDialog<void>(
      context: context,
      builder: (_) => RecipeDetailDialog(
        match: match,
        state: widget.state,
        onFavorite: () => widget.state.toggleFavorite(match.recipe),
        onHide: () => widget.state.toggleHidden(match.recipe),
        onEdit: () => _openEditDialog(match.recipe),
        onDelete: () => widget.state.deleteRecipe(match.recipe),
      ),
    );
  }

  Widget _card(RecipeMatch m) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: RecipeCard(
      match: m,
      autoHideReason: widget.state.autoHideReason(m.recipe),
      usesUp: widget.state.usesUp(m.recipe),
      onTap: () => _openDetails(m),
      onFavorite: () => widget.state.toggleFavorite(m.recipe),
      onHide: () => widget.state.toggleHidden(m.recipe),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    final narrow = isNarrow(context);
    final usesUp = <Recipe, List<String>>{
      for (final r in widget.state.recipes) r: widget.state.usesUp(r),
    };
    final useItUpCount = widget.state
        .matches(meals: _filters)
        .where((m) => _matchesSearch(m.recipe) && (usesUp[m.recipe] ?? const <String>[]).isNotEmpty)
        .length;
    final matches = widget.state
        .matches(meals: _filters)
        .where((m) => _matchesSearch(m.recipe))
        .where((m) => !_useItUp || (usesUp[m.recipe] ?? const <String>[]).isNotEmpty)
        .toList();
    if (_useItUp) {
      matches.sort((a, b) {
        final diff = (usesUp[b.recipe] ?? const <String>[]).length.compareTo((usesUp[a.recipe] ?? const <String>[]).length);
        if (diff != 0) return diff;
        return b.have.length.compareTo(a.have.length);
      });
    }
    if (_sortByExpiring) {
      matches.sort((a, b) {
        final scoreDiff = _expiringScore(b).compareTo(_expiringScore(a));
        if (scoreDiff != 0) return scoreDiff;
        // Tie-breaker: recipes with more ingredients on hand stay higher
        return b.have.length.compareTo(a.have.length);
      });
    }
    final hidden = matches.where((m) => widget.state.isHidden(m.recipe)).toList();
    final visible = matches.where((m) => !widget.state.isHidden(m.recipe)).toList();
    final favorites = visible.where((m) => m.recipe.favorite).toList();
    final rest = visible.where((m) => !m.recipe.favorite).toList();
    final nothingToShow = visible.isEmpty && (!_showHidden || hidden.isEmpty);

    final searchField = TextField(
      controller: _search,
      onChanged: (value) => setState(() => _query = value),
      keyboardType: TextInputType.text,
      decoration: InputDecoration(
        hintText: _searchBy.hint,
        prefixIcon: const Icon(Icons.search),
        // Suffix actions inside search bar: clear text or open popup filter
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_query.isNotEmpty)
              IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close),
                onPressed: () {
                  _search.clear();
                  setState(() => _query = '');
                },
              ),
            IconButton(
              tooltip: _sortByExpiring
                  ? 'Sort by ingredient match'
                  : 'Prioritize soon-to-expire ingredients',
              isSelected: _sortByExpiring,
              color: _sortByExpiring ? Theme.of(context).colorScheme.primary : null,
              icon: Icon(
                _sortByExpiring ? Icons.hourglass_bottom : Icons.hourglass_empty,
              ),
              onPressed: () => setState(() => _sortByExpiring = !_sortByExpiring),
            ),
            IconButton(
              tooltip: _showHidden
                  ? 'Hide hidden recipes'
                  : 'Show hidden recipes (${hidden.length})',
              isSelected: _showHidden,
              icon: Badge(
                isLabelVisible: !_showHidden && hidden.isNotEmpty,
                label: Text('${hidden.length}'),
                child: Icon(
                  _showHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                ),
              ),
              onPressed: () => setState(() => _showHidden = !_showHidden),
            ),
            // The filter dialog button
            IconButton(
              tooltip: 'Filter recipes',
              icon: Badge(
                isLabelVisible: _activeFilters.hasActiveFilters,
                child: const Icon(Icons.tune),
              ),
              onPressed: () async {
                await showDialog(
                  context: context,
                  builder: (_) => _RecipeFilterDialog(
                    currentFilters: _activeFilters,
                    availableTypes: _availableTypes(),
                  ),
                );
                setState(() {}); // Refresh list with new filter values
              },
            ),
          ],
        ),
      ),
    );

    final searchByToggle = SegmentedButton<_SearchBy>(
      segments: [
        for (final s in _SearchBy.values)
          ButtonSegment(value: s, label: Text(s.label)),
      ],
      selected: {_searchBy},
      showSelectedIcon: false,
      onSelectionChanged: (s) => setState(() {
        _searchBy = s.first;
        _search.clear();
        _query = '';
      }),
    );

    return Padding(
      padding: pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Recipes',
            subtitle: _useItUp
                ? 'Recipes that would finish off something you have'
                : _sortByExpiring
                ? 'Sorted by using up soon-to-expire ingredients'
                : 'Sorted by how many ingredients you already have',
            action: FilledButton.icon(
              onPressed: _openAddDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add recipe'),
            ),
          ),
          const SizedBox(height: 16),
          if (narrow) ...[
            searchField,
            const SizedBox(height: 8),
            searchByToggle,
          ] else
            Row(
              children: [
                Expanded(child: searchField),
                const SizedBox(width: 12),
                searchByToggle,
              ],
            ),
          const SizedBox(height: 10),
          FilterChip(
            avatar: const Icon(Icons.recycling, size: 18),
            label: Text('Use it up ($useItUpCount)'),
            tooltip: 'Show recipes that would finish off an ingredient you have',
            selected: _useItUp,
            onSelected: (on) => setState(() => _useItUp = on),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: nothingToShow
                ? Center(
                    child: Text(
                      _query.trim().isNotEmpty
                          ? 'No recipes match "$_query".'
                          : _useItUp
                          ? 'No recipes would finish off anything you have. Ingredients need a quantity like "200g" or "2" to count.'
                          : hidden.isNotEmpty
                          ? 'All matching recipes are hidden. Tap the eye icon in the search bar to show them.'
                          : _activeFilters.hasActiveFilters
                          ? 'No recipes match these filters.'
                          : 'No recipes yet. Add one to get started.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: shades.muted),
                    ),
                  )
                : ListView(
                    children: [
                      if (favorites.isNotEmpty) ...[
                        _SectionLabel(
                          icon: Icons.star_rounded,
                          label: 'Favorites',
                          count: favorites.length,
                        ),
                        for (final m in favorites) _card(m),
                        const SizedBox(height: 12),
                      ],
                      if (rest.isNotEmpty) ...[
                        _SectionLabel(
                          icon: Icons.menu_book_outlined,
                          label: 'All recipes',
                          count: rest.length,
                        ),
                        for (final m in rest) _card(m),
                        const SizedBox(height: 12),
                      ],
                      if (_showHidden && hidden.isNotEmpty) ...[
                        _SectionLabel(
                          icon: Icons.visibility_off_outlined,
                          label: 'Hidden',
                          count: hidden.length,
                        ),
                        for (final m in hidden) _card(m),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _RecipeFilterDialog extends StatefulWidget {
  final RecipeFilterState currentFilters;
  final List<String> availableTypes;
  const _RecipeFilterDialog({required this.currentFilters, required this.availableTypes});

  @override
  State<_RecipeFilterDialog> createState() => _RecipeFilterDialogState();
}

class _RecipeFilterDialogState extends State<_RecipeFilterDialog> {
  late MealType? _meal = widget.currentFilters.meal;
  late Difficulty? _difficulty = widget.currentFilters.difficulty;
  
  late final TextEditingController _servings = TextEditingController(text: widget.currentFilters.servings?.toString() ?? '');
  late final TextEditingController _duration = TextEditingController(text: widget.currentFilters.maxDuration?.toString() ?? '');
  late final TextEditingController _calories = TextEditingController(text: widget.currentFilters.maxCalories?.toString() ?? '');
  late final TextEditingController _protein = TextEditingController(text: widget.currentFilters.minProtein?.toString() ?? '');
  late final TextEditingController _carbs = TextEditingController(text: widget.currentFilters.maxCarbs?.toString() ?? '');
  late final TextEditingController _fat = TextEditingController(text: widget.currentFilters.maxFat?.toString() ?? '');
  late String? _type = widget.currentFilters.type;

  @override
  void dispose() {
    _servings.dispose();
    _duration.dispose();
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Filter Recipes'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Meal Filter (Enum List)
              const Text('Meal', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Any'),
                    selected: _meal == null,
                    onSelected: (_) => setState(() => _meal = null),
                  ),
                  for (final m in MealType.values)
                    ChoiceChip(
                      label: Text(m.label),
                      selected: _meal == m,
                      onSelected: (_) => setState(() => _meal = m),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Difficulty Filter (Enum List)
              const Text('Difficulty', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Any'),
                    selected: _difficulty == null,
                    onSelected: (_) => setState(() => _difficulty = null),
                  ),
                  for (final d in Difficulty.values)
                    ChoiceChip(
                      label: Text(d.label),
                      selected: _difficulty == d,
                      onSelected: (_) => setState(() => _difficulty = d),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              const Text('Type', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Any'),
                    selected: _type == null || _type!.isEmpty,
                    onSelected: (_) => setState(() => _type = null),
                  ),
                  for (final t in widget.availableTypes)
                    ChoiceChip(
                      label: Text(t),
                      selected: _type?.toLowerCase() == t.toLowerCase(),
                      onSelected: (_) => setState(() => _type = t),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              
              // Servings (Integer only)
              TextField(
                controller: _servings,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Exact Servings'),
              ),
              const SizedBox(height: 12),
              
              // Max Duration (Decimals allowed)
              TextField(
                controller: _duration,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                decoration: const InputDecoration(labelText: 'Max Duration (mins)'),
              ),
              const SizedBox(height: 12),
              
              // Max Calories
              TextField(
                controller: _calories,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                decoration: const InputDecoration(labelText: 'Max Calories'),
              ),
              const SizedBox(height: 12),
              
              // Min Protein
              TextField(
                controller: _protein,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                decoration: const InputDecoration(labelText: 'Min Protein (g)'),
              ),
              const SizedBox(height: 12),
              
              // Max Carbs
              TextField(
                controller: _carbs,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                decoration: const InputDecoration(labelText: 'Max Carbs (g)'),
              ),
              const SizedBox(height: 12),
              
              // Max Fat
              TextField(
                controller: _fat,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                decoration: const InputDecoration(labelText: 'Max Fat (g)'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            widget.currentFilters.clear();
            Navigator.pop(context);
          },
          child: const Text('Clear All'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            widget.currentFilters.meal = _meal;
            widget.currentFilters.difficulty = _difficulty;
            widget.currentFilters.type = _type;
            widget.currentFilters.servings = int.tryParse(_servings.text.trim());
            widget.currentFilters.maxDuration = double.tryParse(_duration.text.trim());
            widget.currentFilters.maxCalories = double.tryParse(_calories.text.trim());
            widget.currentFilters.minProtein = double.tryParse(_protein.text.trim());
            widget.currentFilters.maxCarbs = double.tryParse(_carbs.text.trim());
            widget.currentFilters.maxFat = double.tryParse(_fat.text.trim());
            Navigator.pop(context);
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final bool? expanded;
  final VoidCallback? onTap;

  const _SectionLabel({
    required this.icon,
    required this.label,
    required this.count,
    this.expanded,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 20, color: shades.muted),
            const SizedBox(width: 8),
            Text(
              '$label ($count)',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: shades.ink,
              ),
            ),
            if (expanded != null) ...[
              const SizedBox(width: 4),
              Icon(
                expanded! ? Icons.expand_less : Icons.expand_more,
                color: shades.muted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class RecipeCard extends StatelessWidget {
  final RecipeMatch match;
  final String? autoHideReason;
  final List<String> usesUp;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  final VoidCallback onHide;

  const RecipeCard({
    super.key,
    required this.match,
    this.autoHideReason,
    this.usesUp = const [],
    required this.onTap,
    required this.onFavorite,
    required this.onHide,
  });

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final r = match.recipe;
    final complete = match.missing.isEmpty;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              if (r.image != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    r.image!,
                    width: 64,
                    height: 64,
                    cacheWidth: 128,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              _MatchRing(have: match.have.length, total: r.ingredients.length),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            r.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: shades.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Chip(
                          label: Text(r.meal.label),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      complete
                          ? 'You have everything for this.'
                          : 'Missing: ${match.missing.join(', ')}',
                      style: TextStyle(
                        color: complete ? shades.matchComplete : shades.muted,
                      ),
                    ),
                    if (usesUp.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.recycling, size: 15, color: primary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Uses up: ${usesUp.join(', ')}',
                              style: TextStyle(
                                color: primary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (r.hidden || autoHideReason != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        r.hidden ? 'Hidden by you' : 'Hidden: $autoHideReason',
                        style: TextStyle(
                          color: shades.muted,
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: r.favorite
                    ? 'Remove from favorites'
                    : 'Add to favorites',
                onPressed: onFavorite,
                icon: Icon(
                  r.favorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: r.favorite ? primary : shades.muted,
                ),
              ),
              if (autoHideReason != null && !r.hidden)
                IconButton(
                  tooltip: '$autoHideReason (change in Account preferences)',
                  onPressed: null,
                  icon: Icon(Icons.block, color: shades.muted),
                )
              else
                IconButton(
                  tooltip: r.hidden ? 'Unhide' : 'Hide',
                  onPressed: onHide,
                  icon: Icon(
                    r.hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: shades.muted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatNumber(double value) =>
    value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(1);

String _dailyValue(double amount, double dailyValue) =>
    ' (${(amount / dailyValue * 100).round()}% DV)';

List<String> splitInstructionSteps(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return [];
  final leadingNumber = RegExp(r'^\d{1,2}[.)]\s+');

  final lines = trimmed
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (lines.length > 1) {
    return lines.map((l) => l.replaceFirst(leadingNumber, '')).toList();
  }

  final marker = RegExp(r'(?:^|\s)(\d{1,2})[.)]\s+');
  final markerStarts = <int>[];
  final contentStarts = <int>[];
  var expected = 1;
  for (final m in marker.allMatches(trimmed)) {
    if (int.parse(m.group(1)!) == expected) {
      markerStarts.add(m.start);
      contentStarts.add(m.end);
      expected++;
    }
  }
  if (markerStarts.length < 2) return [trimmed.replaceFirst(leadingNumber, '')];

  final steps = <String>[];
  final intro = trimmed.substring(0, markerStarts.first).trim();
  if (intro.isNotEmpty) steps.add(intro);
  for (var i = 0; i < contentStarts.length; i++) {
    final end = i + 1 < markerStarts.length ? markerStarts[i + 1] : trimmed.length;
    final step = trimmed.substring(contentStarts[i], end).trim();
    if (step.isNotEmpty) steps.add(step);
  }
  return steps;
}

class IngredientLine {
  final String amount;
  final String name;
  final String note;
  const IngredientLine(this.amount, this.name, this.note);
}

const _measureWords = {
  'g', 'kg', 'ml', 'l', 'tsp', 'tbsp', 'cup', 'cups', 'oz', 'fl', 'lb', 'lbs',
  'pinch', 'pack', 'packs', 'slice', 'slices', 'sprig', 'sprigs', 'clove', 'cloves',
  'stick', 'sticks', 'bunch', 'can', 'cans', 'tin', 'tins', 'jar', 'jars', 'bag',
  'piece', 'pieces', 'rasher', 'rashers', 'sheet', 'sheets', 'pod', 'pods',
  'handful', 'dash', 'thumb-sized',
};

const _compactUnits = {'g', 'kg', 'ml', 'l'};

String formatAmount(double value) {
  const fractions = [(0.125, '⅛'), (0.25, '¼'), (0.33, '⅓'), (0.5, '½'), (0.67, '⅔'), (0.75, '¾')];
  final whole = value.floor();
  final part = value - whole;
  if (part < 0.01) return '$whole';
  for (final (fraction, symbol) in fractions) {
    if ((part - fraction).abs() < 0.02) {
      return whole == 0 ? symbol : '$whole$symbol';
    }
  }
  return value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
}

IngredientLine formatIngredient(String name, String quantity) {
  final match = RegExp(r'^\s*(\d+(?:\.\d+)?)\s*,?\s*(.*)$').firstMatch(quantity);
  if (match == null) {
    return IngredientLine('', name, quantity.trim());
  }

  final number = formatAmount(double.parse(match.group(1)!));
  final rest = match.group(2)!.trim();
  if (rest.isEmpty) return IngredientLine(number, name, '');

  final lowerName = name.toLowerCase();
  final lowerRest = rest.toLowerCase();
  if (lowerRest.startsWith(lowerName)) {
    return IngredientLine(number, rest, '');
  }
  final singular = lowerRest.endsWith('s') ? lowerRest.substring(0, lowerRest.length - 1) : lowerRest;
  final nameWords = lowerName.split(RegExp(r'[\s,]+'));
  if (singular.length >= 3 &&
      !singular.contains(' ') &&
      nameWords.any((w) => w.startsWith(singular))) {
    return IngredientLine(number, name, '');
  }

  final words = rest.split(RegExp(r'\s+'));
  if (words.any((w) => _measureWords.contains(w.toLowerCase()))) {
    final gap = _compactUnits.contains(lowerRest) ? '' : ' ';
    return IngredientLine('$number$gap$rest', name, '');
  }
  return IngredientLine(number, name, rest);
}

pw.ImageProvider? _pdfImage(Uint8List? bytes) {
  if (bytes == null) return null;
  try {
    return pw.MemoryImage(bytes);
  } catch (_) {
    return null;
  }
}

Future<void> printRecipe(Recipe r, String Function(String) convert) async {
  final steps = splitInstructionSteps(r.instructions);
  final meta = [
    if (r.servingSize != null) 'Serves ${r.servingSize}',
    if (r.duration != null && r.duration! > 0) '${r.duration} min',
    r.difficulty.label,
    if (r.calories > 0) '${r.calories.round()} kcal',
    if (r.dietRestriction.isNotEmpty && r.dietRestriction != 'None') r.dietRestriction,
  ].join('  ·  ');
  const grey = PdfColors.grey600;
  const body = 9.5;

  final photo = _pdfImage(r.image);

  pw.Widget ingredientLine(RecipeIngredient ing) {
    final line = formatIngredient(ing.name, convert(ing.quantity));
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.RichText(
        text: pw.TextSpan(
          style: const pw.TextStyle(fontSize: body),
          children: [
            if (line.amount.isNotEmpty)
              pw.TextSpan(
                text: '${line.amount}  ',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
            pw.TextSpan(text: line.name),
            if (line.note.isNotEmpty)
              pw.TextSpan(text: ', ${line.note}', style: const pw.TextStyle(color: grey)),
          ],
        ),
      ),
    );
  }

  pw.Widget heading(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
        child: pw.Text(
          text,
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        ),
      );

  final half = (r.ingredients.length / 2).ceil();
  final leftColumn = r.ingredients.length > 5 ? r.ingredients.sublist(0, half) : r.ingredients;
  final rightColumn = r.ingredients.length > 5 ? r.ingredients.sublist(half) : <RecipeIngredient>[];

  await Printing.layoutPdf(
    name: r.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_'),
    onLayout: (PdfPageFormat format) async {
      final doc = pw.Document(theme: await pdfTheme());
      doc.addPage(
        pw.MultiPage(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(28),
          build: (pw.Context context) => [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        r.name,
                        style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(meta, style: const pw.TextStyle(fontSize: 9, color: grey)),
                    ],
                  ),
                ),
                if (photo != null) ...[
                  pw.SizedBox(width: 12),
                  pw.ClipRRect(
                    horizontalRadius: 6,
                    verticalRadius: 6,
                    child: pw.Image(photo, width: 84, height: 84, fit: pw.BoxFit.cover),
                  ),
                ],
              ],
            ),
            pw.Divider(height: 14, thickness: 0.5, color: PdfColors.grey400),
            heading('Ingredients'),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [for (final ing in leftColumn) ingredientLine(ing)],
                  ),
                ),
                if (rightColumn.isNotEmpty) ...[
                  pw.SizedBox(width: 16),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [for (final ing in rightColumn) ingredientLine(ing)],
                    ),
                  ),
                ],
              ],
            ),
            heading('Instructions'),
            for (var i = 0; i < steps.length; i++)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (steps.length > 1)
                      pw.SizedBox(
                        width: 14,
                        child: pw.Text(
                          '${i + 1}.',
                          style: pw.TextStyle(fontSize: body, fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                    pw.Expanded(
                      child: pw.Text(
                        steps[i],
                        style: const pw.TextStyle(fontSize: body, lineSpacing: 1.5),
                      ),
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

class RecipeDetailDialog extends StatelessWidget {
  final RecipeMatch match;
  final AppState state;
  final VoidCallback onFavorite;
  final VoidCallback onHide;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const RecipeDetailDialog({
    super.key,
    required this.match,
    required this.state,
    required this.onFavorite,
    required this.onHide,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    final r = match.recipe;
    final steps = splitInstructionSteps(r.instructions);

    final details = [
      if (r.duration != null && r.duration! > 0) (Icons.schedule, '${r.duration} min'),
      if (r.servingSize != null)
        (Icons.people_outline, 'Serves ${r.servingSize}'),
      (Icons.signal_cellular_alt, r.difficulty.label),
    ];

    final nutritionDetails = [
      if (r.calories > 0) (Icons.local_fire_department, '${_formatNumber(r.calories)} kcal${_dailyValue(r.calories, 2000)}'),
      if (r.protein > 0) (Icons.fitness_center, '${_formatNumber(r.protein)} g protein${_dailyValue(r.protein, 50)}'),
      if (r.carbs > 0) (Icons.bakery_dining, '${_formatNumber(r.carbs)} g carbs${_dailyValue(r.carbs, 275)}'),
      if (r.fat > 0) (Icons.egg, '${_formatNumber(r.fat)} g fat${_dailyValue(r.fat, 78)}'),
    ];

    return AlertDialog(
      scrollable: true,
      title: Row(
        children: [
          Expanded(child: Text(r.name)),
          IconButton(
            tooltip: 'Print recipe',
            onPressed: () => printRecipe(r, state.displayQuantity),
            icon: const Icon(Icons.print_outlined),
          ),
          if (onEdit != null)
            IconButton(
              tooltip: 'Edit recipe',
              onPressed: () {
                Navigator.pop(context);
                onEdit!();
              },
              icon: const Icon(Icons.edit_outlined),
            ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Delete recipe',
              color: Theme.of(context).colorScheme.error,
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete recipe?'),
                    content: Text('Are you sure you want to delete "${r.name}"?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Theme.of(ctx).colorScheme.error,
                          foregroundColor: Theme.of(ctx).colorScheme.onError,
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true && context.mounted) {
                  Navigator.pop(context);
                  onDelete!();
                }
              },
              icon: const Icon(Icons.delete_outline),
            ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (r.image != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  r.image!,
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 16),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(label: Text(r.meal.label)),
                if (r.type.isNotEmpty) Chip(label: Text(r.type)),
              ],
            ),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 20,
                runSpacing: 8,
                children: [
                  for (final (icon, label) in details)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 18, color: shades.muted),
                        const SizedBox(width: 6),
                        Text(label, style: TextStyle(color: shades.muted)),
                      ],
                    ),
                ],
              ),
            ],
            if (nutritionDetails.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 20,
                runSpacing: 8,
                children: [
                  for (final (icon, label) in nutritionDetails)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 18, color: shades.muted),
                        const SizedBox(width: 6),
                        Text(label, style: TextStyle(color: shades.muted)),
                      ],
                    ),
                ],
              ),
            ],
            if (r.dietRestriction.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.no_food, size: 18, color: shades.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Dietary restrictions: ${r.dietRestriction}',
                      style: TextStyle(color: shades.muted),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            Text(
              'Ingredients (${match.have.length}/${r.ingredients.length} on hand)',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (r.ingredients.isEmpty)
              Text(
                'No ingredients listed.',
                style: TextStyle(color: shades.muted),
              ),
            for (final ing in r.ingredients)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Icon(
                      match.have.contains(ing.name)
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: match.have.contains(ing.name)
                          ? shades.matchComplete
                          : shades.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final line = formatIngredient(
                            ing.name,
                            state.displayQuantity(ing.quantity),
                          );
                          return Text.rich(
                            TextSpan(
                              children: [
                                if (line.amount.isNotEmpty)
                                  TextSpan(
                                    text: '${line.amount}  ',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                TextSpan(text: line.name),
                                if (line.note.isNotEmpty)
                                  TextSpan(
                                    text: ', ${line.note}',
                                    style: TextStyle(color: shades.muted),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            const Text(
              'Instructions',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (steps.isEmpty)
              Text(
                'No instructions yet.',
                style: TextStyle(color: shades.muted),
              ),
            if (steps.length == 1)
              SelectableText(steps.first, style: const TextStyle(height: 1.5)),
            if (steps.length > 1)
              for (var i = 0; i < steps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${i + 1}.',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                          ),
                        ),
                      ),
                      Expanded(
                        child: SelectableText(
                          steps[i],
                          style: const TextStyle(height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
      actions: [
        if (match.missing.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () async {
              final count = match.missing.length;
              await state.addMissingIngredientsToShoppingList(match.missing);

              if (!context.mounted) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Added $count missing ${count == 1 ? 'ingredient' : 'ingredients'} to shopping list.',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.add_shopping_cart),
            label: Text('Add ${match.missing.length} missing to list'),
          ),
        FilledButton.icon(
          onPressed: () async {
            // Await the inventory deduction
            await state.markRecipeAsMade(match.recipe);
            
            if (!context.mounted) return;
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Cooked ${match.recipe.name}! Inventory updated.')),
            );
          },
          icon: const Icon(Icons.restaurant),
          label: const Text('Made Recipe'),
        ),
        TextButton.icon(
          onPressed: () {
            Navigator.pop(context);
            onHide();
          },
          icon: Icon(
            r.hidden
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          label: Text(r.hidden ? 'Unhide' : 'Hide'),
        ),
        FilledButton.icon(
          onPressed: () {
            Navigator.pop(context);
            onFavorite();
          },
          icon: Icon(
            r.favorite ? Icons.star_rounded : Icons.star_outline_rounded,
          ),
          label: Text(r.favorite ? 'Unfavorite' : 'Favorite'),
        ),
      ],
    );
  }
}

class _MatchRing extends StatelessWidget {
  final int have;
  final int total;
  const _MatchRing({required this.have, required this.total});

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    final complete = total > 0 && have == total;
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CircularProgressIndicator(
              value: total == 0 ? 0 : have / total,
              strokeWidth: 5,
              backgroundColor: shades.ink.withValues(alpha: 0.12),
              color: complete ? shades.matchComplete : shades.matchPartial,
            ),
          ),
          Text(
            '$have/$total',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class AddRecipeDialog extends StatefulWidget {
  final Recipe? initialRecipe;

  const AddRecipeDialog({super.key, this.initialRecipe});

  @override
  State<AddRecipeDialog> createState() => _AddRecipeDialogState();
}

class _AddRecipeDialogState extends State<AddRecipeDialog> {
  final _name = TextEditingController();
  final _type = TextEditingController();
  final _instructions = TextEditingController();
  final TextEditingController _duration = TextEditingController();
  final TextEditingController _servings = TextEditingController();
  MealType _meal = MealType.dinner;
  Difficulty _difficulty = Difficulty.easy;
  String? _nameError;
  final TextEditingController _ingNameController = TextEditingController();
  final TextEditingController _ingQtyController = TextEditingController();
  final List<RecipeIngredient> _ingredients = [];
  String? _ingredientError;

  bool _showAdvanced = false;
  final TextEditingController _dietRestriction = TextEditingController();
  final TextEditingController _calories = TextEditingController();
  final TextEditingController _protein = TextEditingController();
  final TextEditingController _carbs = TextEditingController();
  final TextEditingController _fat = TextEditingController();
  Uint8List? _image;

  @override
  void initState() {
    super.initState();
    final r = widget.initialRecipe;
    if (r == null) return;

    _image = r.image;

    _name.text = r.name;
    _type.text = r.type;
    _instructions.text = r.instructions;
    _meal = r.meal;
    _difficulty = r.difficulty;
    _ingredients.addAll(r.ingredients);

    if (r.duration != null) _duration.text = r.duration.toString();
    if (r.servingSize != null) _servings.text = r.servingSize.toString();

    _dietRestriction.text = r.dietRestriction;
    if (r.calories > 0) _calories.text = _formatCleanNum(r.calories);
    if (r.protein > 0) _protein.text = _formatCleanNum(r.protein);
    if (r.carbs > 0) _carbs.text = _formatCleanNum(r.carbs);
    if (r.fat > 0) _fat.text = _formatCleanNum(r.fat);

    // Automatically expand Advanced Options if any advanced values exist
    if (r.dietRestriction.isNotEmpty ||
        r.calories > 0 ||
        r.protein > 0 ||
        r.carbs > 0 ||
        r.fat > 0) {
      _showAdvanced = true;
    }
  }

  String _formatCleanNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  Future<void> _pickImage() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 80,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() => _image = bytes);
  }

  void _addIngredient() {
    final name = _ingNameController.text.trim().toTitleCase();
    final qty = _ingQtyController.text.trim();

    if (name.isEmpty) return;

    setState(() {
      _ingredients.add(RecipeIngredient(name: name, quantity: qty));
      _ingredientError = null;
    });

    _ingNameController.clear();
    _ingQtyController.clear();
  }

  void _submit() {
    _addIngredient();
    final name = _name.text.trim();
    setState(() {
      _nameError = name.isEmpty ? 'Enter a recipe name.' : null;
      _ingredientError = _ingredients.isEmpty
          ? 'Add at least one ingredient.'
          : null;
    });
    if (_nameError != null || _ingredientError != null) return;

    final durationValue = int.tryParse(_duration.text.trim());
    final servingsValue = int.tryParse(_servings.text.trim());
    final double calorieValue = double.tryParse(_calories.text.trim()) ?? 0.0;
    final double proteinValue = double.tryParse(_protein.text.trim()) ?? 0.0;
    final double carbValue = double.tryParse(_carbs.text.trim()) ?? 0.0;
    final double fatValue = double.tryParse(_fat.text.trim()) ?? 0.0;

    final existing = widget.initialRecipe;
    Navigator.pop(
      context,
      Recipe(
        id: existing?.id,
        name: name,
        type: _type.text.trim(),
        meal: _meal,
        instructions: _instructions.text.trim(),
        dietRestriction: _dietRestriction.text.trim(),
        duration: durationValue,
        servingSize: servingsValue,
        calories: calorieValue,
        protein: proteinValue,
        carbs: carbValue,
        fat: fatValue,
        difficulty: _difficulty,
        ingredients: List.of(_ingredients),
        favorite: existing?.favorite ?? false,
        hidden: existing?.hidden ?? false,
        clicks: existing?.clicks ?? 0,
        timesMade: existing?.timesMade ?? 0,
        image: _image,
      ),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _type.dispose();
    _instructions.dispose();
    _duration.dispose();
    _servings.dispose();
    _dietRestriction.dispose();
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _ingNameController.dispose();
    _ingQtyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initialRecipe == null ? 'Add recipe' : 'Edit recipe'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_image != null)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        _image!,
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Row(
                        children: [
                          IconButton.filledTonal(
                            tooltip: 'Change photo',
                            onPressed: _pickImage,
                            icon: const Icon(Icons.photo_library_outlined),
                          ),
                          const SizedBox(width: 4),
                          IconButton.filledTonal(
                            tooltip: 'Remove photo',
                            onPressed: () => setState(() => _image = null),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else
                OutlinedButton.icon(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Add photo'),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Recipe name',
                  errorText: _nameError,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _type,
                decoration: const InputDecoration(labelText: 'Type (optional)'),
              ),
              const SizedBox(height: 16),
              Text(
                'Meal',
                style: TextStyle(color: AppShades.of(context).muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in MealType.values)
                    ChoiceChip(
                      label: Text(m.label),
                      selected: _meal == m,
                      onSelected: (_) => setState(() => _meal = m),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              // --- INGREDIENT INPUT SECTION ---
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _ingNameController,
                      decoration: const InputDecoration(
                        labelText: 'Ingredient Name',
                        hintText: 'e.g. Flour',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: _ingQtyController,
                      decoration: const InputDecoration(
                        labelText: 'Quantity',
                        hintText: 'e.g. 2 cups',
                      ),
                      onSubmitted: (_) => _addIngredient(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Add ingredient',
                    onPressed: _addIngredient,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              if (_ingredientError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_ingredientError!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final ing in _ingredients)
                    InputChip(
                      label: Text('${ing.quantity.isNotEmpty ? "${ing.quantity} " : ""}${ing.name}'),
                      onDeleted: () => setState(() => _ingredients.remove(ing)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _duration,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  // This regular expression strictly allows only numbers
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: const InputDecoration(
                  labelText: 'Prep Time (Minutes)',
                  hintText: 'e.g. 30, 200',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _servings,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  // This regular expression strictly allows only numbers
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Servings',
                  hintText: 'e.g. 4',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Difficulty',
                style: TextStyle(color: AppShades.of(context).muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in Difficulty.values)
                    ChoiceChip(
                      label: Text(m.label),
                      selected: _difficulty == m,
                      onSelected: (_) => setState(() => _difficulty = m),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _instructions,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(labelText: 'Instructions'),
              ),
              const SizedBox(height: 16),
              // Advanced Collapsable Button
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _showAdvanced = !_showAdvanced; // Flips true <-> false
                  });
                },
                icon: Icon(
                  _showAdvanced ? Icons.expand_less : Icons.expand_more,
                ),
                label: Text(
                  _showAdvanced ? 'Hide Advanced' : 'Advanced Options',
                ),
              ),
              // Advanced Fields
              if (_showAdvanced) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _dietRestriction,
                  decoration: const InputDecoration(
                    labelText: 'Dietary Restrictions',
                    hintText: 'e.g. Gluten-Free, Vegan, Low-Carb',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _calories,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ), // Better mobile keyboard for decimals
                  inputFormatters: [
                    // This regular expression strictly allows only numbers and a decimal point
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Calories',
                    hintText: 'e.g. 450',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _protein,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ), // Better mobile keyboard for decimals
                  inputFormatters: [
                    // This regular expression strictly allows only numbers and a decimal point
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Protein (g)',
                    hintText: 'e.g. 30',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _carbs,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ), // Better mobile keyboard for decimals
                  inputFormatters: [
                    // This regular expression strictly allows only numbers and a decimal point
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Carbs (g)',
                    hintText: 'e.g. 45',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _fat,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ), // Better mobile keyboard for decimals
                  inputFormatters: [
                    // This regular expression strictly allows only numbers and a decimal point
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Fat (g)',
                    hintText: 'e.g. 15',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save recipe')),
      ],
    );
  }
}