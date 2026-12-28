import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../acceso.dart';
import '../errores.dart';
import '../motor.dart';
import '../sesion.dart';

/// Texto apto para la persona a partir de cualquier error.
String textoDeError(Object e) => e is ApiError ? e.mensaje : 'Ocurrió un error inesperado.';

void _aviso(BuildContext context, String texto) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(texto)));

/// Verificación en dos pasos al entrar. Devuelve true si quedó adentro, false si se canceló.
/// Métodos: app autenticadora, SMS, correo y código de respaldo («Aprobar en la app» no sirve para entrar a la propia app).
Future<bool> pedirSegundoFactor(BuildContext context, ControladorAcceso acceso, SegundoFactorRequerido sf) async {
  const nombres = {'app': 'App autenticadora', 'sms': 'Código por SMS', 'correo': 'Código al correo', 'respaldo': 'Código de respaldo'};
  final metodos = sf.metodos.where(nombres.containsKey).toList();
  if (metodos.isEmpty) return false;
  var tipo = metodos.first;
  final codigo = TextEditingController();
  String? aviso;
  var enviado = false, ocupado = false;

  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      final porEnvio = tipo == 'sms' || tipo == 'correo';
      Future<void> correr(Future<void> Function() f) async {
        set(() {
          ocupado = true;
          aviso = null;
        });
        try {
          await f();
        } catch (e) {
          set(() => aviso = textoDeError(e));
        } finally {
          if (ctx.mounted) set(() => ocupado = false);
        }
      }

      return AlertDialog(
        title: const Text('Verificación en dos pasos'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (metodos.length > 1)
              DropdownButtonFormField<String>(
                initialValue: tipo,
                decoration: const InputDecoration(labelText: 'Método'),
                items: [for (final m in metodos) DropdownMenuItem(value: m, child: Text(nombres[m]!))],
                onChanged: ocupado ? null : (v) => set(() {
                  tipo = v!;
                  enviado = false;
                  aviso = null;
                }),
              ),
            if (sf.detalle[tipo] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(sf.detalle[tipo]!)),
            if (porEnvio && !enviado)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton(
                  onPressed: ocupado ? null : () => correr(() async {
                    final destino = await acceso.enviarSegundoFactor(sf.desafio, tipo);
                    set(() {
                      enviado = true;
                      aviso = 'Enviamos un código a $destino.';
                    });
                  }),
                  child: const Text('Enviarme el código'),
                ),
              ),
            if (!porEnvio || enviado)
              TextField(
                controller: codigo,
                autofocus: true,
                keyboardType: tipo == 'respaldo' ? TextInputType.text : TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                decoration: InputDecoration(labelText: tipo == 'respaldo' ? 'Código de respaldo' : 'Código'),
              ),
            if (aviso != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(aviso!, style: TextStyle(color: Theme.of(ctx).colorScheme.primary))),
          ]),
        ),
        actions: [
          TextButton(onPressed: ocupado ? null : () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: ocupado || (porEnvio && !enviado)
                ? null
                : () => correr(() async {
                      await acceso.verificarSegundoFactor(sf.desafio, tipo, codigo.text);
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    }),
            child: const Text('Verificar'),
          ),
        ],
      );
    }),
  );
  codigo.dispose();
  return ok == true;
}

/// Después de entrar con otro método: ofrece activar la huella (una vez; si dice que no, no se vuelve a preguntar en este equipo).
Future<void> ofrecerHuella(BuildContext context, Motor motor, {required String nombreEquipo}) async {
  final a = motor.acceso;
  if (!a.ultimos.biometria || await a.biometria.activa() || await motor.sesion.almacen.leer('motor_huella_no_preguntar') == 'si') return;
  if (!await a.biometria.disponible() || !context.mounted) return;
  final si = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Entrar con huella o rostro'),
      content: const Text('¿Quieres entrar la próxima vez con tu huella o tu rostro, sin escribir la contraseña?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No, gracias')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Activar')),
      ],
    ),
  );
  if (si != true) {
    await motor.sesion.almacen.escribir('motor_huella_no_preguntar', 'si');
    return;
  }
  try {
    if (await a.activarHuella(nombreEquipo: nombreEquipo) && context.mounted) _aviso(context, 'Listo: la próxima vez puedes entrar con tu huella o tu rostro.');
  } catch (e) {
    if (context.mounted) _aviso(context, textoDeError(e));
  }
}

/// «Autorizar equipo»: lee el QR de la web o del escritorio, muestra desde dónde piden entrar y lo aprueba o rechaza.
Future<void> autorizarEquipo(BuildContext context, Motor motor) async {
  final texto = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const PantallaEscanearQr()));
  if (texto == null || !context.mounted) return;
  final a = motor.acceso;
  if (!a.qrEsDeEstaInstancia(texto)) {
    _aviso(context, 'Ese código no es de ingreso a esta empresa.');
    return;
  }
  try {
    final q = await a.consultarQr(texto);
    if (!context.mounted) return;
    final lugar = q.canal == 'escritorio' ? 'la aplicación de escritorio' : 'la web';
    final aprobar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Autorizar este ingreso?'),
        content: Text('Se pide entrar con tu cuenta en $lugar.\n\n${q.agente}${q.ip.isNotEmpty ? '\nIP ${q.ip}' : ''}\n\nSi no fuiste tú, recházalo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Rechazar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Autorizar')),
        ],
      ),
    );
    if (aprobar == null) return;
    await a.responderQr(texto, aprobar);
    if (context.mounted) _aviso(context, aprobar ? 'Autorizado: el otro equipo ya entró.' : 'Ingreso rechazado.');
  } catch (e) {
    if (context.mounted) _aviso(context, textoDeError(e));
  }
}

bool _mostrandoAprobacion = false;

/// «Aprobar en la app»: si la web pide aprobar un ingreso, pregunta si fue la persona y le pide elegir el número que ve en la pantalla
/// (uno equivocado la rechaza). Con huella disponible, se confirma también con ella. La app lo llama cada pocos segundos con sesión
/// y al volver a primer plano. Sin red no hace nada.
Future<void> revisarAprobaciones(BuildContext context, Motor motor) async {
  if (_mostrandoAprobacion || !motor.sesion.autenticada) return;
  final a = motor.acceso;
  final List<SolicitudAprobacion> pendientes;
  try {
    pendientes = await a.aprobacionesPendientes();
  } catch (_) {
    return;
  }
  if (pendientes.isEmpty || !context.mounted) return;
  final s = pendientes.first;
  _mostrandoAprobacion = true;
  try {
    final que = s.proposito == 'activar' ? 'activar «Aprobar en la app» en tu perfil' : 'entrar con tu cuenta en la web';
    final elegido = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eres tú?'),
        content: Text('Se pide $que.\n\n${s.agente}${s.ip.isNotEmpty ? '\nIP ${s.ip}' : ''}\n\nElige el número que ves en la pantalla. Si no fuiste tú, toca «No fui yo».'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, -1), child: const Text('No fui yo')),
          for (final n in s.opciones)
            FilledButton.tonal(onPressed: () => Navigator.pop(ctx, n), child: Text('$n', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (elegido == null) return;
    final aprobar = elegido > 0;
    if (aprobar && await a.biometria.disponible() && !await a.biometria.comprobar('Confirma que eres tú para aprobar el ingreso')) {
      if (context.mounted) _aviso(context, 'No se confirmó la huella o el rostro. No se aprobó.');
      return;
    }
    await a.responderAprobacion(s.id, aprobar, numero: aprobar ? elegido : null);
    if (context.mounted) _aviso(context, aprobar ? 'Aprobado.' : 'Rechazado. Si no fuiste tú, cambia tu contraseña.');
  } catch (e) {
    if (context.mounted) _aviso(context, textoDeError(e));
  } finally {
    _mostrandoAprobacion = false;
  }
}

/// La cámara lee el QR que muestra la web o el escritorio en su ingreso. Devuelve el texto leído (o null si se cierra).
/// La app Android declara el permiso `CAMERA`.
class PantallaEscanearQr extends StatefulWidget {
  const PantallaEscanearQr({super.key});

  @override
  State<PantallaEscanearQr> createState() => _PantallaEscanearQrState();
}

class _PantallaEscanearQrState extends State<PantallaEscanearQr> {
  final _camara = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _leido = false;

  @override
  void dispose() {
    _camara.dispose();
    super.dispose();
  }

  void _detectar(BarcodeCapture c) {
    if (_leido) return;
    final texto = c.barcodes.map((b) => b.rawValue).firstWhere((v) => v != null && v.isNotEmpty, orElse: () => null);
    if (texto == null) return;
    _leido = true;
    Navigator.pop(context, texto);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Autorizar equipo')),
        body: Stack(children: [
          MobileScanner(controller: _camara, onDetect: _detectar),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              color: Colors.black54,
              padding: const EdgeInsets.all(16),
              child: const Text('Apunta al código QR que aparece en la pantalla de ingreso del computador.',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 14)),
            ),
          ),
        ]),
      );
}
