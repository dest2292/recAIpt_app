import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:http_parser/http_parser.dart';

class ApiService {
  // [체크] IP 주소가 본인 컴퓨터 IP인지 꼭 확인하세요!
  final String _baseUrl =
      'https://membranophonic-glenna-quadrivial.ngrok-free.dev/upload';

  Future<Map<String, dynamic>> sendReceiptImage(XFile image) async {
    print(">> 서버로 이미지 전송 시작... ($_baseUrl)");

    try {
      var request = http.MultipartRequest('POST', Uri.parse(_baseUrl));
      request.files.add(
        await http.MultipartFile.fromPath(
          'file',
          image.path,
          contentType: MediaType('image', 'jpeg'),
        ),
      );

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print("<< 서버 응답 상태 코드: ${response.statusCode}");

      if (response.statusCode == 200) {
        // 한글 깨짐 방지
        String responseBody = utf8.decode(response.bodyBytes);
        print("<< 서버 응답 내용(원본): $responseBody"); // [디버깅] 이 로그가 중요합니다!

        Map<String, dynamic> jsonResponse = jsonDecode(responseBody);

        // 1. 'analysis' 키가 있는지 확인
        if (jsonResponse.containsKey('analysis')) {
          Map<String, dynamic> data = jsonResponse['analysis'];

          // 2. 데이터 꺼내기 (안전하게 변환)
          return {
            "store_name": data['store_name']?.toString() ?? "알수없음",
            "date": data['date']?.toString() ?? "2025-01-01",
            "total_price": (data['total_price'] ?? 0)
                .toString(), // 숫자일 수 있으니 문자열로
            "items": data['items'] ?? [], // 리스트
          };
        } else {
          // 만약 analysis 키가 없다면? (구조가 다를 경우 대비)
          print("경고: 'analysis' 키를 찾을 수 없습니다. 전체 응답을 확인하세요.");
          return {"error": "데이터 형식 오류"};
        }
      } else {
        print("서버 에러 발생: ${response.body}");
        return {"error": "서버 오류: ${response.statusCode}"};
      }
    } catch (e) {
      print("통신 에러 발생: $e");
      return {"error": "앱 통신 오류: $e"};
    }
  }
}
