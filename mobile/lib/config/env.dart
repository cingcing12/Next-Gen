import 'package:flutter_dotenv/flutter_dotenv.dart';

class Env {
  static String get apiUrl {
    final url = dotenv.env['API_URL'] ?? 'https://backend-theta-ten-15.vercel.app/api';
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }
}
