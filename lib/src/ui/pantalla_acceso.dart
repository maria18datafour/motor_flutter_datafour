import 'package:flutter/material.dart';

import '../acceso.dart';
import '../errores.dart';
import '../motor.dart';
import '../sesion.dart';
import 'dialogos.dart';

/// Lo que cambia de una app a otra en la pantalla de acceso. Los colores salen del `Theme` de la app.
class MarcaApp {
  const MarcaApp({required this.nombre, this.subtitulo = '', this.logo, this.cabecera});

  final String nombre;
  final String subtitulo;

  /// Logo sobre el formulario (p. ej. `Image.asset(...)`).
  final Widget? logo;

  /// Franja superior a todo lo ancho (foto, degradado). Sin ella, solo el logo.
  final Widget? cabecera;
}

enum _Modo { clave, codigo, celular }

/// Pantalla de acceso por defecto: muestra SOLO lo que el servidor tiene encendido para el canal (contraseña, código al correo,
/// celular, huella, Google, Microsoft) y resuelve el segundo factor. Al entrar no navega: la app escucha `motor.sesion` y cambia de
/// pantalla. Una app con su propio diseño no la usa y llama directo a `motor.acceso`.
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

  InputDecoration _deco(String etiqueta, IconData icono, {Widget? sufijo}) =>
      InputDecoration(labelText: etiqueta, prefixIcon: Icon(icono, size: 20), suffixIcon: sufijo, border: const OutlineInputBorder(), counterText: '');

  Widget _boton(String texto, VoidCallback alTocar) => FilledButton(
        onPressed: _ocupado ? null : alTocar,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        child: _ocupado ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(texto),
      );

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
          decoration: _deco(_m.etiquetaUsuario, Icons.person_outline),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _clave,
          enabled: !_ocupado,
          obscureText: !_ver,
          autofillHints: const [AutofillHints.password],
          onSubmitted: (_) => _entrarClave(),
          decoration: _deco('Contraseña', Icons.lock_outline,
              sufijo: IconButton(
                icon: Icon(_ver ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                tooltip: _ver ? 'Ocultar' : 'Mostrar',
                onPressed: () => setState(() => _ver = !_ver),
              )),
        ),
        if (widget.alOlvido != null)
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _ocupado ? null : widget.alOlvido, child: const Text('¿Olvidaste tu contraseña?'))),
        const SizedBox(height: 8),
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
        const SizedBox(height: 12),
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
      const SizedBox(height: 12),
      _enviado ? _boton('Entrar', _entrarCodigo) : _boton('Enviarme el código', _pedirCodigo),
      if (_enviado) TextButton(onPressed: _ocupado ? null : () => _cambiar(_modo), child: const Text('No me llegó: pedir otro')),
    ];
  }

  /// Enlaces para cambiar de forma de entrar (solo las encendidas y distintas de la actual).
  List<Widget> _otrosModos() => [
        if (_m.clave && _modo != _Modo.clave) TextButton(onPressed: _ocupado ? null : () => _cambiar(_Modo.clave), child: const Text('Entrar con usuario y contraseña')),
        if (_m.codigoCorreo && _modo != _Modo.codigo) TextButton(onPressed: _ocupado ? null : () => _cambiar(_Modo.codigo), child: const Text('Entrar con código al correo')),
        if (_m.celular && _modo != _Modo.celular) TextButton(onPressed: _ocupado ? null : () => _cambiar(_Modo.celular), child: const Text('Entrar con celular y código')),
      ];

  List<Widget> _externos() {
    final google = _m.google.usable, microsoft = _m.microsoft.usable && widget.motor.config.redirectMicrosoft.isNotEmpty;
    return [
      if (_huella)
        OutlinedButton.icon(
          onPressed: _ocupado ? null : () => _correr(() async => _a.entrarConHuella(), avisarEntrada: false),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          icon: const Icon(Icons.fingerprint),
          label: const Text('Entrar con huella o rostro'),
        ),
      if (google || microsoft) ...[
        const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('o continúa con', textAlign: TextAlign.center)),
        Row(children: [
          if (google)
            Expanded(child: OutlinedButton(onPressed: _ocupado ? null : () => _correr(() async => _a.entrarConProveedor('google')), child: const Text('Google'))),
          if (google && microsoft) const SizedBox(width: 8),
          if (microsoft)
            Expanded(child: OutlinedButton(onPressed: _ocupado ? null : () => _correr(() async => _a.entrarConProveedor('microsoft')), child: const Text('Microsoft'))),
        ]),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final marca = widget.marca;
    final configurado = widget.motor.config.configurado;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(children: [
            ?marca.cabecera,
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (marca.logo != null) Center(child: marca.logo!),
                    const SizedBox(height: 12),
                    Text(marca.nombre, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    if (marca.subtitulo.isNotEmpty) Text(marca.subtitulo, textAlign: TextAlign.center, style: TextStyle(color: esquema.onSurfaceVariant)),
                    const SizedBox(height: 20),
                    if (!configurado)
                      Text('Esta instalación no tiene configurada la dirección de su empresa. Solicite el instalador configurado de ${marca.nombre}.',
                          style: TextStyle(color: esquema.error))
                    else if (_cargando)
                      const Center(child: CircularProgressIndicator())
                    else ...[
                      if (widget.aviso != null)
                        Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(widget.aviso!, style: TextStyle(color: esquema.tertiary))),
                      ..._formulario(),
                      if (_mensaje != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(_mensaje!, style: TextStyle(color: _esError ? esquema.error : esquema.primary)),
                        ),
                      ..._otrosModos(),
                      ..._externos(),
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
