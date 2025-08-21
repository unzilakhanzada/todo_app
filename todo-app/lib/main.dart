// lib/main.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

void main() {
  runApp(const MyApp());
}

/// Simple in-memory Task model
class Task {
  String id;
  String title;
  String description;
  DateTime? deadline;
  bool done;

  Task({
    required this.id,
    required this.title,
    required this.description,
    this.deadline,
    this.done = false,
  });
}

/// App root: keeps logged-in token in memory (not persistent)
class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  String? _token; // auth token from reqres.in
  bool _isDark = false;
  String? _email; // show user email in UI

  void setToken(String? token, {String? email}) {
    setState(() {
      _token = token;
      _email = email;
    });
  }

  void toggleTheme() => setState(() => _isDark = !_isDark);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FlutLab To-Do (reqres.in auth)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, brightness: Brightness.light),
      darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark),
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      home: _token == null
          ? LoginScreen(
              onLoggedIn: (token, email) => setToken(token, email: email),
              toggleTheme: toggleTheme)
          : TodoHomeScreen(
              token: _token!,
              email: _email ?? '',
              onLogout: () => setToken(null),
              toggleTheme: toggleTheme,
              isDark: _isDark,
            ),
    );
  }
}

/// ----------------- LOGIN / REGISTER SCREEN -----------------
class LoginScreen extends StatefulWidget {
  final void Function(String token, String email) onLoggedIn;
  final VoidCallback toggleTheme;
  const LoginScreen(
      {super.key, required this.onLoggedIn, required this.toggleTheme});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isRegisterMode = false;
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text.trim();

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _error = 'Please enter both email and password.';
        _loading = false;
      });
      return;
    }

    try {
      final uri = Uri.parse(_isRegisterMode
          ? 'https://reqres.in/api/register'
          : 'https://reqres.in/api/login');
      final res = await http.post(uri,
          body: jsonEncode({'email': email, 'password': password}),
          headers: {'Content-Type': 'application/json'});

      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        final token = body['token'] as String?;
        if (token != null) {
          widget.onLoggedIn(token, email);
        } else {
          setState(() => _error = 'No token in response.');
        }
      } else {
        final body = jsonDecode(res.body);
        setState(() => _error = (body['error'] ?? 'Login failed').toString());
      }
    } catch (e) {
      setState(() => _error = 'Network error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final helpText = _isRegisterMode
        ? 'Register at reqres.in (demo). Use any email and password but use example credentials for success (e.g. eve.holt@reqres.in / pistol).'
        : 'Login (demo) — you can try registered credentials from reqres.in docs (e.g. eve.holt@reqres.in / cityslicka).';

    return Scaffold(
      appBar: AppBar(
        title: Text(
            _isRegisterMode ? 'Register (reqres.in)' : 'Login (reqres.in)'),
        actions: [
          IconButton(
            onPressed: widget.toggleTheme,
            icon: const Icon(Icons.brightness_6),
          )
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _emailCtrl,
                      decoration: const InputDecoration(labelText: 'Email'),
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passCtrl,
                      decoration: const InputDecoration(labelText: 'Password'),
                      obscureText: true,
                    ),
                    const SizedBox(height: 12),
                    if (_error != null)
                      Text(_error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    const SizedBox(height: 6),
                    ElevatedButton.icon(
                      onPressed: _loading ? null : _submit,
                      icon: _loading
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.login),
                      label: Text(_isRegisterMode ? 'Register' : 'Login'),
                    ),
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () => setState(
                              () => _isRegisterMode = !_isRegisterMode),
                      child: Text(_isRegisterMode
                          ? 'Have an account? Login'
                          : 'No account? Register'),
                    ),
                    const SizedBox(height: 6),
                    Text(helpText,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ----------------- TODO HOME SCREEN -----------------
class TodoHomeScreen extends StatefulWidget {
  final String token;
  final String email;
  final VoidCallback onLogout;
  final VoidCallback toggleTheme;
  final bool isDark;
  const TodoHomeScreen({
    super.key,
    required this.token,
    required this.email,
    required this.onLogout,
    required this.toggleTheme,
    required this.isDark,
  });

  @override
  State<TodoHomeScreen> createState() => _TodoHomeScreenState();
}

class _TodoHomeScreenState extends State<TodoHomeScreen>
    with TickerProviderStateMixin {
  final List<Task> _tasks = [];
  final GlobalKey<AnimatedListState> _listKey = GlobalKey();
  int _counter = 0; // id generator
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  DateTime? _pickedDeadline;
  bool _showOnlyPending = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _addTaskFromDialog() {
    _titleCtrl.clear();
    _descCtrl.clear();
    _pickedDeadline = null;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Add Task'),
          content: SingleChildScrollView(
            child: Column(
              children: [
                TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title')),
                const SizedBox(height: 8),
                TextField(
                    controller: _descCtrl,
                    decoration: const InputDecoration(labelText: 'Description'),
                    maxLines: 3),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                        child: Text(_pickedDeadline == null
                            ? 'No deadline'
                            : DateFormat.yMMMd()
                                .add_jm()
                                .format(_pickedDeadline!))),
                    IconButton(
                      icon: const Icon(Icons.calendar_month),
                      onPressed: () async {
                        final d = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.now(),
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100));
                        if (d != null) {
                          final t = await showTimePicker(
                              context: ctx, initialTime: TimeOfDay.now());
                          if (t != null) {
                            setState(() => _pickedDeadline = DateTime(
                                d.year, d.month, d.day, t.hour, t.minute));
                          } else {
                            setState(() => _pickedDeadline =
                                DateTime(d.year, d.month, d.day, 23, 59));
                          }
                        }
                      },
                    ),
                    if (_pickedDeadline != null)
                      IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () =>
                              setState(() => _pickedDeadline = null)),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                final title = _titleCtrl.text.trim();
                if (title.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Title is required')));
                  return;
                }
                final id = 't${_counter++}';
                final task = Task(
                    id: id,
                    title: title,
                    description: _descCtrl.text.trim(),
                    deadline: _pickedDeadline);
                _insertTask(task);
                Navigator.pop(ctx);
              },
              child: const Text('Add'),
            )
          ],
        );
      },
    );
  }

  void _insertTask(Task t) {
    _tasks.insert(0, t);
    _listKey.currentState?.insertItem(0);
    setState(() {}); // update counts
  }

  void _removeTaskAt(int index) {
    final removed = _tasks.removeAt(index);
    _listKey.currentState?.removeItem(
      index,
      (context, anim) =>
          SizeTransition(sizeFactor: anim, child: _buildTile(removed, index)),
      duration: const Duration(milliseconds: 300),
    );
    setState(() {});
  }

  void _toggleDone(Task t) {
    final idx = _tasks.indexWhere((x) => x.id == t.id);
    if (idx != -1) {
      _tasks[idx].done = !_tasks[idx].done;
      setState(() {});
    }
  }

  void _editTaskDialog(Task t) {
    _titleCtrl.text = t.title;
    _descCtrl.text = t.description;
    _pickedDeadline = t.deadline;
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Edit Task'),
          content: SingleChildScrollView(
            child: Column(
              children: [
                TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title')),
                const SizedBox(height: 8),
                TextField(
                    controller: _descCtrl,
                    decoration: const InputDecoration(labelText: 'Description'),
                    maxLines: 3),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                        child: Text(_pickedDeadline == null
                            ? 'No deadline'
                            : DateFormat.yMMMd()
                                .add_jm()
                                .format(_pickedDeadline!))),
                    IconButton(
                      icon: const Icon(Icons.calendar_month),
                      onPressed: () async {
                        final d = await showDatePicker(
                            context: ctx,
                            initialDate: t.deadline ?? DateTime.now(),
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100));
                        if (d != null) {
                          final tt = await showTimePicker(
                              context: ctx,
                              initialTime: TimeOfDay.fromDateTime(
                                  t.deadline ?? DateTime.now()));
                          if (tt != null) {
                            setState(() => _pickedDeadline = DateTime(
                                d.year, d.month, d.day, tt.hour, tt.minute));
                          } else {
                            setState(() => _pickedDeadline =
                                DateTime(d.year, d.month, d.day, 23, 59));
                          }
                        }
                      },
                    ),
                    if (_pickedDeadline != null)
                      IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () =>
                              setState(() => _pickedDeadline = null)),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                final title = _titleCtrl.text.trim();
                if (title.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Title is required')));
                  return;
                }
                final idx = _tasks.indexWhere((x) => x.id == t.id);
                if (idx != -1) {
                  _tasks[idx].title = title;
                  _tasks[idx].description = _descCtrl.text.trim();
                  _tasks[idx].deadline = _pickedDeadline;
                  setState(() {});
                }
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            )
          ],
        );
      },
    );
  }

  Widget _buildTile(Task t, int index) {
    final now = DateTime.now();
    final overdue = t.deadline != null && !t.done && t.deadline!.isBefore(now);
    return ListTile(
      tileColor: t.done
          ? Colors.grey.withOpacity(0.08)
          : (overdue ? Colors.red.withOpacity(0.04) : null),
      title: Text(
        t.title,
        style: TextStyle(
            decoration: t.done ? TextDecoration.lineThrough : null,
            fontWeight: FontWeight.w600),
      ),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (t.description.isNotEmpty) Text(t.description),
        if (t.deadline != null)
          Row(
            children: [
              Text('Due: ${DateFormat.yMMMd().add_jm().format(t.deadline!)}'),
              if (overdue)
                Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text('Overdue',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error))),
            ],
          )
      ]),
      leading: Checkbox(value: t.done, onChanged: (_) => _toggleDone(t)),
      trailing: PopupMenuButton<String>(
        onSelected: (v) {
          if (v == 'edit') _editTaskDialog(t);
          if (v == 'delete') {
            final idx = _tasks.indexWhere((x) => x.id == t.id);
            if (idx != -1) _removeTaskAt(idx);
          }
        },
        itemBuilder: (ctx) => [
          const PopupMenuItem(value: 'edit', child: Text('Edit')),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
      onTap: () => _editTaskDialog(t),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleTasks =
        _showOnlyPending ? _tasks.where((t) => !t.done).toList() : _tasks;
    final pending = _tasks.where((t) => !t.done).length;
    final completed = _tasks.where((t) => t.done).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('To-Do (reqres.in demo)'),
        actions: [
          IconButton(
              onPressed: widget.toggleTheme,
              icon: const Icon(Icons.brightness_6)),
          IconButton(
            onPressed: () {
              setState(() => _showOnlyPending = !_showOnlyPending);
            },
            icon: Icon(
                _showOnlyPending ? Icons.filter_alt_off : Icons.filter_alt),
            tooltip: _showOnlyPending ? 'Show all' : 'Show pending only',
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'logout') widget.onLogout();
              if (v == 'clear') {
                setState(() {
                  for (int i = _tasks.length - 1; i >= 0; i--) {
                    _removeTaskAt(i);
                  }
                });
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                  value: 'user', child: Text('Signed in: ${widget.email}')),
              const PopupMenuItem(
                  value: 'clear', child: Text('Clear all tasks')),
              const PopupMenuItem(value: 'logout', child: Text('Logout')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              Chip(label: Text('Pending: $pending')),
              const SizedBox(width: 8),
              Chip(label: Text('Completed: $completed')),
              const Spacer(),
              ElevatedButton.icon(
                  onPressed: _addTaskFromDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Task')),
            ]),
          ),
          Expanded(
            child: AnimatedList(
              key: _listKey,
              initialItemCount: visibleTasks.length,
              itemBuilder: (ctx, index, anim) {
                final task = visibleTasks[index];
                return SizeTransition(
                    sizeFactor: anim, child: _buildTile(task, index));
              },
            ),
          ),
        ],
      ),
    );
  }
}
