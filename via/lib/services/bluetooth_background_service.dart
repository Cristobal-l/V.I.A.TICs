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
      initialNotificationTitle: 'V.I.A. Activo',
      initialNotificationContent:
          'Conectado al dispositivo en segundo plano...',
      foregroundServiceTypes: [AndroidForegroundType.connectedDevice],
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
  service.on('stopService').listen((event) {
    service.stopSelf();
  });
  FlutterTts flutterTts = FlutterTts();
  BluetoothConnection? connection;
  List<int> buffer = [];

  // Variable para evitar alertas repetitivas en exceso (Cooldown de 1.5 segundos entre pitidos)
  DateTime ultimaAlertaLaser =
      DateTime.now().subtract(const Duration(seconds: 2));

  await flutterTts.setLanguage("es-CL");
  await flutterTts.setSpeechRate(0.5);

  service.on('startConnection').listen((event) async {
    if (event == null || event['address'] == null) return;
    String address = event['address'];

    try {
      print("Conectando a ESP32 ($address)...");
      connection = await BluetoothConnection.toAddress(address);
      print("¡Conectado por Bluetooth!");
      
      // Avisar en voz alta al usuario que la conexión física fue un éxito
      await flutterTts.speak("Dispositivo vinculado y conectado con éxito.");

      // ENVIAR HEARTBEAT PARA QUE LA UI SEPA QUE ESTÁ CONECTADO
    try {
      await http.post(
        Uri.parse('https://app-2vbb.onrender.com/esp32/heartbeat'),
        headers: {"Content-Type": "application/json"},
        body: '{"bateria": 100}',
      );
    } catch (e) {
      print("Error enviando heartbeat: $e");
    }

    connection?.input?.listen((Uint8List data) async {
      buffer.addAll(data);
      String currentStreamText = String.fromCharCodes(buffer);

      // --- 1. PROCESAR SENSOR LÁSER (CON CORRECCIÓN A METROS Y ALERTA) ---
      if (currentStreamText.contains("VL53L0X:") &&
          currentStreamText.contains("\n")) {
        int startIndex = currentStreamText.indexOf("VL53L0X:");
        int endIndex = currentStreamText.indexOf("\n", startIndex);

        if (endIndex != -1) {
          String sensorLine =
              currentStreamText.substring(startIndex, endIndex).trim();
          String distanceStr = sensorLine.split(":")[1];

          // Validar que el sensor no esté fuera de rango antes de calcular
          if (distanceStr != "OUT_OF_RANGE") {
            int distanceMm = int.parse(distanceStr);

            double distanceMetros = distanceMm / 1000.0;
            String distanciaFormateada = distanceMetros.toStringAsFixed(2);
            print("[VIA-Laser] Distancia: $distanciaFormateada metros");
            
            // Enviar la distancia a la interfaz de usuario
            service.invoke("onSensorData", {"distancia": distanciaFormateada});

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
      if (currentStreamText.contains("IMAGE_START:") &&
          currentStreamText.contains("IMAGE_END")) {
        print("[VIA-Camera] Recibiendo foto...");

        int startTagIdx = currentStreamText.indexOf("IMAGE_START:");
        int endLineOfStartTag = currentStreamText.indexOf("\n", startTagIdx);

        String sizeStr = currentStreamText
            .substring(startTagIdx + 12, endLineOfStartTag)
            .trim();
        int imageExpectedSize = int.parse(sizeStr);
        int imageBytesStartBytes = endLineOfStartTag + 1;

        if (buffer.length >= imageBytesStartBytes + imageExpectedSize) {
          List<int> imageBytes = buffer.sublist(
              imageBytesStartBytes, imageBytesStartBytes + imageExpectedSize);

          print("[VIA-Frontend] Enviando foto a la UI...");
          service.invoke("onPhotoReceived", {
            "imageBytes": imageBytes
          });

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
    service.invoke("onError", {"message": e.toString()});
    await flutterTts.speak("Desconectado.");
  }
  });
}
