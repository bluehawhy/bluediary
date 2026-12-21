import 'dart:convert';
import 'package:http/http.dart' as http;
import 'diary.dart';
export 'mail_link_stub.dart' if (dart.library.js_interop) 'mail_link_web.dart';

class CloudError implements Exception {
  final int status;
  const CloudError(this.status);
  String get message=>switch(status){
    400=>'이메일 주소와 입력 내용을 확인해 주세요.',
    401=>'인증번호가 틀렸거나 만료됐어요. 5회 틀리면 다시 받아 주세요.',
    413=>'첨부 용량이 너무 커요. 더 작은 사진을 사용해 주세요.',
    422=>'기기 날짜와 시간을 확인해 주세요.',
    429=>'잠시 후 다시 요청해 주세요. 재발송 간격은 1분이에요.',
    502=>'메일을 보내지 못했어요. 발송 설정을 확인해 주세요.',
    503=>'아직 인증 메일 발송 설정이 완료되지 않았어요.',
    _=>'서버 연결을 확인해 주세요. 기록은 이 기기에 남아 있어요.'
  };
}

class Cloud {
  static const base=String.fromEnvironment('PUBLIC_API_URL',defaultValue:'https://api.bluewaikiki.top/bluediary');
  static Future<Json> post(String path,Json body,[String? token])async{
    try{
      final response=await http.post(Uri.parse('$base/$path'),
        headers:{'Content-Type':'application/json',if(token!=null)'Authorization':'Bearer $token'},
        body:utf8.encode(jsonEncode(body))).timeout(const Duration(seconds:45));
      if(response.statusCode!=200)throw CloudError(response.statusCode);
      return jsonDecode(utf8.decode(response.bodyBytes));
    }on CloudError{rethrow;}catch(_){throw const CloudError(0);}
  }
}
