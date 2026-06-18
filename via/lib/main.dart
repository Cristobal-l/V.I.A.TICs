import 'package:flutter/material.dart';
import 'dart:math';
import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'package:shared_preferences/shared_preferences.dart';

// 1. Aquí se colocan de forma correcta los nuevos imports
// import 'services/bluetooth_background_service.dart'; // DESACTIVADO
import 'package:permission_handler/permission_handler.dart';
import 'dart:typed_data';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';

// API KEY DE OPENAI
const String openAIApiKey = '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';

const String baseUrl = 'https://app-2vbb.onrender.com';

// 2. Una única función main() asíncrona bien declarada
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Registrar el servicio de fondo de VIA (DESACTIVADO PARA DEBUG)
  // await initializeVIABackgroundService();

  final prefs = await SharedPreferences.getInstance();
  final guardadoId = prefs.getString('idUsuario');
  final guardadoNombre = prefs.getString('nombreUsuario');

  runApp(MyApp(idUsuario: guardadoId, nombreUsuario: guardadoNombre));
}

class MyApp extends StatelessWidget {
  final String? idUsuario;
  final String? nombreUsuario;
  const MyApp({super.key, this.idUsuario, this.nombreUsuario});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VIA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF534AB7)),
      ),
      home: (idUsuario != null && idUsuario!.isNotEmpty && nombreUsuario != null)
          ? VIAHomeScreen(nombre: nombreUsuario!, idUsuario: idUsuario!)
          : const VIALoginScreen(),
    );
  }
}

Future<void> _hablar(FlutterTts tts, String texto) async {
  final talkback =
      WidgetsBinding.instance.accessibilityFeatures.accessibleNavigation;
  if (!talkback) {
    await tts.speak(texto);
  }
}

// ─── LOGIN ───────────────────────────────────────────────────────────────────

class VIALoginScreen extends StatefulWidget {
  const VIALoginScreen({super.key});

  @override
  State<VIALoginScreen> createState() => _VIALoginScreenState();
}

class _VIALoginScreenState extends State<VIALoginScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _blinkController;
  final FlutterTts tts = FlutterTts();

  final correoCtrl = TextEditingController();
  final contraCtrl = TextEditingController();
  String mensaje = '';
  bool cargando = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    _configurarTTS();
    Future.delayed(const Duration(milliseconds: 800), () {
      _hablar(
          tts,
          'Bienvenido a VIA. '
          'Desliza a la derecha para moverte entre los elementos. '
          'Doble toque para activar.');
    });
  }

  Future<void> _configurarTTS() async {
    await tts.setLanguage('es');
    await tts.setSpeechRate(0.45);
    await tts.setVolume(1.0);
  }

  @override
  void dispose() {
    tts.stop();
    _pulseController.dispose();
    _blinkController.dispose();
    correoCtrl.dispose();
    contraCtrl.dispose();
    super.dispose();
  }

  Future<void> login() async {
    setState(() {
      cargando = true;
      mensaje = '';
    });
    await tts.speak('Iniciando sesión, por favor espera.');
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'correo': correoCtrl.text.trim(),
          'contrasena': contraCtrl.text,
        }),
      );
      final data = jsonDecode(res.body);
      if (data['estado'] == 'exito') {
        final nombre = data['usuario']['nombre'] ?? 'Usuario';
        final idUsuario = data['usuario']['id'] ?? '';

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('idUsuario', idUsuario);
        await prefs.setString('nombreUsuario', nombre);

        await tts.speak('Bienvenido $nombre');
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  VIAHomeScreen(nombre: nombre, idUsuario: idUsuario),
            ),
          );
        }
      } else {
        final msg = data['mensaje'] ?? 'Error al iniciar sesión';
        setState(() => mensaje = msg);
        await tts.speak(msg);
      }
    } catch (e) {
      const msg = 'No se pudo conectar al servidor. Verifica tu conexión.';
      setState(() => mensaje = msg);
      await tts.speak(msg);
    } finally {
      setState(() => cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F4FF),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Semantics(
            explicitChildNodes: true,
            child: Column(
              children: [
                ExcludeSemantics(child: _buildEyeLogo()),
                const SizedBox(height: 20),
                Semantics(
                  label: 'VIA, Visión Inteligente Asistida',
                  child: ExcludeSemantics(
                    child: Column(
                      children: const [
                        Text('V.I.A',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF26215C))),
                        SizedBox(height: 4),
                        Text('VISIÓN INTELIGENTE ASISTIDA',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFF534AB7),
                                letterSpacing: 2)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ExcludeSemantics(child: _buildSoundWave()),
                const SizedBox(height: 28),
                Semantics(
                  label: 'Campo correo electrónico',
                  hint: 'Doble toque para escribir tu correo',
                  textField: true,
                  child: TextField(
                    controller: correoCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(fontSize: 18),
                    decoration: _inputDeco('Correo electrónico'),
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  label: 'Campo contraseña',
                  hint: 'Doble toque para escribir tu contraseña',
                  textField: true,
                  obscured: true,
                  child: TextField(
                    controller: contraCtrl,
                    obscureText: true,
                    style: const TextStyle(fontSize: 18),
                    decoration: _inputDeco('Contraseña'),
                  ),
                ),
                const SizedBox(height: 8),
                if (mensaje.isNotEmpty)
                  Semantics(
                    label: mensaje,
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(mensaje,
                          style: const TextStyle(
                              color: Color(0xFFA32D2D), fontSize: 13)),
                    ),
                  ),
                const SizedBox(height: 12),
                Semantics(
                  label: 'Iniciar sesión',
                  hint: 'Doble toque para entrar',
                  button: true,
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: cargando ? null : login,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3C3489),
                        foregroundColor: const Color(0xFFEEEDFE),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: cargando
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Text('Iniciar sesión',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w500)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  label: 'Crear cuenta nueva',
                  hint: 'Doble toque para registrarte',
                  button: true,
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const VIARegistroScreen()),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF534AB7),
                        side: const BorderSide(
                            color: Color(0xFFAFA9EC), width: 0.5),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('¿Sin cuenta? Regístrate',
                          style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  label: 'Iniciar sesión con Google, próximamente disponible',
                  button: true,
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.g_mobiledata_rounded, size: 24),
                      label: const Text('Google, próximamente',
                          style: TextStyle(fontSize: 14)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF888780),
                        side: const BorderSide(
                            color: Color(0xFFD3D1C7), width: 0.5),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ExcludeSemantics(child: _buildDots()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEyeLogo() {
    return Center(
      child: SizedBox(
        width: 110,
        height: 110,
        child: AnimatedBuilder(
          animation: Listenable.merge([_pulseController, _blinkController]),
          builder: (context, child) {
            final blink = _blinkController.value;
            final isBlinking = blink > 0.9;
            final scaleY = isBlinking
                ? (1 - ((blink - 0.9) / 0.05)).clamp(0.05, 1.0)
                : 1.0;
            return CustomPaint(
              painter: EyePainter(
                pulseValue: _pulseController.value,
                scaleY: scaleY,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSoundWave() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _BarraOndas(height: 14),
        _BarraOndas(height: 20),
        _BarraOndas(height: 26),
        _BarraOndas(height: 20),
        _BarraOndas(height: 16),
        _BarraOndas(height: 22),
        _BarraOndas(height: 14),
      ],
    );
  }

  Widget _buildDots() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(radius: 3.5, backgroundColor: Color(0xFF7F77DD)),
          SizedBox(width: 16),
          CircleAvatar(radius: 3.5, backgroundColor: Color(0xFFAFA9EC)),
          SizedBox(width: 16),
          CircleAvatar(radius: 3.5, backgroundColor: Color(0xFF534AB7)),
        ],
      ),
    );
  }

  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFAFA9EC), width: 0.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFAFA9EC), width: 0.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF7F77DD), width: 1.5),
        ),
      );
}

// ─── REGISTRO ────────────────────────────────────────────────────────────────

class VIARegistroScreen extends StatefulWidget {
  const VIARegistroScreen({super.key});

  @override
  State<VIARegistroScreen> createState() => _VIARegistroScreenState();
}

class _VIARegistroScreenState extends State<VIARegistroScreen> {
  final FlutterTts tts = FlutterTts();
  final nombreCtrl = TextEditingController();
  final correoCtrl = TextEditingController();
  final contraCtrl = TextEditingController();
  String mensaje = '';
  bool cargando = false;

  @override
  void initState() {
    super.initState();
    tts.setLanguage('es');
    tts.setSpeechRate(0.45);
    Future.delayed(const Duration(milliseconds: 800), () {
      _hablar(
          tts,
          'Pantalla de registro. '
          'Tres campos: nombre, correo y contraseña. '
          'Desliza a la derecha para navegar.');
    });
  }

  @override
  void dispose() {
    tts.stop();
    nombreCtrl.dispose();
    correoCtrl.dispose();
    contraCtrl.dispose();
    super.dispose();
  }

  Future<void> registro() async {
    setState(() {
      cargando = true;
      mensaje = '';
    });
    await tts.speak('Creando cuenta, por favor espera.');
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/registro'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'nombre': nombreCtrl.text.trim(),
          'correo': correoCtrl.text.trim(),
          'contrasena': contraCtrl.text,
        }),
      );
      final data = jsonDecode(res.body);
      if (data['estado'] == 'exito') {
        await tts.speak('Cuenta creada. Volviendo al inicio de sesión.');
        if (mounted) Navigator.pop(context);
      } else {
        final msg = data['mensaje'] ?? 'Error al registrarse';
        setState(() => mensaje = msg);
        await tts.speak(msg);
      }
    } catch (e) {
      const msg = 'No se pudo conectar al servidor.';
      setState(() => mensaje = msg);
      await tts.speak(msg);
    } finally {
      setState(() => cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F4FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F4FF),
        elevation: 0,
        leading: Semantics(
          label: 'Volver',
          hint: 'Doble toque para volver al inicio de sesión',
          button: true,
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios,
                color: Color(0xFF534AB7), size: 18),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        title: ExcludeSemantics(
          child: const Text('Registro',
              style: TextStyle(
                  color: Color(0xFF26215C), fontWeight: FontWeight.w500)),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Semantics(
            explicitChildNodes: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  label: 'Campo nombre',
                  hint: 'Doble toque para escribir tu nombre',
                  textField: true,
                  child: TextField(
                    controller: nombreCtrl,
                    style: const TextStyle(fontSize: 18),
                    decoration: _inputDeco('Nombre'),
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  label: 'Campo correo electrónico',
                  hint: 'Doble toque para escribir tu correo',
                  textField: true,
                  child: TextField(
                    controller: correoCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(fontSize: 18),
                    decoration: _inputDeco('Correo electrónico'),
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  label: 'Campo contraseña',
                  hint: 'Doble toque para escribir tu contraseña',
                  textField: true,
                  obscured: true,
                  child: TextField(
                    controller: contraCtrl,
                    obscureText: true,
                    style: const TextStyle(fontSize: 18),
                    decoration: _inputDeco('Contraseña'),
                  ),
                ),
                const SizedBox(height: 8),
                if (mensaje.isNotEmpty)
                  Semantics(
                    label: mensaje,
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(mensaje,
                          style: const TextStyle(
                              color: Color(0xFFA32D2D), fontSize: 13)),
                    ),
                  ),
                const SizedBox(height: 16),
                Semantics(
                  label: 'Crear cuenta',
                  hint: 'Doble toque para crear tu cuenta',
                  button: true,
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: cargando ? null : registro,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3C3489),
                        foregroundColor: const Color(0xFFEEEDFE),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: cargando
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Text('Crear cuenta',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w500)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFAFA9EC), width: 0.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFAFA9EC), width: 0.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF7F77DD), width: 1.5),
        ),
      );
}

// ─── HOME ─────────────────────────────────────────────────────────────────────

class VIAHomeScreen extends StatefulWidget {
  final String nombre;
  final String idUsuario;
  const VIAHomeScreen(
      {super.key, required this.nombre, required this.idUsuario});

  @override
  State<VIAHomeScreen> createState() => _VIAHomeScreenState();
}

class _VIAHomeScreenState extends State<VIAHomeScreen> {
  final FlutterTts tts = FlutterTts();
  bool reproduciendo = false;
  int? indiceReproduciendo;

  Map<String, dynamic> estadoActual = {
    'descripcion': 'Esperando descripción...',
    'timestamp': 0,
  };

  String estadoESP32 = 'Sin conexión';
  String bateria = '--%';
  String distanciaSensor = '-- m';
  List<String> historial = [];
  bool cargandoHistorial = false;

  bool _isSystemActive = false;
  Timer? _pollingTimer;
  Uint8List? _latestImageBytes;

  // NUEVO: Variables para conexion Bluetooth directa
  BluetoothConnection? _connection;
  List<int> _buffer = [];
  bool _primerDatoRecibido = false;
  DateTime _ultimaAlertaLaser = DateTime.now().subtract(const Duration(seconds: 2));

  @override
  void initState() {
    super.initState();
    _configurarTTS();
    _cargarHistorial();
    _cargarEstadoESP32();
    Future.delayed(const Duration(milliseconds: 800), () {
      _hablar(
          tts,
          'Bienvenido ${widget.nombre}. '
          'Desliza a la derecha para navegar por la pantalla principal.');
    });

    // Escuchar errores que envía el servicio en segundo plano (DESACTIVADO PARA DEBUG)
    /*
    FlutterBackgroundService().on("onError").listen((event) {
      if (event != null && event["message"] != null) {
        setState(() {
          estadoActual['descripcion'] = '❌ Error de Conexión: ${event["message"]}\n\nPor favor, ve a los ajustes de Bluetooth de tu celular y asegúrate de que "ESP32CAM-VIA" aparezca en la lista de dispositivos vinculados. Si no está vinculado, la aplicación no podrá conectarse.';
          _isSystemActive = false;
        });
        _hablar(tts, 'Error de conexión. Verifica que el dispositivo esté vinculado en los ajustes de Bluetooth.');
      }
    });

    // Escuchar las fotos que envía el servicio en segundo plano
    FlutterBackgroundService().on("onPhotoReceived").listen((event) {
      if (event != null && event["imageBytes"] != null) {
        final List<dynamic> bytesList = event["imageBytes"];
        final Uint8List imageBytes = Uint8List.fromList(bytesList.cast<int>());
        _procesarFotoConIA(imageBytes);
      }
    });

    // Escuchar datos del sensor láser
    FlutterBackgroundService().on("onSensorData").listen((event) {
      if (event != null && event["distancia"] != null) {
        if (mounted) {
          setState(() {
            distanciaSensor = '${event["distancia"]} m';
          });
        }
      }
    });
    */
  }

  Future<void> _procesarFotoConIA(Uint8List imageBytes) async {
    setState(() {
      _latestImageBytes = imageBytes;
      estadoActual['descripcion'] = 'Analizando entorno desde Render...';
    });

    try {
      final url = Uri.parse('$baseUrl/upload');
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/octet-stream',
          'x-user-id': widget.idUsuario,
        },
        body: imageBytes,
      );

      if (response.statusCode == 200) {
        final descripcion = utf8.decode(response.bodyBytes);
        
        setState(() {
          estadoActual['descripcion'] = descripcion;
          historial.insert(0, descripcion);
          if (historial.length > 10) historial.removeLast();
        });
        await _hablar(tts, descripcion);
      } else {
        print('Error Servidor: ${response.statusCode} - ${response.body}');
        setState(() {
          estadoActual['descripcion'] = 'Error del servidor: ${response.statusCode}';
        });
      }
    } catch (e) {
      print('Error de conexión: $e');
      setState(() {
        estadoActual['descripcion'] = 'Error al conectar con el servidor: $e';
      });
    }
  }

  Future<void> _configurarTTS() async {
    await tts.setLanguage('es');
    await tts.setSpeechRate(0.65); // Velocidad aumentada para describir más rápido
    await tts.setVolume(1.0);
    tts.setCompletionHandler(() {
      setState(() {
        reproduciendo = false;
        indiceReproduciendo = null;
      });
    });
  }

  // Función eliminada porque ahora procesamos la foto localmente

  Future<void> _cargarEstadoESP32() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/esp32/status'));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        setState(() {
          estadoESP32 = data['activo'] == true ? 'Conectado' : 'Sin conexión';
          bateria = data['bateria'] != null ? '${data['bateria']}%' : '--%';
        });
      }
    } catch (_) {}
  }

  Future<void> _cargarHistorial() async {
    setState(() => cargandoHistorial = true);
    try {
      final res =
          await http.get(Uri.parse('$baseUrl/historial/${widget.idUsuario}'));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as List;
        setState(() {
          historial = data
              .take(10)
              .map((e) => e['texto']?.toString() ?? '')
              .where((t) => t.isNotEmpty)
              .toList();
        });
      }
    } catch (_) {}
    setState(() => cargandoHistorial = false);
  }

  Future<void> _reproducir(String texto, {int? indice}) async {
    if (reproduciendo) {
      await tts.stop();
      setState(() {
        reproduciendo = false;
        indiceReproduciendo = null;
      });
      if (indiceReproduciendo == indice) return;
    }
    setState(() {
      reproduciendo = true;
      indiceReproduciendo = indice;
    });
    await tts.speak(texto);
  }

  Future<void> _pausar() async {
    await tts.stop();
    setState(() {
      reproduciendo = false;
      indiceReproduciendo = null;
    });
  }

  void _toggleSystem() async {
    // Solicitar permisos necesarios antes de iniciar el servicio
    Map<Permission, PermissionStatus> statuses = await [
      Permission.notification,
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.location,
    ].request();

    setState(() {
      _isSystemActive = !_isSystemActive;
    });

    if (_isSystemActive) {
      // Verificar si hay permiso de dispositivos cercanos (Android 12+)
      if (statuses[Permission.bluetoothConnect] == PermissionStatus.denied || 
          statuses[Permission.bluetoothConnect] == PermissionStatus.permanentlyDenied) {
        setState(() {
          estadoActual['descripcion'] =
              '❌ Falta Permiso.\n\nLa aplicación necesita el permiso de "Dispositivos Cercanos" o "Bluetooth" para funcionar. Por favor, ve a la configuración de la app y actívalo.';
          _isSystemActive = false;
        });
        _hablar(tts, 'Falta permiso de dispositivos cercanos. Por favor, actívalo en los ajustes de la aplicación.');
        return;
      }

      // Comprobar si el Bluetooth está encendido antes de iniciar
      try {
        bool? isEnabled = await FlutterBluetoothSerial.instance.isEnabled;
        if (isEnabled != true) {
          bool? enabled = await FlutterBluetoothSerial.instance.requestEnable();
          if (enabled != true) {
            setState(() {
              estadoActual['descripcion'] =
                  '❌ Bluetooth apagado.\n\nPor favor, enciende el Bluetooth de tu celular para que la aplicación pueda conectarse al sistema.';
              _isSystemActive = false;
            });
            _hablar(tts, 'El Bluetooth está apagado. Por favor, enciéndelo.');
            return;
          }
        }
      } catch (e) {
        // En algunos dispositivos esto puede fallar por tema de permisos internos
        print("Error verificando estado del Bluetooth: $e");
        setState(() {
          estadoActual['descripcion'] =
              '❌ Error verificando Bluetooth.\n\nEl sistema denegó el acceso al Bluetooth. Por favor, asegúrate de haber instalado la ÚLTIMA versión de la app y tener los permisos activados. (Detalle: $e)';
          _isSystemActive = false;
        });
        return;
      }

      // Buscar dispositivo en el hilo principal (UI)
      String esp32Address = "";
      try {
        List<BluetoothDevice> devices = await FlutterBluetoothSerial.instance.getBondedDevices();
        BluetoothDevice esp32device = devices.firstWhere(
          (d) => d.name == "ESP32CAM-VIA",
          orElse: () => throw Exception("No vinculado"),
        );
        esp32Address = esp32device.address;
      } catch (e) {
        setState(() {
          estadoActual['descripcion'] =
              '❌ Error al buscar dispositivos.\n\nAsegúrate de tener el ESP32CAM-VIA vinculado en los ajustes. (Detalle: $e)';
          _isSystemActive = false;
        });
        _hablar(tts, 'Error al buscar dispositivos Bluetooth.');
        return;
      }

      setState(() {
        estadoActual['descripcion'] = '🧠 Conectando directo al ESP32...';
        _primerDatoRecibido = false;
        _buffer.clear(); // Limpiar el buffer para evitar basura de conexiones anteriores
      });

      try {
        _connection = await BluetoothConnection.toAddress(esp32Address);
        
        // MENSAJE DE DEBUG 1: CONECTADO
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('DEBUG: ¡Conectado al ESP32 correctamente!'), backgroundColor: Colors.green),
        );
        setState(() {
          estadoESP32 = 'Conectado';
        });

        _connection?.input?.listen((Uint8List data) {
          // MENSAJE DE DEBUG 2: PRIMER DATO
          if (!_primerDatoRecibido) {
            _primerDatoRecibido = true;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('DEBUG: ¡Primer dato recibido del ESP32!'), backgroundColor: Colors.blue),
            );
          }

          _buffer.addAll(data);
          String currentStreamText = String.fromCharCodes(_buffer);

          // LOGICA BASICA PARA MANTENER EL FUNCIONAMIENTO (Laser)
          if (currentStreamText.contains("VL53L0X:") && currentStreamText.contains("\n")) {
            int startIndex = currentStreamText.indexOf("VL53L0X:");
            int endIndex = currentStreamText.indexOf("\n", startIndex);
            if (endIndex != -1) {
              String distanceStr = currentStreamText.substring(startIndex, endIndex).trim().split(":")[1];
              setState(() {
                if (distanceStr == "OUT_OF_RANGE") {
                  distanciaSensor = 'Fuera de rango';
                } else {
                  // A veces el sensor manda basura al arrancar, ignoramos valores absurdamente bajos o altos
                  int distMm = int.tryParse(distanceStr) ?? -1;
                  if (distMm >= 0) {
                    double distanceMetros = distMm / 1000.0;
                    distanciaSensor = '${distanceMetros.toStringAsFixed(2)} m';

                    // ALERTA TTS SI ESTA CERCA (<= 1.2m)
                    if (distanceMetros <= 1.2) {
                      DateTime ahora = DateTime.now();
                      if (ahora.difference(_ultimaAlertaLaser).inMilliseconds > 2000) {
                        _ultimaAlertaLaser = ahora;
                        _hablar(tts, "¡Cuidado!");
                      }
                    }
                  }
                }
              });
              _buffer.removeRange(0, endIndex + 1);
            }
          }

          // LOGICA BASICA (Camara)
          if (currentStreamText.contains("IMAGE_START:") && currentStreamText.contains("IMAGE_END")) {
            int startTagIdx = currentStreamText.indexOf("IMAGE_START:");
            int endLineOfStartTag = currentStreamText.indexOf("\n", startTagIdx);
            String sizeStr = currentStreamText.substring(startTagIdx + 12, endLineOfStartTag).trim();
            int imageExpectedSize = int.parse(sizeStr);
            int imageBytesStartBytes = endLineOfStartTag + 1;

            if (_buffer.length >= imageBytesStartBytes + imageExpectedSize) {
              List<int> imageBytes = _buffer.sublist(imageBytesStartBytes, imageBytesStartBytes + imageExpectedSize);
              _procesarFotoConIA(Uint8List.fromList(imageBytes));
              
              int endTagIdx = currentStreamText.indexOf("IMAGE_END");
              int endLineOfEndTag = currentStreamText.indexOf("\n", endTagIdx);
              _buffer.removeRange(0, endLineOfEndTag + 1);
            }
          }
        }).onDone(() {
          if (mounted) {
            setState(() {
              _isSystemActive = false;
              estadoESP32 = 'Sin conexión';
              estadoActual['descripcion'] = 'Desconectado del ESP32.';
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('DEBUG: Conexión Bluetooth cerrada.'), backgroundColor: Colors.red),
            );
          }
        });

      } catch (e) {
        setState(() {
          _isSystemActive = false;
          estadoActual['descripcion'] = 'Error al conectar: $e';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('DEBUG ERROR: $e'), backgroundColor: Colors.red),
        );
      }

    } else {
      // APAGAR SISTEMA
      _connection?.dispose();
      _connection = null;
      setState(() {
        estadoActual['descripcion'] = 'Sistema detenido para debug.';
        estadoESP32 = 'Sin conexión';
        _latestImageBytes = null;
      });
    }
  }

  void cerrarSesion() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('idUsuario');
    await prefs.remove('nombreUsuario');

    await tts.speak('Cerrando sesión.');
    await tts.stop();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const VIALoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final descripcion =
        estadoActual['descripcion'] ?? 'Esperando descripción...';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F4FF),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await _hablar(tts, 'Actualizando.');
            await _cargarHistorial();
            await _cargarEstadoESP32();
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24),
            child: Semantics(
              explicitChildNodes: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Bienvenido,',
                                style: TextStyle(
                                    fontSize: 16, color: Color(0xFF888780))),
                            Text(widget.nombre,
                                style: const TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF26215C))),
                          ],
                        ),
                        const SizedBox(width: 40),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── CONTROL DEL SISTEMA ──
                  Semantics(
                    label: _isSystemActive ? 'Detener Sistema VIA' : 'Encender Sistema VIA',
                    button: true,
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton.icon(
                        onPressed: _toggleSystem,
                        icon: Icon(
                          _isSystemActive ? Icons.stop_circle_rounded : Icons.rocket_launch_rounded,
                          size: 28,
                        ),
                        label: Text(
                          _isSystemActive ? 'Detener Sistema VIA' : 'Encender Sistema VIA',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isSystemActive ? const Color(0xFFE63946) : const Color(0xFF2A9D8F),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                          elevation: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      'Estado del Monitor: ${_isSystemActive ? "🟢 EN LÍNEA" : "🔴 APAGADO"}',
                      style: const TextStyle(fontSize: 14, color: Color(0xFF888780), fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── ESTADO DISPOSITIVO ──
                  Semantics(
                    label:
                        'Estado del dispositivo. Lentes VIA: $estadoESP32. Batería: $bateria',
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFFAFA9EC), width: 0.5),
                      ),
                      child: ExcludeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Estado del dispositivo',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF534AB7),
                                    fontWeight: FontWeight.w500)),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(
                                  Icons.devices_rounded,
                                  color: estadoESP32 == 'Conectado'
                                      ? const Color(0xFF3B6D11)
                                      : const Color(0xFF888780),
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                const Text('Lentes VIA',
                                    style: TextStyle(fontSize: 15)),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: estadoESP32 == 'Conectado'
                                        ? const Color(0xFFEAF3DE)
                                        : const Color(0xFFF1EFE8),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    estadoESP32,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: estadoESP32 == 'Conectado'
                                          ? const Color(0xFF3B6D11)
                                          : const Color(0xFF888780),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.battery_std_rounded,
                                    color: Color(0xFF888780), size: 20),
                                const SizedBox(width: 8),
                                const Text('Batería',
                                    style: TextStyle(fontSize: 15)),
                                const Spacer(),
                                Text(bateria,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF888780))),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.radar_rounded,
                                    color: Color(0xFF888780), size: 20),
                                const SizedBox(width: 8),
                                const Text('Sensor Láser',
                                    style: TextStyle(fontSize: 15)),
                                const Spacer(),
                                Text(distanciaSensor,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF888780))),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── ÚLTIMA DESCRIPCIÓN ──
                  Semantics(
                    label: 'Última descripción del entorno: $descripcion',
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFFAFA9EC), width: 0.5),
                      ),
                      child: ExcludeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Última descripción',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF534AB7),
                                    fontWeight: FontWeight.w500)),
                            const SizedBox(height: 8),
                            Text(descripcion,
                                style: const TextStyle(
                                    fontSize: 17,
                                    color: Color(0xFF26215C),
                                    height: 1.6)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // ── CÁMARA ──
                  if (_isSystemActive && _latestImageBytes != null)
                    Semantics(
                      label: 'Captura de Cámara',
                      child: Container(
                        margin: const EdgeInsets.only(top: 8, bottom: 16),
                        width: double.infinity,
                        clipBehavior: Clip.hardEdge,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFAFA9EC), width: 0.5),
                        ),
                        child: Image.memory(
                          _latestImageBytes!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => const Padding(
                            padding: EdgeInsets.all(24.0),
                            child: Icon(Icons.broken_image_rounded, size: 48, color: Colors.grey),
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      margin: const EdgeInsets.only(top: 8, bottom: 16),
                      width: double.infinity,
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFAFA9EC), width: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        color: Colors.white,
                      ),
                      child: Text(
                        _isSystemActive 
                            ? "Esperando que el dispositivo envíe una foto..." 
                            : "Enciende el sistema para ver la cámara.",
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFF888780), fontSize: 16),
                      ),
                    ),

                  Semantics(
                    label: reproduciendo && indiceReproduciendo == null
                        ? 'Pausar descripción'
                        : 'Reproducir descripción',
                    hint: 'Doble toque para reproducir o pausar',
                    button: true,
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton.icon(
                        onPressed: reproduciendo && indiceReproduciendo == null
                            ? _pausar
                            : () => _reproducir(descripcion),
                        icon: Icon(
                          reproduciendo && indiceReproduciendo == null
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 28,
                        ),
                        label: Text(
                          reproduciendo && indiceReproduciendo == null
                              ? 'Pausar'
                              : 'Reproducir descripción',
                          style: const TextStyle(fontSize: 18),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF3C3489),
                          foregroundColor: const Color(0xFFEEEDFE),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── HISTORIAL ──
                  ExcludeSemantics(
                    child: const Text('Últimas 10 descripciones',
                        style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF534AB7),
                            fontWeight: FontWeight.w500)),
                  ),
                  const SizedBox(height: 10),

                  if (cargandoHistorial)
                    const Center(
                      child:
                          CircularProgressIndicator(color: Color(0xFF534AB7)),
                    )
                  else if (historial.isEmpty)
                    Semantics(
                      label: 'Sin descripciones guardadas aún',
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          'Aún no hay descripciones guardadas.',
                          style:
                              TextStyle(fontSize: 16, color: Color(0xFF888780)),
                        ),
                      ),
                    )
                  else
                    ...historial.asMap().entries.map((entry) {
                      final i = entry.key;
                      final texto = entry.value;
                      final esteReproduciendo =
                          reproduciendo && indiceReproduciendo == i;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                label: 'Descripción ${i + 1}: $texto',
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: esteReproduciendo
                                          ? const Color(0xFF7F77DD)
                                          : const Color(0xFFAFA9EC),
                                      width: esteReproduciendo ? 1.5 : 0.5,
                                    ),
                                  ),
                                  child: ExcludeSemantics(
                                    child: Text(texto,
                                        style: const TextStyle(
                                            fontSize: 15,
                                            color: Color(0xFF26215C),
                                            height: 1.5),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Semantics(
                              label: esteReproduciendo
                                  ? 'Pausar descripción ${i + 1}'
                                  : 'Reproducir descripción ${i + 1}',
                              hint: 'Doble toque para reproducir o pausar',
                              button: true,
                              child: IconButton(
                                onPressed: esteReproduciendo
                                    ? _pausar
                                    : () => _reproducir(texto, indice: i),
                                icon: Icon(
                                  esteReproduciendo
                                      ? Icons.pause_circle_rounded
                                      : Icons.play_circle_rounded,
                                  color: const Color(0xFF534AB7),
                                  size: 36,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  const SizedBox(height: 32),

                  // ── CERRAR SESIÓN ──
                  Semantics(
                    label: 'Cerrar sesión',
                    hint: 'Doble toque para cerrar sesión',
                    button: true,
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: cerrarSesion,
                        icon: const Icon(Icons.logout_rounded,
                            color: Color(0xFF534AB7)),
                        label: const Text('Cerrar sesión',
                            style: TextStyle(
                                fontSize: 16, color: Color(0xFF534AB7))),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                              color: Color(0xFFAFA9EC), width: 0.5),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── WIDGETS AUXILIARES ───────────────────────────────────────────────────────

class _BarraOndas extends StatelessWidget {
  final double height;
  const _BarraOndas({required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 4,
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: const Color(0xFF7F77DD),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

// ─── PAINTERS ────────────────────────────────────────────────────────────────

class EyePainter extends CustomPainter {
  final double pulseValue;
  final double scaleY;

  EyePainter({required this.pulseValue, required this.scaleY});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (int i = 0; i < 3; i++) {
      final progress = (pulseValue + i * 0.4) % 1.0;
      final radius = 30.0 + progress * 25;
      final opacity = (1 - progress) * 0.6;
      canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = const Color(0xFF7F77DD).withValues(alpha: opacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
    }
    canvas.drawCircle(center, 36, Paint()..color = const Color(0xFFEEEDFE));
    canvas.drawCircle(
        center,
        36,
        Paint()
          ..color = const Color(0xFFAFA9EC)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.5);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1.0, scaleY);
    canvas.translate(-center.dx, -center.dy);
    final eyePath = Path()
      ..moveTo(center.dx - 22, center.dy)
      ..quadraticBezierTo(center.dx, center.dy - 16, center.dx + 22, center.dy)
      ..quadraticBezierTo(center.dx, center.dy + 16, center.dx - 22, center.dy);
    canvas.drawPath(eyePath, Paint()..color = Colors.white);
    canvas.drawCircle(center, 18, Paint()..color = const Color(0xFF534AB7));
    canvas.drawCircle(center, 10, Paint()..color = const Color(0xFF26215C));
    canvas.drawCircle(Offset(center.dx + 5, center.dy - 5), 3.5,
        Paint()..color = Colors.white.withValues(alpha: 0.7));
    canvas.restore();
    final rayPaint = Paint()
      ..color = const Color(0xFFAFA9EC)
      ..strokeWidth = 0.5;
    canvas.drawLine(Offset(center.dx - 36, center.dy),
        Offset(center.dx - 51, center.dy - 7), rayPaint);
    canvas.drawLine(Offset(center.dx - 36, center.dy),
        Offset(center.dx - 53, center.dy), rayPaint);
    canvas.drawLine(Offset(center.dx - 36, center.dy),
        Offset(center.dx - 51, center.dy + 7), rayPaint);
    canvas.drawLine(Offset(center.dx + 36, center.dy),
        Offset(center.dx + 51, center.dy - 7), rayPaint);
    canvas.drawLine(Offset(center.dx + 36, center.dy),
        Offset(center.dx + 53, center.dy), rayPaint);
    canvas.drawLine(Offset(center.dx + 36, center.dy),
        Offset(center.dx + 51, center.dy + 7), rayPaint);
  }

  @override
  bool shouldRepaint(EyePainter old) => true;
}
