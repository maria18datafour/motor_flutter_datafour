/// Desde qué equipo entra la persona. El servidor aplica los métodos de acceso del canal (Configuración › Métodos de acceso).
enum Canal { movil, escritorio }

/// Todo lo que el motor necesita saber de la instancia y de la app. La empresa sale del dominio: cada empresa tiene su dirección.
class MotorConfig {
  const MotorConfig({
    required this.appId,
    required this.url,
    this.version = '0.0.0',
    this.dominio = '',
    this.tokenApp = '',
    this.canal = Canal.movil,
    this.redirectMicrosoft = '',
    this.espera = const Duration(seconds: 20),
    this.esperaArchivos = const Duration(seconds: 90),
  });

  /// Lo mismo, leído de la compilación. Todas las apps usan los mismos nombres:
  ///
  ///     flutter build apk --dart-define=API_URL=https://empresa.datafour.co --dart-define=INSTANCIA_TOKEN=ti_…
  ///     flutter run --dart-define=API_URL=http://10.0.2.2 --dart-define=API_DOMINIO=datafour.local   (emulador contra el PC)
  factory MotorConfig.entorno({required String appId, required String version, Canal canal = Canal.movil, String redirectMicrosoft = ''}) => MotorConfig(
        appId: appId,
        version: version,
        canal: canal,
        redirectMicrosoft: redirectMicrosoft,
        url: const String.fromEnvironment('API_URL'),
        dominio: const String.fromEnvironment('API_DOMINIO'),
        tokenApp: const String.fromEnvironment('INSTANCIA_TOKEN'),
      );

  /// Nombre corto de la app (`hatogan`, `iq`). Viaja en `X-App`: el servidor lo usa para la versión mínima.
  final String appId;

  /// Versión de la app (`1.2.0`). Viaja en `X-App-Version`.
  final String version;

  /// Dirección de la API, sin `/api` al final (`https://empresa.datafour.co`).
  final String url;

  /// Dominio de la empresa cuando difiere del host de [url] (emulador: `http://10.0.2.2` + `datafour.local`). Se manda como `Host`.
  final String dominio;

  /// Token de instancia (`X-Instancia-Token`), si la empresa lo exige (`php artisan api:token-instancia`).
  final String tokenApp;

  final Canal canal;

  /// A dónde vuelve Microsoft después de entrar (`co.datafour.<app>.auth://oauth`). El esquema va en `appAuthRedirectScheme` del
  /// `android/app/build.gradle.kts` de la app y se registra igual en Azure. Vacío: la app no ofrece Microsoft.
  final String redirectMicrosoft;
  final Duration espera;
  final Duration esperaArchivos;

  /// Sin dirección no hay a dónde entrar: la app muestra «instalador sin configurar».
  bool get configurado => url.trim().isNotEmpty;

  String get _base => url.endsWith('/') ? url.substring(0, url.length - 1) : url;

  /// `/me` → `https://empresa/api/v1/me`.
  Uri uri(String ruta, [Map<String, String>? consulta]) {
    final u = Uri.parse('$_base/api/v1${ruta.startsWith('/') ? ruta : '/$ruta'}');
    return consulta == null || consulta.isEmpty ? u : u.replace(queryParameters: {...u.queryParameters, ...consulta});
  }

  /// La cabecera `Host` solo cuando el dominio difiere del host de la URL. Con HTTPS real la URL ya trae su dominio.
  Map<String, String> get cabeceraHost {
    final d = dominio.trim();
    return d.isEmpty || Uri.tryParse(url)?.host == d ? const {} : {'Host': d};
  }
}
