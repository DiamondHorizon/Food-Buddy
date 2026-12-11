import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'ingredient_database.dart';
import 'recipe_database.dart';
import 'shopping_list_database.dart';
import 'settings_database.dart';
import 'app_theme.dart';

const dietTagOptions = ['Vegetarian', 'Vegan', 'Gluten-free', 'Dairy-free'];

const demoAccountEmail = 'demo@foodbuddy.app';
const demoAccountPassword = 'foodbuddy';

enum StorageArea { pantry, fridge, freezer }

extension StorageAreaStyle on StorageArea {
  String get label => switch (this) {
        StorageArea.pantry => 'Pantry',
        StorageArea.fridge => 'Fridge',
        StorageArea.freezer => 'Freezer',
      };

  Color get light => switch (this) {
        StorageArea.pantry => AppColors.pantryLight,
        StorageArea.fridge => AppColors.fridgeLight,
        StorageArea.freezer => AppColors.freezerLight,
      };

  Color get mid => switch (this) {
        StorageArea.pantry => AppColors.pantry,
        StorageArea.fridge => AppColors.fridge,
        StorageArea.freezer => AppColors.freezer,
      };

  Color get dark => switch (this) {
        StorageArea.pantry => AppColors.pantryDark,
        StorageArea.fridge => AppColors.fridgeDark,
        StorageArea.freezer => AppColors.freezerDark,
      };

  Color headerBg(bool isDark) => isDark ? Color.lerp(dark, Colors.black, 0.5)! : light;

  Color iconColor(bool isDark) => isDark ? Color.lerp(mid, Colors.white, 0.4)! : dark;

  IconData get icon => switch (this) {
        StorageArea.pantry => Icons.inventory_2_outlined,
        StorageArea.fridge => Icons.kitchen_outlined,
        StorageArea.freezer => Icons.ac_unit,
      };
}

StorageArea storageAreaFrom(Object? value) => StorageArea.values.firstWhere(
      (a) => a.name == value.toString().toLowerCase(),
      orElse: () => StorageArea.pantry,
    );

enum MealType { breakfast, lunch, dinner, snack, dessert, drink }

extension MealTypeLabel on MealType {
  String get label => name[0].toUpperCase() + name.substring(1);
}

MealType mealTypeFrom(Object? value) => MealType.values.firstWhere(
      (m) => m.name == value.toString().trim().toLowerCase(),
      orElse: () => MealType.dinner,
    );

MealType mealForHour(int hour) => switch (hour) {
      >= 5 && < 11 => MealType.breakfast,
      >= 11 && < 15 => MealType.lunch,
      >= 15 && < 17 => MealType.snack,
      >= 17 && < 21 => MealType.dinner,
      _ => MealType.dessert,
    };

enum Difficulty { easy, intermediate, advanced, difficult, experienced }

extension DifficultyLabel on Difficulty {
  String get label => name[0].toUpperCase() + name.substring(1);
}

Difficulty difficultyFrom(Object? value) => Difficulty.values.firstWhere(
      (m) => m.name == value.toString().trim().toLowerCase(),
      orElse: () => Difficulty.easy,
    );

class Ingredient {
  final int? id;
  final String name;
  final String quantity;
  final String expiration;
  final StorageArea area;

  const Ingredient({this.id, required this.name, this.quantity = '', this.expiration = '', required this.area});

  factory Ingredient.fromMap(Map<String, dynamic> row) => Ingredient(
        id: row['id'] as int?,
        name: (row['name'] as String).trim().toLowerCase(),
        quantity: (row['quantity'] as String?) ?? '',
        expiration: (row['expiration'] as String?) ?? '',
        area: storageAreaFrom(row['area']),
      );
}

class RecipeIngredient {
  final String name;
  final String quantity; // e.g. "2 cups", "100g", "3"

  RecipeIngredient({required this.name, required this.quantity});

  // Serialization helpers if storing in SQLite as JSON text or comma-separated strings
  Map<String, dynamic> toJson() => {'name': name, 'quantity': quantity};
  
  factory RecipeIngredient.fromJson(Map<String, dynamic> json) => 
      RecipeIngredient(name: json['name'], quantity: json['quantity'] ?? '');
}

class Recipe {
  final int? id;
  final String name;
  final String type;
  final MealType meal;
  final String instructions;
  final String dietRestriction;
  final int? duration;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final Difficulty difficulty;
  final int? servingSize;
  final List<RecipeIngredient> ingredients;
  final bool favorite;
  final bool hidden;
  final int clicks;
  final int timesMade;
  final Uint8List? image;

  const Recipe({
    this.id,
    required this.name,
    this.type = '',
    required this.meal,
    this.instructions = '',
    this.dietRestriction = '',
    this.duration,
    this.calories = 0.0,
    this.protein = 0.0,
    this.carbs = 0.0,
    this.fat = 0.0,
    this.difficulty = Difficulty.easy,
    this.servingSize,
    required this.ingredients,
    this.favorite = false,
    this.hidden = false,
    this.clicks = 0,
    this.timesMade = 0,
    this.image,
  });

  factory Recipe.fromMap(Map<String, dynamic> row) => Recipe(
        id: row['id'] as int?,
        name: row['name'] as String,
        type: (row['type'] as String?) ?? '',
        meal: mealTypeFrom(row['meal']),
        instructions: (row['instructions'] as String?) ?? '',
        dietRestriction: (row['dietRestriction'] as String?) ?? '',
        duration: (row['duration'] as num?)?.toInt(),
        calories: (row['calories'] as num?)?.toDouble() ?? 0.0,
        protein: (row['protein'] as num?)?.toDouble() ?? 0.0,
        carbs: (row['carbs'] as num?)?.toDouble() ?? 0.0,
        fat: (row['fat'] as num?)?.toDouble() ?? 0.0,
        difficulty: difficultyFrom(row['difficulty']),
        servingSize: (row['servingSize'] as num?)?.toInt(),
        ingredients: row['ingredients'] != null && (row['ingredients'] as String).isNotEmpty
          ? (jsonDecode(row['ingredients'] as String) as List)
              .map((e) => RecipeIngredient.fromJson(e as Map<String, dynamic>))
              .toList()
          : [],
        favorite: row['favorite'] == 1,
        hidden: row['hidden'] == 1,
        clicks: (row['clicks'] as num?)?.toInt() ?? 0,
        timesMade: (row['timesMade'] as num?)?.toInt() ?? 0,
        image: switch (row['image']) {
          final Uint8List bytes => bytes,
          final List<int> bytes => Uint8List.fromList(bytes),
          _ => null,
        },
      );
}

class RecipeMatch {
  final Recipe recipe;
  final List<String> have;
  final List<String> missing;
  const RecipeMatch(this.recipe, this.have, this.missing);
}

class ShoppingItem {
  final String name;
  final bool isCustom;
  const ShoppingItem({required this.name, required this.isCustom});
}

class AppState extends ChangeNotifier {
  List<Ingredient> ingredients = [];
  List<Recipe> recipes = [];
  List<Map<String, dynamic>> _savedShoppingRows = [];
  bool darkMode = false;

int defaultStartupTab = 0;
StorageArea defaultStorageArea = StorageArea.pantry;
int expirationWarningDays = 7;

  Set<String> dietTags = {};
  List<String> avoidIngredients = [];
  bool expirationReminders = false;
  bool useMetric = false;
  bool stylizedMenu = false;
  Map<String, Color> pageAccents = {};

  bool signedIn = false;
  String accountName = 'Food Buddy Tester';
  String accountEmail = demoAccountEmail;
  String _accountPassword = demoAccountPassword;

  bool _settingsLoaded = false;

  void setDefaultStartupTab(int index) {
    defaultStartupTab = index.clamp(0, 2);
    _save('defaultStartupTab', defaultStartupTab.toString());
    notifyListeners();
  }

  void setDefaultStorageArea(StorageArea area) {
    defaultStorageArea = area;
    _save('defaultStorageArea', area.name);
    notifyListeners();
  }

  void setExpirationWarningDays(int days) {
    expirationWarningDays = days;
    _save('expirationWarningDays', days.toString());
    notifyListeners();
  }

  String exportDataAsJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'exportedAt': DateTime.now().toIso8601String(),
      'preferences': {
        'darkMode': darkMode,
        'useMetric': useMetric,
        'expirationReminders': expirationReminders,
        'expirationWarningDays': expirationWarningDays,
        'defaultStartupTab': defaultStartupTab,
        'defaultStorageArea': defaultStorageArea.name,
        'dietTags': dietTags.toList(),
        'avoidIngredients': avoidIngredients,
      },
      'inventory': [
        for (final i in ingredients)
          {
            'name': i.name,
            'quantity': i.quantity,
            'expiration': i.expiration,
            'area': i.area.name,
          },
      ],
      'shoppingList': [
        for (final s in shoppingList) s.name,
      ],
      'recipes': [
        for (final r in recipes)
          {
            'name': r.name,
            'type': r.type,
            'meal': r.meal.label,
            'dietRestriction': r.dietRestriction,
            'duration': r.duration,
            'servingSize': r.servingSize,
            'favorite': r.favorite,
            'hidden': r.hidden,
            'ingredients': r.ingredients.map((ing) => ing.toJson()).toList(),
            'instructions': r.instructions,
          },
      ],
    });
  }

  Future<void> clearInventory() async {
    await IngredientDatabase.instance.clearAll();
    ingredients = [];
    notifyListeners();
  }

  Future<void> clearShoppingList() async {
    await ShoppingListDatabase.instance.clearAll();
    _savedShoppingRows = [];
    notifyListeners();
  }

  Future<void> resetPreferences() async {
    await SettingsDatabase.instance.clearAll();
    darkMode = false;
    dietTags = {};
    avoidIngredients = [];
    expirationReminders = false;
    expirationWarningDays = 7;
    useMetric = false;
    defaultStartupTab = 0;
    defaultStorageArea = StorageArea.pantry;
    pageAccents = {};
    notifyListeners();
  }

  void toggleDarkMode() {
    darkMode = !darkMode;
    _save('darkMode', darkMode.toString());
    notifyListeners();
  }

  Future<void> load() async {
    final ingredientRows = await IngredientDatabase.instance.getIngredients();
    final recipeRows = await RecipeDatabase.instance.getRecipes();
    ingredients = ingredientRows.map(Ingredient.fromMap).toList();
    recipes = recipeRows.map(Recipe.fromMap).toList();
    _savedShoppingRows = await ShoppingListDatabase.instance.getItems();
    if (!_settingsLoaded) {
      await _loadSettings();
      _settingsLoaded = true;
    }
    notifyListeners();
  }

  Future<void> _loadSettings() async {
    try {
      final s = await SettingsDatabase.instance.getAll();
      defaultStartupTab = int.tryParse(s['defaultStartupTab'] ?? '') ?? 0;
      defaultStorageArea = storageAreaFrom(s['defaultStorageArea'] ?? 'pantry');
      expirationWarningDays = int.tryParse(s['expirationWarningDays'] ?? '') ?? 7;
      darkMode = s['darkMode'] == 'true';
      expirationReminders = s['expirationReminders'] == 'true';
      useMetric = s['useMetric'] == 'true';
      stylizedMenu = s['stylizedMenu'] == 'true';
      signedIn = s['signedIn'] == 'true';
      accountName = s['accountName'] ?? accountName;
      accountEmail = s['accountEmail'] ?? accountEmail;
      _accountPassword = s['accountPassword'] ?? _accountPassword;
      if (s['dietTags'] != null) {
        dietTags = (jsonDecode(s['dietTags']!) as List).cast<String>().toSet();
      }
      if (s['avoidIngredients'] != null) {
        avoidIngredients = (jsonDecode(s['avoidIngredients']!) as List).cast<String>();
      }
      if (s['pageAccents'] != null) {
        pageAccents = (jsonDecode(s['pageAccents']!) as Map<String, dynamic>)
            .map((page, value) => MapEntry(page, Color(value as int)));
      }
    } catch (e) {
      debugPrint('Could not load settings: $e');
    }
  }

  void _save(String key, String value) {
    SettingsDatabase.instance.set(key, value);
  }


  void setDietTag(String tag, bool enabled) {
    enabled ? dietTags.add(tag) : dietTags.remove(tag);
    _save('dietTags', jsonEncode(dietTags.toList()));
    notifyListeners();
  }

  void addAvoidIngredient(String name) {
    final trimmed = name.trim().toLowerCase();
    if (trimmed.isEmpty || avoidIngredients.contains(trimmed)) return;
    avoidIngredients.add(trimmed);
    _save('avoidIngredients', jsonEncode(avoidIngredients));
    notifyListeners();
  }

  void removeAvoidIngredient(String name) {
    avoidIngredients.remove(name);
    _save('avoidIngredients', jsonEncode(avoidIngredients));
    notifyListeners();
  }

  void setExpirationReminders(bool enabled) {
    expirationReminders = enabled;
    _save('expirationReminders', enabled.toString());
    notifyListeners();
  }

  void setUseMetric(bool metric) {
    useMetric = metric;
    _save('useMetric', metric.toString());
    notifyListeners();
  }

  void setStylizedMenu(bool enabled) {
    stylizedMenu = enabled;
    _save('stylizedMenu', enabled.toString());
    notifyListeners();
  }

  String displayQuantity(String quantity) {
    final match = RegExp(
      r'^\s*(\d+(?:\.\d+)?)\s*(fl oz|kg|g|ml|l|oz|lbs|lb|cups|cup)\b(.*)$',
      caseSensitive: false,
    ).firstMatch(quantity);
    if (match == null) return quantity;

    final value = double.parse(match.group(1)!);
    final unit = match.group(2)!.toLowerCase();
    final rest = match.group(3)!;

    final (double, String)? converted = useMetric
        ? switch (unit) {
            'oz' => (value * 28.35, 'g'),
            'lb' || 'lbs' => (value * 453.6, 'g'),
            'cup' || 'cups' => (value * 240, 'ml'),
            'fl oz' => (value * 29.57, 'ml'),
            _ => null,
          }
        : switch (unit) {
            'g' => value >= 454 ? (value / 453.6, 'lb') : (value / 28.35, 'oz'),
            'kg' => (value * 2.205, 'lb'),
            'ml' => value >= 60 ? (value / 240, 'cups') : (value / 29.57, 'fl oz'),
            'l' => (value * 4.227, 'cups'),
            _ => null,
          };
    if (converted == null) return quantity;

    final (amount, newUnit) = converted;
    final text = amount >= 10
        ? amount.round().toString()
        : amount.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    return '$text $newUnit$rest';
  }

  void resetPageAccents() {
    pageAccents = {};
    SettingsDatabase.instance.remove('pageAccents');
    notifyListeners();
  }

  void setPageAccent(String page, Color? color) {
    if (color == null) {
      pageAccents.remove(page);
    } else {
      pageAccents[page] = color;
    }
    _save('pageAccents', jsonEncode(pageAccents.map((k, v) => MapEntry(k, v.toARGB32()))));
    notifyListeners();
  }

  String? autoHideReason(Recipe r) {
    if (dietTags.isNotEmpty) {
      final tags = r.dietRestriction
          .toLowerCase()
          .split(',')
          .map((s) => s.trim())
          .toSet();
      if (tags.contains('vegan')) tags.addAll({'vegetarian', 'dairy-free'});
      final unmet = dietTags.where((t) => !tags.contains(t.toLowerCase())).toList();
      if (unmet.isNotEmpty) return 'Not ${unmet.join(', ').toLowerCase()}';
    }
    for (final avoid in avoidIngredients) {
      if (r.ingredients.any((i) => i.name.toLowerCase().contains(avoid))) {
        return 'Contains $avoid';
      }
    }
    return null;
  }

  bool isHidden(Recipe r) => r.hidden || autoHideReason(r) != null;

  List<(Ingredient, int)> expiringSoon({int days = 7}) {
    final today = DateUtils.dateOnly(DateTime.now());
    final result = <(Ingredient, int)>[];
    for (final item in ingredients) {
      final date = DateTime.tryParse(item.expiration);
      if (date == null) continue;
      final daysLeft = DateUtils.dateOnly(date).difference(today).inDays;
      if (daysLeft <= days) result.add((item, daysLeft));
    }
    result.sort((a, b) => a.$2.compareTo(b.$2));
    return result;
  }


  bool signIn(String email, String password) {
    if (email.trim().toLowerCase() != accountEmail.toLowerCase() ||
        password != _accountPassword) {
      return false;
    }
    signedIn = true;
    _save('signedIn', 'true');
    notifyListeners();
    return true;
  }

  void signOut() {
    signedIn = false;
    _save('signedIn', 'false');
    notifyListeners();
  }

  void updateProfile({required String name, required String email}) {
    if (name.trim().isNotEmpty) accountName = name.trim();
    if (email.trim().isNotEmpty) accountEmail = email.trim();
    _save('accountName', accountName);
    _save('accountEmail', accountEmail);
    notifyListeners();
  }

  bool changePassword(String current, String next) {
    if (current != _accountPassword || next.length < 6) return false;
    _accountPassword = next;
    _save('accountPassword', next);
    return true;
  }

  Future<void> addIngredient(Ingredient item) async {
    await IngredientDatabase.instance.insertItem(
      item.name,
      area: item.area.name,
      quantity: item.quantity,
      expiration: item.expiration,
    );
    await load();
  }

  Future<void> removeIngredient(Ingredient item) async {
    if (item.id != null) await IngredientDatabase.instance.deleteItem(item.id!);
    ingredients.remove(item);
    notifyListeners();
  }

  Future<void> addRecipe(Recipe r) async {
    await RecipeDatabase.instance.insertItem(
      r.name, r.type, r.meal.label, r.instructions,
      ingredients: jsonEncode(r.ingredients.map((i) => i.toJson()).toList()),
      servingSize: r.servingSize ?? 1,
      dietRestriction: r.dietRestriction,
      duration: r.duration,
      calories: r.calories,
      protein: r.protein,
      carbs: r.carbs,
      fat: r.fat,
      difficulty: r.difficulty.label,
      image: r.image,
    );
    await load();
  }

  List<ShoppingItem> get shoppingList {
    final seen = <String>{};
    final items = <ShoppingItem>[];

    for (final row in _savedShoppingRows) {
      final name = (row['name'] as String).trim().toLowerCase();
      if (row['dismissed'] != 1 && row['isCustom'] == 1 && seen.add(name)) {
        items.add(ShoppingItem(name: name, isCustom: true));
      }
    }
    return items;
  }

  List<ShoppingItem> get shoppingSuggestions {
    final skip = <String>{};
    for (final row in _savedShoppingRows) {
      final name = (row['name'] as String).trim().toLowerCase();
      if (row['dismissed'] == 1 || row['isCustom'] == 1) skip.add(name);
    }

    final items = <ShoppingItem>[];
    for (final match in recommendations()) {
      for (final missingIng in match.missing) {
        final normalized = missingIng.trim().toLowerCase();
        if (normalized.isNotEmpty && skip.add(normalized)) {
          items.add(ShoppingItem(name: normalized, isCustom: false));
        }
      }
    }
    return items;
  }

  Future<void> addAllShoppingSuggestions() async {
    await addMissingIngredientsToShoppingList([
      for (final item in shoppingSuggestions) item.name,
    ]);
  }

  Future<void> addCustomShoppingItem(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await ShoppingListDatabase.instance.upsertItem(
      trimmed,
      isCustom: true,
      dismissed: false,
    );
    _savedShoppingRows = await ShoppingListDatabase.instance.getItems();
    notifyListeners();
  }

  Future<void> dismissShoppingItem(String name) async {
    await ShoppingListDatabase.instance.upsertItem(
      name,
      isCustom: false,
      dismissed: true,
    );
    _savedShoppingRows = await ShoppingListDatabase.instance.getItems();
    notifyListeners();
  }

  Future<void> resetDismissedShoppingItems() async {
    await ShoppingListDatabase.instance.clearDismissed();
    _savedShoppingRows = await ShoppingListDatabase.instance.getItems();
    notifyListeners();
  }

  Future<void> toggleFavorite(Recipe r) async {
    if (r.id == null) return;
    await RecipeDatabase.instance.setFavorite(r.id!, !r.favorite);
    await load();
  }

  Future<void> toggleHidden(Recipe r) async {
    if (r.id == null) return;
    await RecipeDatabase.instance.setHidden(r.id!, !r.hidden);
    await load();
  }

  Future<void> recordOpen(Recipe r) async {
    if (r.id == null) return;
    await RecipeDatabase.instance.incrementClicks(r.id!);
    await load();
  }

  List<Ingredient> inArea(StorageArea area) =>
      ingredients.where((i) => i.area == area).toList();

  List<RecipeMatch> matches({Set<MealType> meals = const {}}) {
    final results = <RecipeMatch>[];

    for (final r in recipes) {
      if (meals.isNotEmpty &&
          !meals.any((m) => m == r.meal || m.name == r.type.toLowerCase())) {
        continue;
      }

      final have = <String>[];
      final missing = <String>[];

      for (final ing in r.ingredients) {
        final reqName = ing.name.trim().toLowerCase();

        // Find all matching items in inventory (in case an ingredient is split across fridge/pantry/freezer)
        final matchingItems = ingredients.where(
          (item) => item.name.isNotEmpty && reqName.contains(item.name),
        );

        bool hasEnough = false;

        if (matchingItems.isNotEmpty) {
          final double? requiredQty = double.tryParse(
            RegExp(r'\d+\.?\d*').stringMatch(ing.quantity) ?? '',
          );

          if (requiredQty == null || requiredQty <= 0) {
            // Recipe specifies no numeric amount (e.g., "salt" or "") -> owning it is enough
            hasEnough = true;
          } else {
            // Sum available quantities across matching inventory entries
            double ownedQty = 0.0;
            bool hasUnquantifiedStock = false;

            for (final item in matchingItems) {
              final double? parsed = double.tryParse(
                RegExp(r'\d+\.?\d*').stringMatch(item.quantity) ?? '',
              );
              if (parsed != null) {
                ownedQty += parsed;
              } else {
                // Inventory item exists without a numeric quantity
                hasUnquantifiedStock = true;
              }
            }

            hasEnough = ownedQty >= requiredQty || hasUnquantifiedStock;
          }
        }

        (hasEnough ? have : missing).add(ing.name);
      }
      results.add(RecipeMatch(r, have, missing));
    }

    results.sort((a, b) {
      final byHave = b.have.length.compareTo(a.have.length);
      if (byHave != 0) return byHave;
      return a.missing.length.compareTo(b.missing.length);
    });
    return results;
  }

  double recommendationScore(RecipeMatch m, MealType slot) {
    final r = m.recipe;
    final total = r.ingredients.length;
    final fitsNow = r.meal == slot || r.type.toLowerCase() == slot.name;
    return (fitsNow ? 3.0 : 0.0) +
        (total == 0 ? 0.0 : m.have.length / total * 3) +
        math.log(1 + r.clicks) * 0.8 +
        math.log(1 + r.timesMade) * 1.5 +
        (r.favorite ? 1.5 : 0.0);
  }

  List<RecipeMatch> recommendations({DateTime? now, int limit = 8}) {
    final slot = mealForHour((now ?? DateTime.now()).hour);
    final scored = matches()
        .where((m) => !isHidden(m.recipe))
        .map((m) => (m, recommendationScore(m, slot)))
        .toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(limit).map((e) => e.$1).toList();
  }

  Future<void> markRecipeAsMade(Recipe recipe) async {
    if (recipe.id != null) {
      await RecipeDatabase.instance.incrementTimesMade(recipe.id!);
    }
    // Fetch current inventory items from the database
    final inventoryRows = await IngredientDatabase.instance.getIngredients();

    for (final recipeIng in recipe.ingredients) {
      // Find matching item in inventory by name (case-insensitive)
      final match = inventoryRows.firstWhere(
        (item) => item['name'].toString().toLowerCase() == recipeIng.name.toLowerCase(),
        orElse: () => {},
      );

      if (match.isNotEmpty) {
        final int itemId = match['id'];
        final String currentQtyStr = match['quantity'] ?? '';
        
        // Extract numbers from strings (e.g., "500 g" -> 500.0, "2 cups" -> 2.0)
        final double? invNum = double.tryParse(RegExp(r'\d+\.?\d*').stringMatch(currentQtyStr) ?? '');
        final double? recipeNum = double.tryParse(RegExp(r'\d+\.?\d*').stringMatch(recipeIng.quantity) ?? '');

        if (invNum != null && recipeNum != null) {
          final double newQty = invNum - recipeNum;
          if (newQty <= 0) {
            // If inventory hits 0 or below, remove the item completely
            await IngredientDatabase.instance.deleteItem(itemId);
          } else {
            // Otherwise, preserve the unit suffix (e.g. "cups" or "g") if it existed
            final String unitSuffix = currentQtyStr.replaceAll(RegExp(r'[\d.]+'), '').trim();
            final updatedQtyText = unitSuffix.isNotEmpty ? '$newQty $unitSuffix' : '$newQty';
            
            // Update the quantity in the database
            await IngredientDatabase.instance.updateItemQuantity(itemId, updatedQtyText);
          }
        }
      }
    }
    
    // Refresh your local inventory list so the UI reflects the subtraction
    await load();
  }

  Future<void> updateIngredientQuantity(Ingredient item, String newQuantity) async {
    if (item.id == null) return;

    await IngredientDatabase.instance.updateItemQuantity(item.id!, newQuantity);

    final index = ingredients.indexWhere((i) => i.id == item.id);
    if (index != -1) {
      ingredients[index] = Ingredient(
        id: item.id,
        name: item.name,
        quantity: newQuantity,
        expiration: item.expiration,
        area: item.area,
      );
      notifyListeners();
    }
  }

  List<String> usesUp(Recipe recipe) {
    final usedUp = <String>{};
    for (final ing in recipe.ingredients) {
      final needed = _Amount.parse(ing.quantity);
      if (needed == null) continue;

      final reqName = ing.name.trim().toLowerCase();
      final matching = ingredients
          .where((item) => item.name.isNotEmpty && reqName.contains(item.name))
          .toList();
      if (matching.isEmpty) continue;

      var onHand = 0.0;
      var comparable = true;
      for (final item in matching) {
        final amount = _Amount.parse(item.quantity);
        if (amount == null || amount.kind != needed.kind) {
          comparable = false;
          break;
        }
        onHand += amount.value;
      }

      if (comparable && onHand > 0 && needed.value >= onHand) {
        usedUp.addAll(matching.map((item) => item.name));
      }
    }
    return usedUp.toList();
  }

  Future<void> addMissingIngredientsToShoppingList(List<String> names) async {
    for (final name in names) {
      final trimmed = name.trim();
      if (trimmed.isEmpty) continue;
      await ShoppingListDatabase.instance.upsertItem(
        trimmed,
        isCustom: true,
        dismissed: false,
      );
    }
    _savedShoppingRows = await ShoppingListDatabase.instance.getItems();
    notifyListeners();
  }

  Future<void> updateRecipe(Recipe r) async {
    if (r.id == null) return;
    await RecipeDatabase.instance.updateRecipe(
      r.id!,
      name: r.name,
      type: r.type,
      meal: r.meal.label,
      instructions: r.instructions,
      ingredients: jsonEncode(r.ingredients.map((i) => i.toJson()).toList()),
      servingSize: r.servingSize ?? 1,
      dietRestriction: r.dietRestriction,
      duration: r.duration?.toDouble(),
      calories: r.calories,
      protein: r.protein,
      carbs: r.carbs,
      fat: r.fat,
      difficulty: r.difficulty.label,
      image: r.image,
    );
    await load();
  }

  Future<void> deleteRecipe(Recipe r) async {
    if (r.id == null) return;
    await RecipeDatabase.instance.deleteRecipe(r.id!);
    await load();
  }
}

enum _AmountKind { count, mass, volume }

class _Amount {
  final double value;
  final _AmountKind kind;
  const _Amount(this.value, this.kind);

  static const _units = {
    'g': (1.0, _AmountKind.mass),
    'gram': (1.0, _AmountKind.mass),
    'grams': (1.0, _AmountKind.mass),
    'kg': (1000.0, _AmountKind.mass),
    'oz': (28.35, _AmountKind.mass),
    'lb': (453.6, _AmountKind.mass),
    'lbs': (453.6, _AmountKind.mass),
    'ml': (1.0, _AmountKind.volume),
    'l': (1000.0, _AmountKind.volume),
    'tsp': (5.0, _AmountKind.volume),
    'tbsp': (15.0, _AmountKind.volume),
    'cup': (240.0, _AmountKind.volume),
    'cups': (240.0, _AmountKind.volume),
  };

  static _Amount? parse(String text) {
    final match = RegExp(r'^\s*(\d+(?:\.\d+)?)\s*([a-zA-Z]*)').firstMatch(text);
    if (match == null) return null;
    final number = double.parse(match.group(1)!);
    final unit = match.group(2)!.toLowerCase();
    if (unit.isEmpty) return _Amount(number, _AmountKind.count);
    final known = _units[unit];
    if (known == null) return null;
    return _Amount(number * known.$1, known.$2);
  }
}