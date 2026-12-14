import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'push_stub.dart' if (dart.library.js_interop) 'push_web.dart' as push;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: 'https://czxllunrwuybzgolqxiv.supabase.co', anonKey: 'sb_publishable_VdqNC199Z9pW41N5sNE9wg_T4BRuVaD');
  runApp(const MaterialApp(home: HomePage()));
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = auth.currentSession;
        return session == null
            ? const LoginPage()
            : ChatPage(key: ValueKey(session.user.id));
      },
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String status = '';

  Future<void> login() async {
    setState(() { busy = true; status = ''; });
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: email.text.trim(), password: password.text,
      );
    } catch (_) {
      if (mounted) setState(() => status = 'не удалось войти');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mol Flutter')),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        TextField(controller: email, decoration: const InputDecoration(labelText: 'email'), keyboardType: TextInputType.emailAddress),
        TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'пароль')),
        ElevatedButton(onPressed: busy ? null : login, child: const Text('войти')),
        Text(status),
      ]),
    ),
  );
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final client = Supabase.instance.client;
  final message = TextEditingController();
  late final Stream<List<Map<String, dynamic>>> messages;
  String status = '';
  bool sending = false;
  bool pushBusy = false;

  @override
  void initState() {
    super.initState();
    messages = client.from('chat_messages').stream(primaryKey: ['id'])
        .order('created_at', ascending: false).limit(50);
  }

  Future<void> send() async {
    final body = message.text.trim();
    if (body.isEmpty || body.length > 1000 || sending) return;
    setState(() => sending = true);
    try {
      await client.from('chat_messages').insert({'body': body});
      if (mounted) message.clear();
    } catch (_) {
      if (mounted) setState(() => status = 'не удалось отправить сообщение');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> handlePush(bool test) async {
    final token = client.auth.currentSession?.accessToken;
    if (token == null) return;
    setState(() => pushBusy = true);
    try {
      final result = await (test ? push.testPush(token) : push.enablePush(token));
      if (mounted) setState(() => status = result);
    } catch (_) {
      if (mounted) setState(() => status = 'push недоступен или разрешение не выдано');
    } finally {
      if (mounted) setState(() => pushBusy = false);
    }
  }

  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('общий чат'), actions: [
      TextButton(onPressed: () async { await client.auth.signOut(); }, child: const Text('выйти')),
    ]),
    body: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      Expanded(child: StreamBuilder<List<Map<String, dynamic>>>(
        stream: messages,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('чат недоступен'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snapshot.data!;
          return ListView.builder(reverse: true, itemCount: rows.length, itemBuilder: (context, i) {
            final row = rows[i];
            final own = row['user_id'] == client.auth.currentUser?.id;
            return ListTile(title: Text(row['body'] as String), subtitle: Text(own ? 'вы' : (row['user_id'] as String).substring(0, 8)));
          });
        },
      )),
      TextField(controller: message, maxLength: 1000, enabled: !sending, decoration: const InputDecoration(labelText: 'сообщение')),
      ElevatedButton(onPressed: sending ? null : send, child: const Text('отправить')),
      Wrap(spacing: 8, children: [
        ElevatedButton(onPressed: pushBusy ? null : () => handlePush(false), child: const Text('подключить push')),
        ElevatedButton(onPressed: pushBusy ? null : () => handlePush(true), child: const Text('тест push')),
      ]),
      Text(status),
    ])),
  );
}
