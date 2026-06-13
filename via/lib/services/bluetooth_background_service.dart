import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_tts/flutter_tts.dart';

Future<void> initializeVIABackgroundService() async {
  final service = FlutterBackgroundService();

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStartService, 
      autoStart: false,        
      isForegroundMode: true,
      notificationChannelId: 'via_bg_channel',
      initialNotificationTitle: 'V.I.A. Activo',
      initialNotificationContent: 'Conectado al dispositivo en segundo plano...',
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: onStartService,
      onBackground: (instance) async => true,
    ),
  );
}

@pragma('vm:entry-point')
void onStartService(ServiceInstance service) async {
  FlutterTts flutterTts = FlutterTts();
  BluetoothConnection? connection;
  List<int> buffer = [];
  
  // Variable para evitar alertas repetitivas en exceso (Cooldown de 1.5 segundos entre pitidos)
  DateTime ultimaAlertaLaser = DateTime.now().subtract(const Duration(seconds: 2));

  await flutterTts.setLanguage("es-CL"); 
  await flutterTts.setSpeechRate(0.5);

  try {
    print("Buscando dispositivos vinculados...");
    List<BluetoothDevice> devices = await FlutterBluetoothSerial.instance.getBondedDevices();
    
    BluetoothDevice? esp32device = devices.firstWhere(
      (d) => d.name == "ESP32CAM-VIA",
      orElse: () => throw Exception("ESP32CAM-VIA no está emparejado."),
    );

    print("Conectando a ${esp32device.name}...");
    connection = await BluetoothConnection.toAddress(esp32device.address);
    print("¡Conectado por Bluetooth!");

    connection.input?.listen((Uint8List data) async {
      buffer.addAll(data);
      String currentStreamText = String.fromCharCodes(buffer);

      // --- 1. PROCESAR SENSOR LÁSER (CON CORRECCIÓN A METROS Y ALERTA) ---
      if (currentStreamText.contains("VL53L0X:") && currentStreamText.contains("\n")) {
        int startIndex = currentStreamText.indexOf("VL53L0X:");
        int endIndex = currentStreamText.indexOf("\n", startIndex);
        
        if (endIndex != -1) {
          String sensorLine = currentStreamText.substring(startIndex, endIndex).trim();
          String distanceStr = sensorLine.split(":")[1];
          
          // Validar que el sensor no esté fuera de rango antes de calcular
          if (distanceStr != "OUT_OF_RANGE") {
            int distanceMm = int.parse(distanceStr);
            
            // CONVERSIÓN: De Milímetros a Metros
            double distanceMetros = distanceMm / 1000.0;
            print("[VIA-Laser] Distancia: ${distanceMetros.toStringAsFixed(2)} metros");

            // CONDICIÓN: Si está a menos de 2.5 metros (puedes cambiar a 3.0 si prefieres)
            if (distanceMetros < 2.5) {
              DateTime ahora = DateTime.now();
              
              // Validar que haya pasado un tiempo prudente desde el último pitido
              if (ahora.difference(ultimaAlertaLaser).inMilliseconds > 1500) {
                ultimaAlertaLaser = ahora;
                
                print("[VIA-Alerta] ¡Obstáculo de proximidad detectado!");
                
                // Opción A: Emitir un sonido de alerta corto y rápido (Beep)
                // Usamos el motor de TTS para enviar un tono de aviso inmediato por los audífonos
                await flutterTts.speak("¡Cuidado!"); 
                
                // NOTA EXTRA: Si prefieres un "BEEP" puro en lugar de la palabra "Cuidado", 
                // puedes usar el paquete 'flutter_beep' en el pubspec y llamarlo aquí como: FlutterBeep.beep();
              }
            }
          }
          
          buffer.removeRange(0, endIndex + 1);
        }
      }

      // --- 2. PROCESAR CAPTURA DE FOTO (VÍA VERCEL) ---
      if (currentStreamText.contains("IMAGE_START:") && currentStreamText.contains("IMAGE_END")) {
        print("[VIA-Camera] Recibiendo foto...");

        int startTagIdx = currentStreamText.indexOf("IMAGE_START:");
        int endLineOfStartTag = currentStreamText.indexOf("\n", startTagIdx);
        
        String sizeStr = currentStreamText.substring(startTagIdx + 12, endLineOfStartTag).trim();
        int imageExpectedSize = int.parse(sizeStr);
        int imageBytesStartBytes = endLineOfStartTag + 1;
        
        if (buffer.length >= imageBytesStartBytes + imageExpectedSize) {
          List<int> imageBytes = buffer.sublist(imageBytesStartBytes, imageBytesStartBytes + imageExpectedSize);

          print("[VIA-Cloud] Reenviando a Vercel...");
          await enviarFotoAlBackend(imageBytes, flutterTts);

          int endTagIdx = currentStreamText.indexOf("IMAGE_END");
          int endLineOfEndTag = currentStreamText.indexOf("\n", endTagIdx);
          buffer.removeRange(0, endLineOfEndTag + 1);
        }
      }
    }).onDone(() {
      print("Conexión cerrada.");
    });

  } catch (e) {
    print("Error en servicio VIA: $e");
    await flutterTts.speak("Desconectado.");
  }
}

Future<void> enviarFotoAlBackend(List<int> bytes, FlutterTts tts) async {
  try {
    //CAMBIAR URL
    var url = Uri.parse('https://TU-BACKEND-EN-VERCEL.vercel.app/upload'); 
    var response = await http.post(
      url,
      headers: {"Content-Type": "application/octet-stream"},
      body: bytes,
    );

    if (response.statusCode == 200) {
      String descripcionDeIA = response.body;
      print("OpenAI dice: $descripcionDeIA");
      await tts.speak(descripcionDeIA); 
    }
  } catch (e) {
    print("Error de red: $e");
  }
}