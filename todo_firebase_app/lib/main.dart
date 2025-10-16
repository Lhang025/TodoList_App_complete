import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _isDarkMode = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'My To-Do',
      debugShowCheckedModeBanner: false,
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      darkTheme: ThemeData.dark(useMaterial3: true),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.purple),
        useMaterial3: true,
      ),
      home: TodoListScreen(
        onToggleTheme: () => setState(() => _isDarkMode = !_isDarkMode),
        isDarkMode: _isDarkMode,
      ),
    );
  }
}

class TodoListScreen extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final bool isDarkMode;

  const TodoListScreen({
    super.key,
    required this.onToggleTheme,
    required this.isDarkMode,
  });

  @override
  State<TodoListScreen> createState() => _TodoListScreenState();
}

class _TodoListScreenState extends State<TodoListScreen> {
  final TextEditingController _taskController = TextEditingController();
  final CollectionReference _todos =
  FirebaseFirestore.instance.collection('todos');
  String _selectedCategory = 'All';
  final List<String> _categories = ['All', 'Work', 'School', 'Personal'];

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  Future<void> _addTask() async {
    final text = _taskController.text.trim();
    if (text.isEmpty) return;

    await _todos.add({
      'task': text,
      'category':
      _selectedCategory == 'All' ? 'Uncategorized' : _selectedCategory,
      'completed': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    _taskController.clear();
    _showSnack('✅ Task added successfully!');
  }

  Future<void> _toggleCompletion(String id, bool done) async {
    await _todos.doc(id).update({'completed': !done});
  }

  Future<void> _editTask(String id, String currentTask) async {
    final controller = TextEditingController(text: currentTask);
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Edit Task',
          style: TextStyle(color: Colors.purple, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'Update your task...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
            onPressed: () async {
              if (controller.text.trim().isNotEmpty) {
                await _todos.doc(id).update({'task': controller.text.trim()});
              }
              Navigator.pop(context);
              _showSnack('✏️ Task updated!');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteTask(String id) async {
    await _todos.doc(id).delete();
    _showSnack('🗑️ Task deleted.');
  }

  void _showSnack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.deepPurple,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Stream<QuerySnapshot> _taskStream() {
    if (_selectedCategory == 'All') {
      return _todos.orderBy('createdAt', descending: true).snapshots();
    } else {
      return _todos
          .where('category', isEqualTo: _selectedCategory)
          .orderBy('createdAt', descending: true)
          .snapshots();
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeIcon = widget.isDarkMode ? Icons.light_mode : Icons.dark_mode;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My To-Do',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.deepPurple, Colors.purpleAccent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(themeIcon),
            onPressed: widget.onToggleTheme,
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF3E5F5), Color(0xFFEDE7F6)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildGreeting(),
            const SizedBox(height: 10),
            _buildCategorySelector(),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _taskStream(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Center(child: Text('Something went wrong.'));
                  }
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final docs = snapshot.data!.docs;
                  if (docs.isEmpty) {
                    return const Center(
                      child: Text(
                        'No tasks found.',
                        style: TextStyle(fontSize: 16),
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data() as Map<String, dynamic>;
                      final task = data['task'] ?? '';
                      final done = data['completed'] ?? false;
                      final category = data['category'] ?? 'Uncategorized';
                      final createdAt = data['createdAt'] as Timestamp?;
                      final time = createdAt != null
                          ? DateFormat('MMM d, yyyy • h:mm a')
                          .format(createdAt.toDate())
                          : 'Unknown time';

                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        elevation: 3,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        child: ListTile(
                          leading: Checkbox(
                            activeColor: Colors.purple,
                            value: done,
                            onChanged: (_) => _toggleCompletion(doc.id, done),
                          ),
                          title: Text(
                            task,
                            style: TextStyle(
                              decoration:
                              done ? TextDecoration.lineThrough : null,
                              color: done ? Colors.grey : Colors.black87,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          subtitle: Text('$category • $time'),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit,
                                    color: Colors.deepPurple),
                                onPressed: () => _editTask(doc.id, task),
                              ),
                              IconButton(
                                icon:
                                const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _deleteTask(doc.id),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildAddTaskBar(),
    );
  }

  // ✅ Simplified greeting without "YangYang"
  Widget _buildGreeting() {
    final hour = DateTime.now().hour;
    final greeting = (hour < 12)
        ? 'Good morning ☀️'
        : (hour < 18)
        ? 'Good afternoon 🌤️'
        : 'Good evening 🌙';

    return Card(
      color: Colors.purple[50],
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Text(
          greeting,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildCategorySelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: DropdownButtonFormField<String>(
        value: _selectedCategory,
        items: _categories
            .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
            .toList(),
        decoration: const InputDecoration(
          labelText: 'Filter by category',
          border: OutlineInputBorder(),
        ),
        onChanged: (value) {
          if (value != null) setState(() => _selectedCategory = value);
        },
      ),
    );
  }

  Widget _buildAddTaskBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _taskController,
              decoration: const InputDecoration(
                hintText: 'Add a new task...',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          FloatingActionButton(
            backgroundColor: Colors.purple,
            onPressed: _addTask,
            child: const Icon(Icons.add, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
