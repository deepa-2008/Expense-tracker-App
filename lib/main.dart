import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

// ---------------- DATA MODEL ----------------
class Expense {
  final int? id;
  final String title;
  final double amount;
  final String category;
  final DateTime date;

  Expense({
    this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.date,
  });

  Map<String, Object?> toMap() {
    return {
      'title': title,
      'amount': amount,
      'category': category,
      'date': date.toIso8601String(),
    };
  }

  static Expense fromMap(Map<String, Object?> m) {
    return Expense(
      id: m['id'] as int,
      title: m['title'] as String,
      amount: (m['amount'] as num).toDouble(),
      category: m['category'] as String,
      date: DateTime.parse(m['date'] as String),
    );
  }
}

// ---------------- LOCAL DATABASE ----------------
class DBHelper {
  static Database? _db;

  static Future<Database> getDb() async {
    if (_db != null) return _db!;
    final dbPath = p.join(await getDatabasesPath(), 'expenses.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE expenses('
              'id INTEGER PRIMARY KEY AUTOINCREMENT, '
              'title TEXT, '
              'amount REAL, '
              'category TEXT, '
              'date TEXT)',
        );
      },
    );
    return _db!;
  }

  static Future<void> insertExpense(Expense e) async {
    final db = await getDb();
    await db.insert('expenses', e.toMap());
  }

  static Future<void> deleteExpense(int id) async {
    final db = await getDb();
    await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Expense>> getExpenses() async {
    final db = await getDb();
    final rows = await db.query('expenses', orderBy: 'date DESC');
    return rows.map((r) => Expense.fromMap(r)).toList();
  }
}

// ---------------- APP ----------------
const List<String> kCategories = [
  'Food',
  'Travel',
  'Shopping',
  'Bills',
  'Health',
  'Other',
];

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Expense Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
List<Expense> _allExpenses = [];
String _categoryFilter = 'All';
DateTimeRange? _dateRange;

@override
void initState() {
super.initState();
_loadExpenses();
}

Future<void> _loadExpenses() async {
final data = await DBHelper.getExpenses();
if (!mounted) return;
setState(() {
_allExpenses = data;
});
}

// Expenses after applying category and date filters
List<Expense> get _filteredExpenses {
return _allExpenses.where((e) {
final categoryOk =
_categoryFilter == 'All' || e.category == _categoryFilter;

var dateOk = true;
if (_dateRange != null) {
final start = _dateRange!.start;
final end = _dateRange!.end.add(const Duration(days: 1));
dateOk = !e.date.isBefore(start) && e.date.isBefore(end);
}
return categoryOk && dateOk;
}).toList();
}

// Total of the filtered expenses
double get _totalAmount {
double sum = 0;
for (final e in _filteredExpenses) {
sum += e.amount;
}
return sum;
}

Future<void> _pickDateRange() async {
final picked = await showDateRangePicker(
context: context,
firstDate: DateTime(2020),
lastDate: DateTime(2100),
initialDateRange: _dateRange,
);
if (picked != null) {
setState(() {
_dateRange = picked;
});
}
}

void _clearFilters() {
setState(() {
_categoryFilter = 'All';
_dateRange = null;
});
}

void _openAddSheet() {
final titleController = TextEditingController();
final amountController = TextEditingController();
final formKey = GlobalKey<FormState>();
String selectedCategory = kCategories.first;
DateTime selectedDate = DateTime.now();

showModalBottomSheet<void>(
context: context,
isScrollControlled: true,
builder: (sheetContext) {
return Padding(
padding: EdgeInsets.only(
left: 16,
right: 16,
top: 16,
bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
),
child: StatefulBuilder(
builder: (context, setSheetState) {
return Form(
key: formKey,
child: Column(
mainAxisSize: MainAxisSize.min,
children: [
const Text(
'Add Expense',
style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
),
const SizedBox(height: 12),
TextFormField(
controller: titleController,
decoration: const InputDecoration(
labelText: 'Title',
border: OutlineInputBorder(),
),
validator: (value) {
if (value == null || value.trim().isEmpty) {
return 'Enter a title';
}
return null;
},
),
const SizedBox(height: 12),
TextFormField(
controller: amountController,
keyboardType:
const TextInputType.numberWithOptions(decimal: true),
decoration: const InputDecoration(
labelText: 'Amount (Rs.)',
border: OutlineInputBorder(),
),
validator: (value) {
final number = double.tryParse(value ?? '');
if (number == null || number <= 0) {
return 'Enter a valid amount';
}
return null;
},
),
const SizedBox(height: 12),
DropdownButtonFormField<String>(
initialValue: selectedCategory,
decoration: const InputDecoration(
labelText: 'Category',
border: OutlineInputBorder(),
),
items: kCategories
.map((c) => DropdownMenuItem<String>(
value: c,
child: Text(c),
))
.toList(),
onChanged: (value) {
if (value != null) {
setSheetState(() {
selectedCategory = value;
});
}
},
),
const SizedBox(height: 12),
Row(
children: [
Expanded(
child: Text(
'Date: ${DateFormat('dd/MM/yyyy').format(selectedDate)}',
),
),
TextButton.icon(
icon: const Icon(Icons.calendar_today),
label: const Text('Pick date'),
onPressed: () async {
final d = await showDatePicker(
context: context,
initialDate: selectedDate,
firstDate: DateTime(2020),
lastDate: DateTime(2100),
);
if (d != null) {
setSheetState(() {
selectedDate = d;
});
}
},
),
],
),
const SizedBox(height: 8),
SizedBox(
width: double.infinity,
child: FilledButton(
onPressed: () async {
if (!formKey.currentState!.validate()) return;
final expense = Expense(
title: titleController.text.trim(),
amount: double.parse(amountController.text),
category: selectedCategory,
date: DateTime(
selectedDate.year,
selectedDate.month,
selectedDate.day,
),
);
await DBHelper.insertExpense(expense);
if (sheetContext.mounted) {
Navigator.pop(sheetContext);
}
_loadExpenses();
},
child: const Text('Save'),
),
),
],
),
);
},
),
);
},
);
}

@override
Widget build(BuildContext context) {
final expenses = _filteredExpenses;
final dateFormat = DateFormat('dd/MM/yyyy');
final scheme = Theme.of(context).colorScheme;
final filtersActive = _categoryFilter != 'All' || _dateRange != null;

return Scaffold(
appBar: AppBar(
title: const Text('Expense Tracker'),
backgroundColor: scheme.primaryContainer,
),
floatingActionButton: FloatingActionButton(
onPressed: _openAddSheet,
child: const Icon(Icons.add),
),
body: Column(
children: [
// ----- Total card -----
Card(
margin: const EdgeInsets.all(12),
color: scheme.primary,
child: Padding(
padding: const EdgeInsets.all(16),
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Text(
'Total',
style: TextStyle(color: scheme.onPrimary, fontSize: 18),
),
Text(
'Rs. ${_totalAmount.toStringAsFixed(2)}',
style: TextStyle(
color: scheme.onPrimary,
fontSize: 24,
fontWeight: FontWeight.bold,
),
),
],
),
),
),

// ----- Filters -----
Padding(
padding: const EdgeInsets.symmetric(horizontal: 12),
child: Row(
children: [
Expanded(
child: DropdownButtonFormField<String>(
key: ValueKey(_categoryFilter),
initialValue: _categoryFilter,
decoration: const InputDecoration(
labelText: 'Category',
border: OutlineInputBorder(),
isDense: true,
),
items: ['All', ...kCategories]
.map((c) => DropdownMenuItem<String>(
value: c,
child: Text(c),
))
.toList(),
onChanged: (value) {
if (value != null) {
setState(() {
_categoryFilter = value;
});
}
},
),
),
const SizedBox(width: 8),
OutlinedButton.icon(
onPressed: _pickDateRange,
icon: const Icon(Icons.date_range),
label: const Text('Date'),
),
if (filtersActive)
IconButton(
tooltip: 'Clear filters',
icon: const Icon(Icons.clear),
onPressed: _clearFilters,
),
],
),
),
if (_dateRange != null)
Padding(
padding: const EdgeInsets.only(top: 6),
child: Text(
'${dateFormat.format(_dateRange!.start)} - ${dateFormat.format(_dateRange!.end)}',
style: const TextStyle(fontSize: 12),
),
),

// ----- Expense list -----
Expanded(
child: expenses.isEmpty
? const Center(child: Text('No expenses found'))
: ListView.builder(
  itemCount: expenses.length,
  itemBuilder: (context, index) {
    final e = expenses[index];
    return Dismissible(
      key: ValueKey(e.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (direction) async {
        await DBHelper.deleteExpense(e.id!);
        _loadExpenses();
      },
      child: Card(
        margin: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 4,
        ),
        child: ListTile(
          leading: CircleAvatar(
            child: Text(e.category.substring(0, 1)),
          ),
          title: Text(e.title),
          subtitle: Text(
            '${e.category} - ${dateFormat.format(e.date)}',
          ),
          trailing: Text(
            'Rs. ${e.amount.toStringAsFixed(2)}',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  },
),
),
],
),
);
}
}