import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'api_service.dart'; // 가짜 서비스
import 'main.dart';

// [새 화면] 영수증 추가 화면
class AddReceiptScreen extends StatefulWidget {
  const AddReceiptScreen({super.key});

  @override
  State<AddReceiptScreen> createState() => _AddReceiptScreenState();
}

class _AddReceiptScreenState extends State<AddReceiptScreen> {
  // [이사 온 변수들]
  XFile? _image;
  final ImagePicker _picker = ImagePicker();
  final ApiService _apiService = ApiService();
  String _scanResult = "아직 분석 결과가 없습니다.";
  bool _isLoading = false;

  // [이사 온 함수] 갤러리에서 이미지 가져오기
  Future<void> _pickImageFromGallery() async {
    try {
      final XFile? pickedImage = await _picker.pickImage(
        source: ImageSource.gallery,
      );
      if (pickedImage != null) {
        setState(() {
          _image = pickedImage;
          _scanResult = "이미지가 선택되었습니다. 분석 버튼을 누르세요.";
        });
      }
    } catch (e) {
      print("이미지 선택 오류: $e");
    }
  }

  // [이사 온 함수] 카메라로 사진 찍기
  Future<void> _pickImageFromCamera() async {
    try {
      final XFile? pickedImage = await _picker.pickImage(
        source: ImageSource.camera,
      );
      if (pickedImage != null) {
        setState(() {
          _image = pickedImage;
          _scanResult = "이미지가 선택되었습니다. 분석 버튼을 누르세요.";
        });
      }
    } catch (e) {
      print("카메라 촬영 오류: $e");
    }
  }

  // [이사 온 함수] '가짜' 서버로 전송하는 함수
  Future<void> _uploadAndScanImage() async {
    if (_image == null) {
      setState(() {
        _scanResult = "먼저 이미지를 선택해주세요!";
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _scanResult = "분석 중입니다...";
    });

    try {
      // 1. 서버로 전송하고 결과 받기
      final Map<String, dynamic> result = await _apiService.sendReceiptImage(
        _image!,
      );

      // ★★★ [여기가 핵심 수정!] ★★★
      // 서버가 'error'라는 키를 보냈는지 먼저 검사합니다.
      if (result.containsKey("error")) {
        setState(() {
          _scanResult = "오류 발생: ${result['error']}";
        });
      } else {
        // [수정] Receipt 객체 생성 시 '이미지 경로'도 함께 저장
        final newReceipt = Receipt(
          result['store_name'],
          result['total_price'],
          result['date'],
          _image!.path, // [핵심!] 현재 찍은 사진의 경로를 저장
        );

        _scanResult = "분석 완료!";

        await Future.delayed(Duration(seconds: 1));
        if (!mounted) return;
        Navigator.pop(context, newReceipt);
      }
    } catch (e) {
      setState(() {
        _scanResult = "전송 오류: $e";
      });
      print("에러 상세 내용: $e");
    }

    setState(() {
      _isLoading = false;
    });
  }

  // [새 화면] UI 구성
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 1. 새 화면의 상단 바
      appBar: AppBar(
        title: const Text('새 영수증 추가'),
        backgroundColor: Colors.green, // 메인 화면과 색 구분
      ),
      // 2. [이사 온 UI] - 기존 main.dart의 body 부분
      body: SingleChildScrollView(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 1. 선택된 이미지를 보여주는 영역
                _image == null
                    ? Container(
                        height: 300,
                        width: double.infinity,
                        color: Colors.grey[200],
                        child: const Center(
                          child: Text(
                            '아직 선택된 이미지가 없습니다.',
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                      )
                    : Image.file(File(_image!.path), height: 300),

                const SizedBox(height: 30),

                // 2. 갤러리/카메라 버튼
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton(
                      onPressed: _pickImageFromGallery,
                      child: const Text('갤러리 선택'),
                    ),
                    ElevatedButton(
                      onPressed: _pickImageFromCamera,
                      child: const Text('카메라 촬영'),
                    ),
                  ],
                ),

                const SizedBox(height: 30),

                // 3. 서버로 전송하는 버튼
                ElevatedButton(
                  onPressed: _isLoading ? null : _uploadAndScanImage,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 50,
                      vertical: 15,
                    ),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          '이 영수증 분석하기!',
                          style: TextStyle(fontSize: 18, color: Colors.white),
                        ),
                ),

                const SizedBox(height: 30),
                const Divider(),
                const SizedBox(height: 20),

                // 4. 서버 분석 결과를 보여주는 영역
                Text(
                  _scanResult,
                  style: const TextStyle(fontSize: 16),
                  textAlign: TextAlign.left,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
