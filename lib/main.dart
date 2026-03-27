import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'dart:convert'; // Для работы с JSON
import 'constants.dart';

// Сохраняем куки сессии после логина
String? sessionCookie;

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Студент QR',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const LoginScreen(),
    );
  }
}

// ================= ЭКРАН ЛОГИНА =================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passController = TextEditingController();
  bool _isLoading = false;

  Future<void> _login() async {
    setState(() => _isLoading = true);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        body: {'username': _emailController.text, 'password': _passController.text},
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 302) {
        sessionCookie = response.headers['set-cookie']; // Запоминаем сессию
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const StudentDashboard()));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Неверный email или пароль')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка сети: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children:[
            const Icon(Icons.school, size: 80, color: Colors.blue),
            const SizedBox(height: 20),
            const Text("Кабинет Ученика", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 30),
            TextField(controller: _emailController, decoration: const InputDecoration(labelText: "Email", border: OutlineInputBorder())),
            const SizedBox(height: 15),
            TextField(controller: _passController, decoration: const InputDecoration(labelText: "Пароль", border: OutlineInputBorder()), obscureText: true),
            const SizedBox(height: 20),
            _isLoading
                ? const CircularProgressIndicator()
                : ElevatedButton(
                onPressed: _login,
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                child: const Text("Войти", style: TextStyle(fontSize: 18))
            )
          ],
        ),
      ),
    );
  }
}

// ================= ГЛАВНЫЙ ЭКРАН (СПИСОК ГРУПП) =================
class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key});
  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  final _codeController = TextEditingController();
  List<dynamic> _myGroups =[]; // Список групп
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchGroups(); // Скачиваем группы при открытии экрана
  }

  // Запрашиваем JSON со списком групп с нашего сервера
  Future<void> _fetchGroups() async {
    setState(() => _isLoading = true);
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/mobile/groups'),
        headers: {'cookie': sessionCookie ?? ''},
      );

      if (response.statusCode == 200) {
        // Декодируем JSON (с поддержкой русского языка)
        final List<dynamic> decoded = jsonDecode(utf8.decode(response.bodyBytes));
        setState(() {
          _myGroups = decoded;
        });
      }
    } catch (e) {
      debugPrint("Ошибка загрузки групп: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Отправляем код группы на сервер
  Future<void> _joinGroup() async {
    if (_codeController.text.isEmpty) return;

    final response = await http.post(
      Uri.parse('$baseUrl/api/mobile/join'), // Обращаемся к MobileApiController
      headers: {'cookie': sessionCookie ?? ''},
      body: {'code': _codeController.text}, // Передаем код
    );

    if (!mounted) return;

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Вы успешно вступили в группу!"), backgroundColor: Colors.green));
      _codeController.clear();
      _fetchGroups(); // Обновляем список групп
    } else {
      // Сервер вернул ошибку (например, неверный код)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(utf8.decode(response.bodyBytes)), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Мои дисциплины"),
        actions:[
          // Кнопка открытия сканера QR-кодов
          IconButton(
            icon: const Icon(Icons.qr_code_scanner, size: 30),
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const QrScannerScreen()));
            },
          )
        ],
      ),
      body: Column(
        children:[
          // Блок ввода кода группы
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children:[
                Expanded(
                    child: TextField(
                        controller: _codeController,
                        decoration: const InputDecoration(
                            hintText: "Код группы (например 123-456)",
                            border: OutlineInputBorder()
                        )
                    )
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                    onPressed: _joinGroup,
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                    child: const Text("Вступить")
                )
              ],
            ),
          ),
          const Divider(),

          // Вывод списка групп
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _myGroups.isEmpty
                ? const Center(child: Text("Вы пока не вступили ни в одну группу.", style: TextStyle(fontSize: 16, color: Colors.grey)))
                : ListView.builder(
              itemCount: _myGroups.length,
              itemBuilder: (context, index) {
                final group = _myGroups[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.book)),
                    title: Text(group['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text("Преподаватель: ${group['teacher']}"),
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

// ================= ЭКРАН СКАНЕРА QR =================
class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});
  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  bool _isProcessing = false; // Блокируем повторное сканирование пока идет запрос

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Наведите на код учителя")),
      body: MobileScanner(
        onDetect: (capture) async {
          if (_isProcessing) return; // Если уже отправляем запрос, игнорируем новые кадры

          final List<Barcode> barcodes = capture.barcodes;
          if (barcodes.isNotEmpty) {
            final String? token = barcodes.first.rawValue;

            if (token != null) {
              setState(() => _isProcessing = true);

              // Отправляем токен на сервер
              try {
                final response = await http.post(
                  Uri.parse('$baseUrl/api/mobile/scan'),
                  headers: {'cookie': sessionCookie ?? ''},
                  body: {'token': token},
                );

                if (!mounted) return;
                Navigator.pop(context); // Закрываем камеру

                // Показываем ответ от сервера (Пришел, Опоздал или Ошибка)
                final message = utf8.decode(response.bodyBytes);
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(message, style: const TextStyle(fontSize: 16)),
                      backgroundColor: response.statusCode == 200 ? Colors.green : Colors.red,
                      duration: const Duration(seconds: 4),
                    )
                );
              } catch (e) {
                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка сети: $e'), backgroundColor: Colors.red));
              }
            }
          }
        },
      ),
    );
  }
}