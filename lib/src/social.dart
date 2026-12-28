import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Obtiene el `id_token` de Google o de Microsoft. El servidor lo VALIDA (firma, emisor, audiencia): la app solo lo entrega.
/// Devuelve null si la persona cancela. Los clientes OAuth los registra la empresa y llegan en `GET /auth/metodos`.
/// Es una interfaz para que las pruebas no abran Google ni Microsoft.
abstract class Social {
  Future<String?> idTokenDeGoogle({required String clientId});

  Future<String?> idTokenDeMicrosoft({required String clientId, required String tenant, required String redirect});
}

class SocialReal implements Social {
  bool _googleListo = false;

  @override
  Future<String?> idTokenDeGoogle({required String clientId}) async {
    final g = GoogleSignIn.instance;
    if (!_googleListo) {
      await g.initialize(serverClientId: clientId);
      _googleListo = true;
    }
    try {
      return (await g.authenticate()).authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  @override
  Future<String?> idTokenDeMicrosoft({required String clientId, required String tenant, required String redirect}) async {
    try {
      final r = await const FlutterAppAuth().authorizeAndExchangeCode(AuthorizationTokenRequest(
        clientId,
        redirect,
        serviceConfiguration: AuthorizationServiceConfiguration(
          authorizationEndpoint: 'https://login.microsoftonline.com/$tenant/oauth2/v2.0/authorize',
          tokenEndpoint: 'https://login.microsoftonline.com/$tenant/oauth2/v2.0/token',
        ),
        scopes: const ['openid', 'profile', 'email'],
      ));
      return r.idToken;
    } on FlutterAppAuthUserCancelledException {
      return null;
    }
  }
}
