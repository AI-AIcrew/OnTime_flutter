import 'dart:convert';

import 'package:http/http.dart' as http;

class GeminiService {
  // Firebase Functions 로컬 에뮬레이터 주소
  static const String _baseUrl =
      'http://192.168.219.100:5001/ontime-93484/us-central1/analyzeSchedule';

  /// 자연어 문장을 Gemini로 분석하여 일정 정보 반환
  Future<Map<String, dynamic>> analyzeSchedule(String userInput) async {
    if (userInput.trim().isEmpty) {
      throw Exception('일정 내용을 입력해 주세요.');
    }

    if (userInput.length > 100) {
      throw Exception('일정 내용은 100자 이내로 입력해 주세요.');
    }

    try {
      final response = await http
          .post(
            Uri.parse(_baseUrl),
            headers: {'Content-Type': 'application/json; charset=UTF-8'},
            body: utf8.encode(jsonEncode({'text': userInput.trim()})),
          )
          .timeout(
            const Duration(seconds: 55),
            onTimeout: () {
              throw Exception('서버 응답 시간이 초과되었습니다. 잠시 후 다시 시도해 주세요.');
            },
          );

      if (response.statusCode != 200) {
        throw Exception('일정 분석 서버 오류: ${response.statusCode}');
      }

      final Map<String, dynamic> result = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (result['success'] != true || result['data'] == null) {
        throw Exception('일정 분석 결과를 받아오지 못했습니다.');
      }

      return Map<String, dynamic>.from(result['data']);
    } catch (e) {
      throw Exception('일정 분석에 실패했습니다: $e');
    }
  }
}
