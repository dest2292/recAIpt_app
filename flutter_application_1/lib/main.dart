// [수정] image_picker와 dart:io는 새 화면으로 이사 갔으니 삭제
import 'package:flutter/material.dart';
import 'dart:io';
// [수정] api_service는 이제 메인 화면이 아니라 '새 화면'이 사용
// import 'api_service.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/date_symbol_data_local.dart';

// [추가] 방금 만든 '새 화면' 파일을 가져옵니다.
import 'add_receipt_screen.dart';
// [저장/불러오기] JSON 변환을 위해 'convert' 부품 가져오기
import 'dart:convert';
// [저장/불러오기] '메모장' 부품 가져오기
import 'package:shared_preferences/shared_preferences.dart';
// 경로 관리를 위한 패키지
import 'package:path_provider/path_provider.dart';
// 파일 이름 처리를 위한 패키지 (기본 내장)
import 'package:path/path.dart' as path;

// Receipt 클래스는 캘린더가 사용하므로 여기에 둡니다.
// [수정] Receipt 클래스: 'items' (상품 목록) 필드 추가
class Receipt {
  String storeName;
  String totalPrice;
  String date;
  String imagePath; // [변경] items 대신 이미지 경로를 저장!

  // 생성자 수정
  Receipt(this.storeName, this.totalPrice, this.date, this.imagePath);

  Map<String, dynamic> toJson() => {
    'storeName': storeName,
    'totalPrice': totalPrice,
    'date': date,
    'imagePath': imagePath, // [추가]
  };

  factory Receipt.fromJson(Map<String, dynamic> json) {
    return Receipt(
      json['storeName'] as String,
      json['totalPrice'] as String,
      json['date'] as String,
      json['imagePath'] ?? '', // [추가] 없으면 빈 문자열
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(debugShowCheckedModeBanner: false, home: HomePage());
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // [기존 변수들]
  Map<DateTime, List<Receipt>> _receiptEvents = {};
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  String _monthlyTotal = "0";

  // [추가] 사용자가 선택한 날짜의 영수증 목록을 담을 변수
  List<Receipt> _selectedEvents = [];

  // [수정] 금액 문자열("10,000" 또는 "68500.0")을 숫자(68500)로 변환하는 함수
  int _parsePrice(String priceStr) {
    // 1. 쉼표(,) 제거
    String cleanStr = priceStr.replaceAll(',', '');
    // 2. 소수점(.)이 있다면, 소수점 앞부분(정수)만 가져오기
    if (cleanStr.contains('.')) {
      cleanStr = cleanStr.split('.')[0];
    }
    // 3. 숫자 변환 (실패 시 0)
    return int.tryParse(cleanStr.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  }

  // [추가] 숫자(10000)를 금액 문자열("10,000")로 변환하는 함수
  String _formatPrice(int price) {
    // intl 패키지의 NumberFormat을 사용하면 좋지만, 간단하게 정규식으로 구현
    return price.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }

  // [추가] 월별 총액을 '새로 계산'하는 함수 (2단계)
  void _calculateMonthlyTotal(DateTime month) {
    int total = 0;

    // _receiptEvents 맵의 모든 항목을 반복
    _receiptEvents.forEach((date, receipts) {
      // 날짜의 '월'과 '연도'가 캘린더가 보여주는 '월', '연도'와 같은지 확인
      if (date.month == month.month && date.year == month.year) {
        // 같다면, 그 날짜의 모든 영수증 금액을 합산
        for (var receipt in receipts) {
          total += _parsePrice(receipt.totalPrice);
        }
      }
    });

    // 계산된 총액을 화면에 반영
    setState(() {
      _monthlyTotal = _formatPrice(total);
    });
  }

  // [저장/불러오기] '메모장'에 데이터를 저장하는 함수
  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();

    // 1. Map<DateTime, List<Receipt>> -> Map<String, dynamic>
    // (DateTime 키는 JSON의 키가 될 수 없으므로, 문자열로 변경)
    Map<String, dynamic> encodedMap = {};
    _receiptEvents.forEach((key, value) {
      String dateString = key.toIso8601String(); // DateTime -> 문자열
      List<Map<String, dynamic>> receiptsJson = value
          .map((receipt) => receipt.toJson())
          .toList();
      encodedMap[dateString] = receiptsJson;
    });

    // 2. Map -> JSON 문자열
    String dataString = jsonEncode(encodedMap);

    // 3. 'receipt_data' 키로 문자열 저장
    await prefs.setString('receipt_data', dataString);
    print("데이터 저장 성공!");
  }

  // [저장/불러오기] '메모장'에서 데이터를 불러오는 함수
  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final String? dataString = prefs.getString(
      'receipt_data',
    ); // 'receipt_data' 키로 저장된 문자열 불러오기

    if (dataString != null) {
      // 1. 문자열 -> Map<String, dynamic>
      Map<String, dynamic> decodedMap = jsonDecode(dataString);

      // 2. Map<String, dynamic> -> Map<DateTime, List<Receipt>>
      Map<DateTime, List<Receipt>> loadedEvents = {};
      decodedMap.forEach((key, value) {
        DateTime date = DateTime.parse(key); // 문자열 키를 DateTime으로
        List<Receipt> receipts = (value as List)
            .map((item) => Receipt.fromJson(item as Map<String, dynamic>))
            .toList();
        loadedEvents[date] = receipts;
      });

      // 3. 화면에 반영
      setState(() {
        _receiptEvents = loadedEvents;
      });
      print("데이터 로드 성공!");
    }
  }

  // [추가] 이미지를 앱 전용 폴더로 복사하고, 그 경로를 반환하는 함수
  Future<String> _saveImageToAppDirectory(String imagePath) async {
    try {
      // 1. 앱 전용 문서 폴더 경로 가져오기
      final directory = await getApplicationDocumentsDirectory();

      // 2. 파일 이름 추출 (예: image_picker_123.jpg)
      final fileName = path.basename(imagePath);

      // 3. 저장할 새로운 경로 생성
      final savedPath = '${directory.path}/$fileName';

      // 4. 파일 복사
      await File(imagePath).copy(savedPath);

      print("이미지 안전 저장 완료: $savedPath");
      return savedPath;
    } catch (e) {
      print("이미지 저장 실패: $e");
      return imagePath; // 실패하면 그냥 원래 경로 반환
    }
  }

  // 저장된 이미지 파일을 삭제하는 함수
  Future<void> _deleteImageFromAppDirectory(String imagePath) async {
    try {
      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
        print("이미지 파일 삭제 완료: $imagePath");
      }
    } catch (e) {
      print("이미지 삭제 실패: $e");
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;

    // [수정] _loadData가 데이터를 불러온 '후에' 총액을 계산하도록 순서 변경
    _loadData().then((_) {
      // 로드가 완료된 후 실행
      setState(() {
        _selectedEvents = _getEventsForDay(_selectedDay!);
      });
      _calculateMonthlyTotal(_focusedDay); // 로드된 데이터로 총액 계산
    });
  }

  // 날짜별 이벤트 리스트 반환 (기존과 동일)
  List<Receipt> _getEventsForDay(DateTime day) {
    DateTime normalizedDay = DateTime(day.year, day.month, day.day);
    return _receiptEvents[normalizedDay] ?? [];
  }

  // '새 화면'으로 이동하는 함수
  void _navigateToAddReceiptScreen() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddReceiptScreen()),
    );

    if (result != null && result is Receipt) {
      // 1. '새 화면'에서 전달받은 Receipt 객체
      Receipt tempReceipt = result;

      // [추가] 이미지를 앱 전용 폴더로 복사!
      String savedImagePath = await _saveImageToAppDirectory(
        tempReceipt.imagePath,
      );

      // [추가] 복사된 경로로 Receipt 객체 업데이트
      final newReceipt = Receipt(
        tempReceipt.storeName,
        tempReceipt.totalPrice,
        tempReceipt.date,
        savedImagePath, // 안전한 경로로 교체
      );

      // 2. 날짜 변환 (안전 장치 추가)
      String dateStr = newReceipt.date;
      DateTime parsedDate;
      try {
        // 날짜 형식이 YYYY-MM-DD가 아니면 에러가 날 수 있으므로 try-catch로 감쌈
        parsedDate = DateTime.parse(dateStr.replaceAll('.', '-'));
      } catch (e) {
        print("날짜 변환 실패 ($dateStr) -> 오늘 날짜로 대체");
        parsedDate = DateTime.now(); // 실패하면 오늘 날짜로!
      }
      DateTime eventDay = DateTime(
        parsedDate.year,
        parsedDate.month,
        parsedDate.day,
      );

      setState(() {
        if (_receiptEvents[eventDay] == null) {
          _receiptEvents[eventDay] = [];
        }
        _receiptEvents[eventDay]!.add(newReceipt); // [수정] newReceipt를 바로 추가

        if (isSameDay(eventDay, _selectedDay)) {
          _selectedEvents = _getEventsForDay(_selectedDay!);
        }

        // [수정] 캘린더가 보여주는 달의 총액을 '새로고침'
        _calculateMonthlyTotal(_focusedDay);
      });
      await _saveData(); // (로컬 저장 기능은 일단 보류)
    }
  }

  // [수정] 영수증 상세 내역(상품 목록 포함)을 보여주고 수정/삭제하는 팝업
  // [수정] 영수증 상세 (이미지 포함)
  void _showReceiptDetails(Receipt receipt) {
    TextEditingController storeController = TextEditingController(
      text: receipt.storeName,
    );
    TextEditingController priceController = TextEditingController(
      text: receipt.totalPrice,
    );

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("영수증 상세"),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              // 내용이 길어질 수 있으니 스크롤 추가
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: storeController,
                    decoration: const InputDecoration(labelText: "가게 이름"),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceController,
                    decoration: const InputDecoration(labelText: "총 결제 금액"),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "결제 날짜: ${receipt.date}",
                    style: TextStyle(color: Colors.grey[600]),
                  ),

                  const SizedBox(height: 20),
                  const Divider(),
                  const Text(
                    "영수증 원본 사진",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),

                  // [핵심] 이미지가 있으면 보여주고, 없으면 텍스트 표시
                  receipt.imagePath.isNotEmpty
                      ? Image.file(
                          File(receipt.imagePath),
                          fit: BoxFit.contain, // 사진 비율 유지
                        )
                      : Container(
                          height: 100,
                          color: Colors.grey[200],
                          child: const Center(child: Text("사진 없음")),
                        ),
                ],
              ),
            ),
          ),
          actions: [
            // [삭제 버튼] (기존과 동일)
            TextButton(
              onPressed: () {
                // ... (기존 삭제 로직 그대로 사용) ...
                // (단, 삭제 시 Receipt 객체의 구조가 바뀌었으므로,
                // 삭제 버튼 내부 코드는 건드릴 필요 없습니다. Receipt 타입만 맞으면 됩니다.)

                // ※ 주의: 아래 '삭제 버튼 내부 코드'를 다시 작성해드릴까요?
                // 헷갈리실 수 있으니 아래에 전체 코드를 다시 드릴게요!
                _deleteReceipt(receipt, context); // 함수로 분리 추천
              },
              child: const Text("삭제", style: TextStyle(color: Colors.red)),
            ),

            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("취소"),
            ),

            // [수정 완료 버튼]
            TextButton(
              onPressed: () async {
                setState(() {
                  receipt.storeName = storeController.text;
                  receipt.totalPrice = priceController.text;
                });
                _calculateMonthlyTotal(_focusedDay);
                await _saveData();
                Navigator.pop(context);
              },
              child: const Text("수정 완료", style: TextStyle(color: Colors.blue)),
            ),
          ],
        );
      },
    );
  }

  // [추가] 삭제 로직을 별도 함수로 분리 (코드가 너무 길어져서)
  void _deleteReceipt(Receipt receipt, BuildContext dialogContext) {
    showDialog(
      context: context,
      builder: (BuildContext alertContext) {
        return AlertDialog(
          title: const Text("삭제하시겠습니까?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(alertContext),
              child: const Text("취소"),
            ),
            TextButton(
              onPressed: () async {
                DateTime eventDay = DateTime(
                  _selectedDay!.year,
                  _selectedDay!.month,
                  _selectedDay!.day,
                );
                // [추가] 앱 폴더에 저장된 이미지 파일 삭제 (쓰레기 청소)
                await _deleteImageFromAppDirectory(receipt.imagePath);

                setState(() {
                  _receiptEvents[eventDay]?.remove(receipt);
                  _selectedEvents = _getEventsForDay(_selectedDay!);
                });
                _calculateMonthlyTotal(_focusedDay);
                await _saveData();
                Navigator.pop(alertContext); // 확인창 닫기
                Navigator.pop(dialogContext); // 상세창 닫기
              },
              child: const Text("삭제", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  // [추가] 모든 데이터를 삭제하는 함수 (전체 초기화)
  void _clearAllData() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("전체 삭제"),
          content: const Text("캘린더의 모든 영수증 내역을 삭제하시겠습니까?\n(이 작업은 되돌릴 수 없습니다.)"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("취소"),
            ),
            TextButton(
              onPressed: () async {
                // 1. 메모리 상의 데이터 초기화
                setState(() {
                  _receiptEvents.clear(); // 캘린더 데이터 삭제
                  _selectedEvents.clear(); // 하단 리스트 삭제
                  _monthlyTotal = "0"; // 총액 초기화
                });

                // 2. 영구 저장소(메모장) 데이터 삭제
                final prefs = await SharedPreferences.getInstance();
                await prefs.remove('receipt_data');

                Navigator.pop(context); // 팝업 닫기

                // 안내 메시지 (선택 사항)
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("모든 데이터가 삭제되었습니다.")),
                );
              },
              child: const Text("모두 삭제", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('영수증 캘린더'),
        backgroundColor: Colors.indigo,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_forever), // 휴지통 아이콘
            onPressed: _clearAllData, // 전체 삭제 함수 연결
            tooltip: '전체 삭제',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _navigateToAddReceiptScreen,
        backgroundColor: Colors.green,
        child: const Icon(Icons.add_a_photo, color: Colors.white),
      ),
      body: SingleChildScrollView(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 1. 월별 총 지출 (기존과 동일)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.indigo[50],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${_focusedDay.month}월 총 지출',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.indigo[700],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$_monthlyTotal 원',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 2. 캘린더 위젯
                TableCalendar(
                  locale: 'ko_KR',
                  firstDay: DateTime.utc(2020, 1, 1),
                  lastDay: DateTime.utc(2030, 12, 31),
                  focusedDay: _focusedDay,
                  calendarFormat: CalendarFormat.month,
                  // formatButtonVisible: false, // 이전 버전 호환 문제로 headerStyle로 이동
                  headerStyle: HeaderStyle(
                    formatButtonVisible: false,
                    titleCentered: true,
                  ),
                  availableGestures: AvailableGestures.all,
                  selectedDayPredicate: (day) {
                    return isSameDay(_selectedDay, day);
                  },
                  // [수정] 날짜를 선택했을 때의 로직
                  onDaySelected: (selectedDay, focusedDay) {
                    setState(() {
                      _selectedDay = selectedDay;
                      _focusedDay = focusedDay;
                      // [핵심] 선택된 날짜가 바뀌었으니, 아래에 보여줄 리스트를 업데이트합니다.
                      _selectedEvents = _getEventsForDay(selectedDay);
                    });
                  },
                  // [수정] 캘린더 '월' 변경 시 총액 재계산 (2단계)
                  onPageChanged: (focusedDay) {
                    _focusedDay = focusedDay;
                    // [수정] 0으로 리셋하는 대신, '새로운 달'의 총액을 계산
                    _calculateMonthlyTotal(focusedDay);
                  },
                  eventLoader: (day) {
                    return _getEventsForDay(day);
                  },
                ),

                // [추가] 구분선
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 20),

                // [추가] 선택된 날짜의 영수증 목록 (ListView)
                Text(
                  // '2025년 11월 9일' 형식으로 날짜 표시
                  "${_selectedDay?.year ?? 0}년 ${_selectedDay?.month ?? 0}월 ${_selectedDay?.day ?? 0}일 지출 내역",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                // [핵심] 영수증 리스트를 보여주는 부분
                _selectedEvents.isEmpty
                    ? Text("이 날에는 지출 내역이 없습니다.") // 1. 내역이 없을 때
                    : ListView.builder(
                        // [중요] ListView가 스크롤뷰 안에 있으므로,
                        // 크기를 줄이고(shrinkWrap) 스크롤 기능을 끕니다(physics).
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _selectedEvents.length,
                        itemBuilder: (context, index) {
                          final receipt = _selectedEvents[index];

                          // 2. 내역이 있을 때: 리스트 타일 생성
                          return Card(
                            // [추가] 보기 좋게 카드로 감싸기
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            child: ListTile(
                              leading: Icon(
                                Icons.receipt_long,
                                color: Colors.indigo,
                              ),
                              title: Text(receipt.storeName),
                              subtitle: Text("${receipt.totalPrice} 원"),
                              trailing: Icon(Icons.arrow_forward_ios, size: 16),
                              // [추가] 리스트 타일을 탭하면 상세 팝업 띄우기
                              onTap: () {
                                _showReceiptDetails(receipt);
                              },
                            ),
                          );
                        },
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
