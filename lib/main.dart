import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;


class TodoItem {
  final int? id;
  final String title;
  final bool isDone;
  final DateTime createdAt;

  TodoItem({
    this.id,
    required this.title,
    this.isDone = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  TodoItem copyWith({
    int? id,
    String? title,
    bool? isDone,
    DateTime? createdAt,
  }) {
    return TodoItem(
      id: id ?? this.id,
      title: title ?? this.title,
      isDone: isDone ?? this.isDone,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'isDone': isDone ? 1 : 0,
        'createdAt': createdAt.millisecondsSinceEpoch,
      };

  static TodoItem fromMap(Map<String, dynamic> m) => TodoItem(
        id: m['id'] as int,
        title: m['title'] as String,
        isDone: (m['isDone'] as int) == 1,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(m['createdAt'] as int),
      );
}


class TodoDb {
  static final TodoDb _instance = TodoDb._();
  TodoDb._();
  factory TodoDb() => _instance;

  Database? _db;

  Future<void> open() async {
    if (_db != null) return;

    try {
      final dbPath = await getDatabasesPath();
      final path = p.join(dbPath, 'solo4_todos.db');
      _db = await openDatabase(
        path,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE todos (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              isDone INTEGER NOT NULL DEFAULT 0,
              createdAt INTEGER NOT NULL
            )
          ''');
        },
      );
    } on DatabaseException {
      final dbPath = await getDatabasesPath();
      final path = p.join(dbPath, 'solo4_todos.db');
      await deleteDatabase(path);
      _db = await openDatabase(
        path,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE todos (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              isDone INTEGER NOT NULL DEFAULT 0,
              createdAt INTEGER NOT NULL
            )
          ''');
        },
      );
    }
  }

  Future<List<TodoItem>> all({bool sortAscending = true}) async {
    final db = _db!;
    final order =
        sortAscending ? 'createdAt ASC' : 'createdAt DESC';
    final rows = await db.query('todos', orderBy: order);
    return rows.map(TodoItem.fromMap).toList();
  }

  Future<TodoItem> insert(TodoItem item) async {
    final db = _db!;
    final id = await db.insert('todos', item.toMap()
      ..remove('id'));
    return item.copyWith(id: id);
  }

  Future<void> update(TodoItem item) async {
    final db = _db!;
    await db.update(
      'todos',
      item.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<void> delete(int id) async {
    final db = _db!;
    await db.delete('todos', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clear() async {
    final db = _db!;
    await db.delete('todos');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await TodoDb().open();
  runApp(const Solo4App());
}

class Solo4App extends StatelessWidget {
  const Solo4App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Solo 4 — Local Persistence',
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
      ),
      home: const TodoHomePage(),
    );
  }
}

class TodoHomePage extends StatefulWidget {
  const TodoHomePage({super.key});

  @override
  State<TodoHomePage> createState() => _TodoHomePageState();
}

class _TodoHomePageState extends State<TodoHomePage> {
  final _db = TodoDb();
  final _controller = TextEditingController();

  List<TodoItem> _items = [];
  bool _loading = true;
  bool _sortAscending = false; // newest first by default

  static const _prefSeeded = 'seeded';
  static const _prefSortAsc = 'sortAscending';

  @override
  void initState() {
    super.initState();
    _initLoad();
  }

  Future<void> _initLoad() async {
    final prefs = await SharedPreferences.getInstance();

    final seeded = prefs.getBool(_prefSeeded) ?? false;
    _sortAscending = prefs.getBool(_prefSortAsc) ?? false;

    if (!seeded) {
      final examples = [
        'Buy strings for guitar',
        'Email Pastor about Sunday set',
        'Pick up groceries',
        'Finish Solo App 4',
      ];
      for (final t in examples) {
        await _db.insert(TodoItem(title: t));
      }
      await prefs.setBool(_prefSeeded, true);
    }

    await _refresh();
    setState(() => _loading = false);
  }

  Future<void> _refresh() async {
    final items = await _db.all(sortAscending: _sortAscending);
    setState(() => _items = items);
  }

  Future<void> _addItem(String title) async {
    if (title.trim().isEmpty) {
      _showSnack('Please enter a title');
      return;
    }
    await _db.insert(TodoItem(title: title.trim()));
    _controller.clear();
    await _refresh();
    _showSnack('Saved locally');
  }

  Future<void> _toggleDone(TodoItem item) async {
    await _db.update(item.copyWith(isDone: !item.isDone));
    await _refresh();
  }

  Future<void> _deleteItem(TodoItem item) async {
    if (item.id != null) {
      await _db.delete(item.id!);
      await _refresh();
      _showSnack('Deleted');
    }
  }

  Future<void> _clearAll() async {
    await _db.clear();
    await _refresh();
    _showSnack('Cleared all items');
  }

  Future<void> _toggleSort() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _sortAscending = !_sortAscending);
    await prefs.setBool(_prefSortAsc, _sortAscending);
    await _refresh();
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = 'Solo 4 — Local Persistence';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: _sortAscending
                ? 'Oldest first'
                : 'Newest first',
            onPressed: _toggleSort,
            icon: Icon(
              _sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
            ),
          ),
          IconButton(
            tooltip: 'Clear all',
            onPressed: _items.isEmpty ? null : _clearAll,
            icon: const Icon(Icons.delete_sweep),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? _EmptyState(onAddTap: () {
                  _showAddSheet(context);
                })
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                    itemBuilder: (context, i) {
                      final item = _items[i];
                      return Dismissible(
                        key: ValueKey(item.id ?? '${item.title}-$i'),
                        direction: DismissDirection.endToStart,
                        onDismissed: (_) => _deleteItem(item),
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: const Icon(Icons.delete),
                        ),
                        child: ListTile(
                          title: Text(
                            item.title,
                            style: TextStyle(
                              decoration: item.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: Text(
                            'Saved: ${item.createdAt.toLocal()}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          leading: Checkbox(
                            value: item.isDone,
                            onChanged: (_) => _toggleDone(item),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _deleteItem(item),
                          ),
                          onTap: () => _toggleDone(item),
                        ),
                      );
                    },
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemCount: _items.length,
                  ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSheet(context),
        label: const Text('Add'),
        icon: const Icon(Icons.add),
      ),
    );
  }

  void _showAddSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 12,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('New Item', style: TextStyle(fontSize: 16)),
              const SizedBox(height: 12),
              TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: _addItem,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _addItem(_controller.text);
                      },
                      icon: const Icon(Icons.save),
                      label: const Text('Save'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        _controller.clear();
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.close),
                      label: const Text('Cancel'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}


class _EmptyState extends StatelessWidget {
  final VoidCallback onAddTap;
  const _EmptyState({required this.onAddTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined, size: 64),
            const SizedBox(height: 12),
            const Text(
              'No items yet',
              style: TextStyle(fontSize: 18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            const Text(
              'Add a few to test persistence across app restarts.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAddTap,
              child: const Text('Add your first item'),
            ),
          ],
        ),
      ),
    );
  }
}