import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../acceso.dart';
import '../errores.dart';
import '../motor.dart';
import '../sesion.dart';
import 'dialogos.dart';

/// Lo que cambia de una app a otra en la pantalla de acceso. Los colores salen del `Theme` de la app.
class MarcaApp {
  const MarcaApp({required this.nombre, this.subtitulo = '', this.logo, this.cabecera});

  final String nombre;

  /// Bajo «Iniciar sesión». Vacío, dice «Hola. Ingresa a tu cuenta de …» con el [nombre].
  final String subtitulo;

  /// Logo de la portada por defecto (p. ej. `Image.asset(...)`), en un círculo blanco sobre el color de la app.
  final Widget? logo;

  /// Portada de arriba (ilustración o foto, p. ej. `Image.asset(..., fit: BoxFit.cover)`): ~40 % de la pantalla y detrás de la
  /// barra de estado (iconos blancos). Sin ella: degradado del color de la app con el logo y el nombre.
  final Widget? cabecera;
}

enum _Modo { clave, codigo, celular }

/// Cuánto se monta la tarjeta del formulario sobre la portada (la portada sigue detrás de sus esquinas redondas).
const double _solape = 36;

/// Pantalla de acceso por defecto: portada arriba y tarjeta redondeada con el formulario. Muestra SOLO lo que el servidor tiene
/// encendido para el canal (contraseña, código al correo, celular, huella, Google, Microsoft): las otras formas de entrar van como
/// círculos bajo «o». Resuelve el segundo factor. Al entrar no navega: la app escucha `motor.sesion` y cambia de pantalla. Una app
/// con su propio diseño no la usa y llama directo a `motor.acceso`.
class PantallaAcceso extends StatefulWidget {
  const PantallaAcceso({required this.motor, required this.marca, this.aviso, this.alOlvido, this.alEntrar, super.key});

  final Motor motor;
  final MarcaApp marca;

  /// Mensaje arriba del formulario (sesión vencida, app desactualizada…).
  final String? aviso;

  /// «¿Olvidaste tu contraseña?» (p. ej. abrir `<url>/recuperar-acceso`). Sin esto no se muestra.
  final VoidCallback? alOlvido;

  /// Después de entrar con un método que no es la huella (p. ej. para [ofrecerHuella]).
  final VoidCallback? alEntrar;

  @override
  State<PantallaAcceso> createState() => _PantallaAccesoState();
}

class _PantallaAccesoState extends State<PantallaAcceso> {
  final _usuario = TextEditingController(), _clave = TextEditingController(), _dato = TextEditingController(), _codigo = TextEditingController();
  MetodosAcceso _m = MetodosAcceso.porDefecto;
  bool _cargando = true, _ocupado = false, _ver = false, _enviado = false, _huella = false;
  _Modo _modo = _Modo.clave;
  String? _mensaje;
  bool _esError = false;

  ControladorAcceso get _a => widget.motor.acceso;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final m = await _a.metodos();
    final h = await _a.huellaLista();
    if (!mounted) return;
    setState(() {
      _m = m;
      _huella = h;
      _cargando = false;
      _modo = m.clave ? _Modo.clave : m.codigoCorreo ? _Modo.codigo : m.celular ? _Modo.celular : _Modo.clave;
    });
  }

  @override
  void dispose() {
    for (final c in [_usuario, _clave, _dato, _codigo]) {
      c.dispose();
    }
    super.dispose();
  }

  void _decir(String texto, {bool error = false}) => setState(() {
        _mensaje = texto;
        _esError = error;
      });

  /// Corre una acción con los botones ocupados. Resuelve el segundo factor y muestra los errores (las reglas como información).
  Future<void> _correr(Future<void> Function() accion, {bool avisarEntrada = true}) async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _mensaje = null;
    });
    try {
      await accion();
      if (avisarEntrada && widget.motor.sesion.autenticada) widget.alEntrar?.call();
    } on SegundoFactorRequerido catch (sf) {
      if (mounted && await pedirSegundoFactor(context, _a, sf) && avisarEntrada) widget.alEntrar?.call();
    } on ApiError catch (e) {
      if (mounted) _decir(e.mensaje, error: !e.esInformacion);
    } catch (e) {
      if (mounted) _decir(textoDeError(e), error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _cambiar(_Modo m) => setState(() {
        _modo = m;
        _enviado = false;
        _mensaje = null;
        _codigo.clear();
      });

  void _entrarClave() {
    if (_usuario.text.trim().isEmpty || _clave.text.isEmpty) return _decir('Escribe tu usuario y tu contraseña.');
    _correr(() => _a.entrar(_usuario.text, _clave.text));
  }

  void _pedirCodigo() {
    final dato = _dato.text.trim();
    if (dato.isEmpty) return _decir(_modo == _Modo.celular ? 'Escribe tu celular.' : 'Escribe tu correo o documento.');
    _correr(() async {
      final min = _modo == _Modo.celular ? await _a.pedirCodigoCelular(dato) : await _a.pedirCodigoCorreo(dato);
      setState(() => _enviado = true);
      _decir(_modo == _Modo.celular
          ? 'Si el celular está confirmado en una cuenta, te enviamos un código. Vence en $min minutos.'
          : 'Si el usuario existe, te enviamos un código a su correo. Vence en $min minutos.');
    });
  }

  void _entrarCodigo() {
    final k = _codigo.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(k)) return _decir('El código tiene 6 dígitos.');
    _correr(() => _modo == _Modo.celular ? _a.entrarConCelular(_dato.text, k) : _a.entrarConCodigo(_dato.text, k));
  }

  /// Campo tipo píldora, relleno y sin borde; el nombre va dentro y se oculta al escribir (sigue siendo la etiqueta para lectores).
  InputDecoration _deco(String etiqueta, IconData icono, {Widget? sufijo}) {
    final e = Theme.of(context).colorScheme;
    final pildora = OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none);
    return InputDecoration(
      labelText: etiqueta,
      floatingLabelBehavior: FloatingLabelBehavior.never,
      prefixIcon: Icon(icono, size: 20),
      suffixIcon: sufijo,
      filled: true,
      fillColor: e.surfaceContainerHigh,
      border: pildora,
      enabledBorder: pildora,
      disabledBorder: pildora,
      focusedBorder: pildora.copyWith(borderSide: BorderSide(color: e.primary, width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      counterText: '',
    );
  }

  /// Botón principal: píldora oscura (`inverseSurface`, negro en tema claro).
  Widget _boton(String texto, VoidCallback alTocar) {
    final e = Theme.of(context).colorScheme;
    return FilledButton(
      onPressed: _ocupado ? null : alTocar,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: const StadiumBorder(),
        backgroundColor: e.inverseSurface,
        foregroundColor: e.onInverseSurface,
        disabledBackgroundColor: e.inverseSurface.withValues(alpha: .7),
        disabledForegroundColor: e.onInverseSurface,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      child: _ocupado ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: e.onInverseSurface)) : Text(texto),
    );
  }

  List<Widget> _formulario() {
    if (_modo == _Modo.clave) {
      return [
        TextField(
          controller: _usuario,
          enabled: !_ocupado,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.username],
          autocorrect: false,
          decoration: _deco(_m.etiquetaUsuario, _m.claveDocumento ? Icons.person_outline : Icons.alternate_email),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _clave,
          enabled: !_ocupado,
          obscureText: !_ver,
          autofillHints: const [AutofillHints.password],
          onSubmitted: (_) => _entrarClave(),
          decoration: _deco('Contraseña', Icons.shield_outlined,
              sufijo: IconButton(
                icon: Icon(_ver ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                tooltip: _ver ? 'Ocultar' : 'Mostrar',
                onPressed: () => setState(() => _ver = !_ver),
              )),
        ),
        if (widget.alOlvido != null)
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _ocupado ? null : widget.alOlvido, child: const Text('¿Olvidaste tu contraseña?')))
        else
          const SizedBox(height: 14),
        const SizedBox(height: 6),
        _boton('Entrar', _entrarClave),
      ];
    }
    final celular = _modo == _Modo.celular;
    return [
      TextField(
        controller: _dato,
        enabled: !_ocupado && !_enviado,
        keyboardType: celular ? TextInputType.phone : TextInputType.emailAddress,
        autofillHints: [celular ? AutofillHints.telephoneNumber : AutofillHints.username],
        decoration: _deco(celular ? 'Celular' : _m.etiquetaUsuario, celular ? Icons.phone_android : Icons.person_outline),
      ),
      if (_enviado) ...[
        const SizedBox(height: 14),
        TextField(
          controller: _codigo,
          enabled: !_ocupado,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          autofillHints: const [AutofillHints.oneTimeCode],
          onSubmitted: (_) => _entrarCodigo(),
          decoration: _deco('Código de 6 dígitos', Icons.pin_outlined),
        ),
      ],
      const SizedBox(height: 20),
      _enviado ? _boton('Entrar', _entrarCodigo) : _boton('Enviarme el código', _pedirCodigo),
      if (_enviado) TextButton(onPressed: _ocupado ? null : () => _cambiar(_modo), child: const Text('No me llegó: pedir otro')),
    ];
  }

  /// Las otras formas de entrar encendidas en el servidor (distintas de la actual), como círculos.
  List<Widget> _otrasFormas() {
    final google = _m.google.usable, microsoft = _m.microsoft.usable && widget.motor.config.redirectMicrosoft.isNotEmpty;
    return [
      if (_m.clave && _modo != _Modo.clave) _circulo('Contraseña', const Icon(Icons.password), () => _cambiar(_Modo.clave)),
      if (_m.codigoCorreo && _modo != _Modo.codigo) _circulo('Código', const Icon(Icons.mark_email_unread_outlined), () => _cambiar(_Modo.codigo)),
      if (_m.celular && _modo != _Modo.celular) _circulo('Celular', const Icon(Icons.phone_android), () => _cambiar(_Modo.celular)),
      if (_huella) _circulo('Huella', const Icon(Icons.fingerprint), () => _correr(() async => _a.entrarConHuella(), avisarEntrada: false)),
      if (google)
        _circulo('Google', const CustomPaint(size: Size.square(22), painter: _Logo(google: true)), () => _correr(() async => _a.entrarConProveedor('google'))),
      if (microsoft)
        _circulo('Microsoft', const CustomPaint(size: Size.square(20), painter: _Logo(google: false)),
            () => _correr(() async => _a.entrarConProveedor('microsoft'))),
    ];
  }

  /// Un círculo con su nombre debajo; todo el bloque es el botón.
  Widget _circulo(String nombre, Widget icono, VoidCallback alTocar) {
    final e = Theme.of(context).colorScheme;
    return TextButton(
      onPressed: _ocupado ? null : alTocar,
      style: TextButton.styleFrom(
        foregroundColor: e.onSurfaceVariant,
        minimumSize: const Size(72, 0),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: e.surface, border: Border.all(color: e.outlineVariant)),
          child: IconTheme(data: IconThemeData(color: e.onSurface, size: 24), child: icono),
        ),
        const SizedBox(height: 6),
        Text(nombre, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
      ]),
    );
  }

  /// Portada sin [MarcaApp.cabecera]: degradado del color de la app con el logo y el nombre.
  Widget _portada(ColorScheme e, MarcaApp marca) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [e.primary, Color.lerp(e.primary, Colors.black, .5)!]),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, _solape + 12),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (marca.logo != null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: e.surface, shape: BoxShape.circle),
                      child: IconTheme(data: IconThemeData(color: e.primary, size: 48), child: marca.logo!),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Text(marca.nombre, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final e = Theme.of(context).colorScheme;
    final marca = widget.marca;
    final configurado = widget.motor.config.configurado;
    final altoPortada = (MediaQuery.sizeOf(context).height * .38).clamp(200.0, 380.0);
    final otras = configurado && !_cargando ? _otrasFormas() : const <Widget>[];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: e.surface,
        body: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Stack(children: [
            Positioned(top: 0, left: 0, right: 0, height: altoPortada + _solape, child: marca.cabecera ?? _portada(e, marca)),
            Container(
              margin: EdgeInsets.only(top: altoPortada),
              padding: EdgeInsets.fromLTRB(24, 28, 24, 24 + MediaQuery.paddingOf(context).bottom),
              decoration: BoxDecoration(color: e.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('Iniciar sesión', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(marca.subtitulo.isNotEmpty ? marca.subtitulo : 'Hola. Ingresa a tu cuenta de ${marca.nombre}.',
                        textAlign: TextAlign.center, style: TextStyle(color: e.onSurfaceVariant)),
                    const SizedBox(height: 24),
                    if (!configurado)
                      Text('Esta instalación no tiene configurada la dirección de su empresa. Solicite el instalador configurado de ${marca.nombre}.',
                          style: TextStyle(color: e.error))
                    else if (_cargando)
                      const Center(child: CircularProgressIndicator())
                    else ...[
                      if (widget.aviso != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(color: e.tertiaryContainer, borderRadius: BorderRadius.circular(16)),
                          child: Text(widget.aviso!, style: TextStyle(color: e.onTertiaryContainer)),
                        ),
                      ..._formulario(),
                      if (_mensaje != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(_mensaje!, textAlign: TextAlign.center, style: TextStyle(color: _esError ? e.error : e.primary)),
                        ),
                      if (otras.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Row(children: [
                          const Expanded(child: Divider()),
                          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('o', style: TextStyle(color: e.onSurfaceVariant))),
                          const Expanded(child: Divider()),
                        ]),
                        const SizedBox(height: 12),
                        Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: otras),
                      ],
                    ],
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Logos de Google (su geometría oficial, 48×48) y de Microsoft (cuatro cuadros), dibujados: sin imágenes ni dependencias.
class _Logo extends CustomPainter {
  const _Logo({required this.google});

  final bool google;

  @override
  void paint(Canvas canvas, Size size) {
    void pintar(int color, Path p) => canvas.drawPath(p, Paint()..color = Color(color));
    if (!google) {
      final lado = size.width * 9 / 19, paso = size.width * 10 / 19;
      for (final (x, y, color) in [(0.0, 0.0, 0xFFF25022), (paso, 0.0, 0xFF7FBA00), (0.0, paso, 0xFF00A4EF), (paso, paso, 0xFFFFB900)]) {
        pintar(color, Path()..addRect(Rect.fromLTWH(x, y, lado, lado)));
      }
      return;
    }
    canvas.scale(size.width / 48);
    pintar(
        0xFFEA4335,
        Path()
          ..moveTo(24, 9.5)
          ..cubicTo(27.54, 9.5, 30.71, 10.72, 33.21, 13.1)
          ..lineTo(40.06, 6.25)
          ..cubicTo(35.9, 2.38, 30.47, 0, 24, 0)
          ..cubicTo(14.62, 0, 6.51, 5.38, 2.56, 13.22)
          ..lineTo(10.54, 19.41)
          ..cubicTo(12.43, 13.72, 17.74, 9.5, 24, 9.5)
          ..close());
    pintar(
        0xFF4285F4,
        Path()
          ..moveTo(46.98, 24.55)
          ..cubicTo(46.98, 22.98, 46.83, 21.46, 46.6, 20)
          ..lineTo(24, 20)
          ..lineTo(24, 29.02)
          ..lineTo(36.94, 29.02)
          ..cubicTo(36.36, 31.98, 34.68, 34.5, 32.16, 36.2)
          ..lineTo(39.89, 42.2)
          ..cubicTo(44.4, 38.02, 46.98, 31.84, 46.98, 24.55)
          ..close());
    pintar(
        0xFFFBBC05,
        Path()
          ..moveTo(10.53, 28.59)
          ..cubicTo(10.05, 27.14, 9.77, 25.6, 9.77, 24)
          ..cubicTo(9.77, 22.4, 10.04, 20.86, 10.53, 19.41)
          ..lineTo(2.55, 13.22)
          ..cubicTo(0.92, 16.46, 0, 20.12, 0, 24)
          ..cubicTo(0, 27.88, 0.92, 31.54, 2.56, 34.78)
          ..close());
    pintar(
        0xFF34A853,
        Path()
          ..moveTo(24, 48)
          ..cubicTo(30.48, 48, 35.93, 45.87, 39.89, 42.19)
          ..lineTo(32.16, 36.19)
          ..cubicTo(30.01, 37.64, 27.24, 38.49, 24, 38.49)
          ..cubicTo(17.74, 38.49, 12.43, 34.27, 10.53, 28.58)
          ..lineTo(2.55, 34.77)
          ..cubicTo(6.51, 42.62, 14.62, 48, 24, 48)
          ..close());
  }

  @override
  bool shouldRepaint(_Logo old) => old.google != google;
}
