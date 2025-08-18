import 'dart:convert';
import 'package:http/http.dart' as http;

class GeminiService {
  static const String _apiKey = 'AIzaSyDU1OECsoyozWNuRTrAfj65r-1HFquTD6w';
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$_apiKey';

  static Future<String> generateReply(String prompt) async {
    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        //SISTEM PENGIRIMAN BERUPA FILE JSON
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "contents": [
            {
              "parts": [
                {"text": prompt}
              ]
            }
          ]
        }),
      );

      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        final reply =
            jsonData["candidates"]?[0]?["content"]?["parts"]?[0]?["text"];
        return reply ?? "Bot tidak memberikan respons.";
      } else {
        print("Error ${response.statusCode}: ${response.body}");
        return "Terjadi kesalahan saat mengambil respons, mohon tunggu beberapa saat.";
      }
    } catch (e) {
      print("Exception: $e");
      return "Terjadi kesalahan saat mengambil respons, mohon tunggu beberapa saat.";
    }
  }
}
