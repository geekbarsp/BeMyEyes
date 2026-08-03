import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ApiService {
  Future<Map<String, dynamic>> upload(
      {required String baseUrl,
      required String endpoint,
      required String imagePath,
      Map<String, String> fields = const {}}) async {
    final request =
        http.MultipartRequest('POST', Uri.parse('$baseUrl/api/$endpoint'))
          ..fields.addAll(fields);
    request.files.add(await http.MultipartFile.fromPath(
      'image',
      imagePath,
      contentType: MediaType('image', 'jpeg'),
    ));
    final streamed = await request.send().timeout(const Duration(seconds: 50));
    final response = await http.Response.fromStream(streamed);
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['success'] != true) {
      throw Exception(
          decoded['message'] ?? decoded['error'] ?? 'Request failed.');
    }
    return decoded;
  }
}
