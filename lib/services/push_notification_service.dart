import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:googleapis_auth/auth_io.dart' as auth;

/// PushNotificationService
///
/// WARNING: Do NOT ship your service-account credentials in a client app.
/// This class is provided for local testing or prototyping only. In production,
/// move this logic to a secure backend (e.g., Cloud Functions) and call it from the app.
class PushNotificationService {
  PushNotificationService._();

  /// Your Firebase projectId, e.g. "microinvestment-7bbb4"
  static const String projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'microinvestment-7bbb4',
  );

  /// Service account JSON as a Map. Provide the values securely at runtime.
  ///
  /// For local testing you may paste the JSON values here temporarily, BUT
  /// never commit secrets. Prefer loading via const String.fromEnvironment or
  /// using platform-specific secure storage.
  static Map<String, dynamic> get _serviceAccountJson => <String, dynamic>{
        "type": "service_account",
        "project_id": projectId,
        // Fill the following fields via --dart-define at build/run time
        // e.g.: --dart-define=SA_CLIENT_EMAIL=firebase-adminsdk-xxx@... --dart-define=SA_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n"
        "private_key_id": const String.fromEnvironment('SA_PRIVATE_KEY_ID', defaultValue: 'a15f578d4357b0489078d0f9f9a9b18031a1d317'),
        "private_key": const String.fromEnvironment('SA_PRIVATE_KEY', defaultValue: '''-----BEGIN PRIVATE KEY-----
MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQDP+sW5bUasMwZy
jolwAz5e8eKLgkM3hKP3UYdVqsHaIkrfijtnIJuKQ2fHeDZZSzKRRacaVPSg0OT5
QWYCQVc54FBMSOutoAOzfqzUUOsrIQsnU/v6ODzgCk/1SrOQKJ9CGvImoUnKa3oQ
E9TrRrWeBMiy52aQbKbDRDx9oHzeUfWLnw6iAiCNJnVUwtb3XEuSh4lWu4Cp0pS7
NrhPm5j24fWcao1pWvYMcRuwRW4Ow0c7L6fD0upVl7RzHA7POFTRw6lNPeDwbFFB
l0EFvlCovlWdL8TGeVW6Fnt2xuMV9q8Ebl66GgL2sFMDuIwtFcupdeM5gqHrGhm+
r2tD+rhXAgMBAAECggEAEViKPOfxXbN9vxH5qK1xYL+bLbGy3UKc3qfE+hVqFVrV
B5k16ujfZn2VSx+3P+UTj3+RkcXyU/OulsYbdczkTPy5eO5/m+hjsDwJU994PA2F
kOvViq3Xdrbb3b3muJTvjDbG6aDiQ7vvnyXZ4euKTzN5iuF3MbMJVfGiR+oAMBYO
qB6l7+Bbo+i3qgrkH5oLrQU8o7WS6EG0JpQWpG0IIxVN65iG9kV0vNyatb23JQpf
t0cUKizLSDhuVBVMa8fw8BEI4GDid9Kzc61i0BTayWqt8vmhhVUzzZLJR0tROME+
SjIv2EaVG0394oXIpHn5XO5pF4a7sti2B1Cwik40uQKBgQD3PTe8YLlN/L2+jAEi
4W5JoocpcVh4bJ2D/4Qb8I2JyzEaLXjmFMN2RaPvicenbpeAHypgVlbb/dHg6I5i
La3nawTCVemahlRwknq/OYLi09KHR4sA5/2KfkKqE/Uq1wIB8+SbiNpcPHhNaMzp
d6WMkaTlshhJhSV7Gc/rFoUADwKBgQDXWWtN6+rBszb4jY7pXc9kXCPfk+a3DWuQ
LdSCdzplUxGH5Z+tyNQAURKrNr8xMXzZE/SrRkQlOeZ2xKSEF0OuUfTiGDbm8aM7
9DwOXO7YNOTd1HinwokZJ9agKZc4k9G6zx+lBI59qZBoAuIoW06KomGlfDhwyC3g
r577UsH7OQKBgHPGTfA/luaHIM82vl14FO4UVpi4hAY4TnZ+U33F4nGRHdg1TPTo
6jLbH45PBZhI+Fa9wVlFdP0lWX+pRuuAmnvQqHTcSDzdBHOGlEYxhzHyoRZKETSG
bjrJLyx3lgnOjxkc/YM7zYz9oBQXrETziylNFludTzQ2Tjvb9XoPnI5PAoGBAJ7z
JG3GZWeFlVyOd96uXGbST7Q14cRZRnyMJ2AJCvRBBR6OkXbfVgPJ04LGjQaNZX6A
6UYGPkRP4Vjmuhu5ZD5lxd+gSd3am0akdjOPyseQ+yD1M/13bGRB8HwVVsXu7Y36
VXwiyd3c63aqMi3hfy56vqI79xjf2GUQm8MbiYyZAoGATtN+ENC47j55IUbV48bV
6haqLi0oWSRXufusdnbCrKKKXyvVgqMx1TAn2lZGkrNFkiMwv9kd0Ixn+JRmr1gV
Zyj/4mDviwkk6ZH99Rw4lkk3Q/wH55dTy57uDnMm34htb6Yr7xoqvjIU02dtGfjG
aa9cEz/1mP8fIYk3BOLcQqM=
-----END PRIVATE KEY-----
'''),
        "client_email": const String.fromEnvironment('SA_CLIENT_EMAIL', defaultValue: 'firebase-adminsdk-fbsvc@microinvestment-7bbb4.iam.gserviceaccount.com'),
        "client_id": const String.fromEnvironment('SA_CLIENT_ID', defaultValue: '109563755456826290268'),
        "auth_uri": "https://accounts.google.com/o/oauth2/auth",
        "token_uri": "https://oauth2.googleapis.com/token",
        "auth_provider_x509_cert_url": "https://www.googleapis.com/oauth2/v1/certs",
        "client_x509_cert_url": const String.fromEnvironment('SA_CLIENT_X509_CERT_URL', defaultValue: 'https://www.googleapis.com/robot/v1/metadata/x509/firebase-adminsdk-fbsvc%40microinvestment-7bbb4.iam.gserviceaccount.com'),
        "universe_domain": "googleapis.com",
      };

  static const List<String> _scopes = <String>[
    'https://www.googleapis.com/auth/cloud-platform',
    'https://www.googleapis.com/auth/firebase.messaging',
  ];

  /// Returns an OAuth2 access token using a service account.
  static Future<String> _getAccessToken() async {
    final Map<String, dynamic> saMap = Map<String, dynamic>.from(_serviceAccountJson);
    // Normalize private key newlines if they are provided as \n escapes
    final dynamic pk = saMap['private_key'];
    if (pk is String && pk.contains('\\n')) {
      saMap['private_key'] = pk.replaceAll('\\n', '\n');
    }
    final serviceAccount = auth.ServiceAccountCredentials.fromJson(saMap);
    final httpClient = await auth.clientViaServiceAccount(serviceAccount, _scopes);
    try {
      final credentials = await auth.obtainAccessCredentialsViaServiceAccount(
        serviceAccount,
        _scopes,
        httpClient,
      );
      return credentials.accessToken.data;
    } finally {
      httpClient.close();
    }
  }

  /// Sends an FCM v1 message to a specific device token.
  static Future<http.Response> sendToToken({
    required String deviceToken,
    required String title,
    required String body,
    Map<String, dynamic>? data,
    String? imageUrl,
    String? androidChannelId,
    String? clickAction,
    String? collapseKey,
  }) async {
    final String accessToken = await _getAccessToken();
    final String endpoint =
        'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';

    final Map<String, dynamic> message = {
      'message': {
        'token': deviceToken,
        if (collapseKey != null) 'collapse_key': collapseKey,
        'notification': {
          'title': title,
          'body': body,
          if (imageUrl != null) 'image': imageUrl,
        },
        'data': {
          // Convert all values to string as FCM expects strings in data
          ...{for (final e in (data ?? {}).entries) e.key: '${e.value}'},
          if (clickAction != null) 'click_action': clickAction,
        },
        'android': {
          if (androidChannelId != null)
            'notification': {'channel_id': androidChannelId},
          'priority': 'HIGH',
        },
        'apns': {
          'headers': {
            'apns-priority': '10',
          },
          'payload': {
            'aps': {
              'content-available': 1,
              'sound': 'default',
            }
          }
        },
      }
    };

    final response = await http.post(
      Uri.parse(endpoint),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode(message),
    );

    return response;
  }
}
