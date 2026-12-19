import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'push_stub.dart' if (dart.library.js_interop) 'push_web.dart' as push;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final buttonStyle = ButtonStyle(
    backgroundColor: WidgetStatePropertyAll(Colors.grey.shade200),
    foregroundColor: const WidgetStatePropertyAll(Colors.black),
    elevation: const WidgetStatePropertyAll(0),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: Color(0xff767676)),
      ),
    ),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
    minimumSize: const WidgetStatePropertyAll(Size(0, 24)),
    textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: "Arial", fontSize: 13)),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: false,
      fontFamily: "Times New Roman",
      fontFamilyFallback: const ["serif"],
      scaffoldBackgroundColor: Colors.white,
      colorScheme: const ColorScheme.light(primary: Colors.black, secondary: Colors.black),
      elevatedButtonTheme: ElevatedButtonThemeData(style: buttonStyle),
      textButtonTheme: TextButtonThemeData(style: buttonStyle),
      inputDecorationTheme: const InputDecorationTheme(
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.zero),
        contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      ),
      textTheme: const TextTheme(
        bodyMedium: TextStyle(fontSize: 16, color: Colors.black),
        bodyLarge: TextStyle(fontSize: 16, color: Colors.black),
      ),
    ),
    builder: (context, child) => SafeArea(child: child!),
    home: const StartupPage(),
  ));
}

class StartupPage extends StatefulWidget {
  const StartupPage({super.key});

  @override
  State<StartupPage> createState() => _StartupPageState();
}

class _StartupPageState extends State<StartupPage> {
  late Future<Supabase> initialization = initializeSupabase();

  Future<Supabase> initializeSupabase() => Supabase.initialize(
    url: 'https://czxllunrwuybzgolqxiv.supabase.co',
    anonKey: 'sb_publishable_VdqNC199Z9pW41N5sNE9wg_T4BRuVaD',
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<Supabase>(
    future: initialization,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('не удалось запустить приложение'),
                TextButton(
                  onPressed: () => setState(() {
                    initialization = initializeSupabase();
                  }),
                  child: const Text('повторить'),
                ),
              ],
            ),
          ),
        );
      }
      return const HomePage();
    },
  );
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
    body: Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('вход по email'),
              const SizedBox(height: 12),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
                const Text('email'),
                SizedBox(width: 180, child: TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  style: const TextStyle(fontFamily: 'Arial', fontSize: 13),
                )),
              ]),
              const SizedBox(height: 12),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
                const Text('пароль'),
                SizedBox(width: 180, child: TextField(
                  controller: password,
                  obscureText: true,
                  style: const TextStyle(fontFamily: 'Arial', fontSize: 13),
                )),
              ]),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: busy ? null : login, child: const Text('войти')),
              Text(status),
            ],
          ),
        ),
      ),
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
  late final RealtimeChannel chatChannel;
  List<Map<String, dynamic>> messages = [];
  bool loading = true;
  bool loadFailed = false;
  bool realtimeUnavailable = false;
  int readId = 0;
  String status = '';
  bool sending = false;
  bool pushBusy = false;

  @override
  void initState() {
    super.initState();
    chatChannel = client.channel('flutter-chat')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_messages',
          callback: (_) => loadMessages(),
        )
        .subscribe((state, _) {
          if (!mounted) return;
          final unavailable = state == RealtimeSubscribeStatus.channelError ||
              state == RealtimeSubscribeStatus.timedOut ||
              state == RealtimeSubscribeStatus.closed;
          setState(() => realtimeUnavailable = unavailable);
          if (state == RealtimeSubscribeStatus.subscribed) loadMessages();
        });
    loadMessages();
  }

  Future<void> loadMessages() async {
    if (!mounted) return;
    final request = ++readId;
    try {
      final rows = await client.from('chat_messages')
          .select('id,user_id,body,created_at')
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .limit(50);
      if (!mounted || request != readId) return;
      setState(() {
        messages = rows;
        loading = false;
        loadFailed = false;
      });
    } catch (error) {
      if (!mounted || request != readId) return;
      debugPrint('Chat read failed: ${error.runtimeType}');
      setState(() {
        loading = false;
        loadFailed = true;
      });
    }
  }

  Future<void> send() async {
    final body = message.text.trim();
    if (body.isEmpty || body.length > 1000 || sending) return;
    setState(() => sending = true);
    try {
      await client.from('chat_messages').insert({'body': body});
      if (!mounted) return;
      message.clear();
      setState(() => status = '');
      await loadMessages();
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
    client.removeChannel(chatChannel);
    message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
      const Text('общий чат', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      TextButton(onPressed: () async { await client.auth.signOut(); }, child: const Text('выйти')),
      if (loadFailed || realtimeUnavailable)
        Text(loadFailed ? 'не удалось загрузить сообщения' : 'автообновление недоступно'),
      if (loadFailed || realtimeUnavailable)
        TextButton(onPressed: loadMessages, child: const Text('обновить')),
      Expanded(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView.builder(
                reverse: true,
                itemCount: messages.length,
                itemBuilder: (context, i) {
                  final row = messages[i];
                  final userId = row['user_id'] as String;
                  final author = userId == client.auth.currentUser?.id
                      ? 'вы'
                      : userId.substring(0, 8);
                  final body = row['body'] as String;
                  return InkWell(
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (context) => MessagePage(author: author, body: body),
                      ),
                    ),
                    child: Text('• $author: $body'),
                  );
                },
              ),
      ),
      SizedBox(width: 250, child: TextField(controller: message, maxLength: 1000, enabled: !sending, style: const TextStyle(fontFamily: 'Arial', fontSize: 13), decoration: const InputDecoration(hintText: 'сообщение', counterText: ''))),
      ElevatedButton(onPressed: sending ? null : send, child: const Text('отправить')),
      Wrap(spacing: 8, children: [
        ElevatedButton(onPressed: pushBusy ? null : () => handlePush(false), child: const Text('подключить push')),
        ElevatedButton(onPressed: pushBusy ? null : () => handlePush(true), child: const Text('тест push')),
      ]),
      Text(status),
    ])),
  );
}

class MessagePage extends StatelessWidget {
  const MessagePage({super.key, required this.author, required this.body});

  final String author;
  final String body;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('назад в чат'),
          ),
          Text('сообщение от $author', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(
            child: SingleChildScrollView(child: SelectableText(body)),
          ),
        ],
      ),
    ),
  );
}
