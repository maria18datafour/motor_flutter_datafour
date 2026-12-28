import 'package:datafour_motor/datafour_motor.dart';
import 'package:flutter/material.dart';

/// Ejemplo mínimo del motor: entra con lo que la instancia tenga encendido, muestra quién entró y una petición firmada (`GET /me`).
///
///     flutter run --dart-define=API_URL=http://10.0.2.2 --dart-define=API_DOMINIO=datafour.local
final motor = Motor(MotorConfig.entorno(appId: 'ejemplo', version: '0.2.0', redirectMicrosoft: 'co.datafour.motorejemplo.auth://oauth'));

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await motor.sesion.restaurar();
  runApp(const AppEjemplo());
}

class AppEjemplo extends StatelessWidget {
  const AppEjemplo({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Motor DataFour',
        theme: ThemeData(colorSchemeSeed: const Color(0xFF0B4A8F)),
        home: ListenableBuilder(
          listenable: motor.sesion,
          builder: (context, _) => motor.sesion.autenticada
              ? const Inicio()
              : PantallaAcceso(
                  motor: motor,
                  marca: const MarcaApp(nombre: 'Motor DataFour', subtitulo: 'Ejemplo de acceso', logo: Icon(Icons.lock_person, size: 56)),
                  alEntrar: () => ofrecerHuella(context, motor, nombreEquipo: 'Celular de prueba'),
                ),
        ),
      );
}

class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  String _me = 'Cargando…';

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = (await motor.cliente.get('/me')) as Map;
      if (mounted) setState(() => _me = 'GET /me firmado: ${r['usuario']?['nombre'] ?? '?'}');
    } catch (e) {
      if (mounted) setState(() => _me = textoDeError(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Hola, ${motor.sesion.usuario?.nombre ?? ''}'), actions: [
          IconButton(tooltip: 'Autorizar equipo', icon: const Icon(Icons.qr_code_scanner), onPressed: () => autorizarEquipo(context, motor)),
          IconButton(tooltip: 'Salir', icon: const Icon(Icons.logout), onPressed: motor.sesion.salir),
        ]),
        body: Padding(padding: const EdgeInsets.all(24), child: Text(_me)),
      );
}
