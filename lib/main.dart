import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

void main() => runApp(const MaterialApp(home: Home()));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  String text = 'اختار صورة بطاقة';

  Future<void> pick() async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (img == null) return;
    final reader = TextRecognizer(script: TextRecognitionScript.latin);
    final result = await reader.processImage(InputImage.fromFilePath(img.path));
    await reader.close();
    setState(() => text = result.text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('PEStaktik')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Text(text),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: pick,
          child: const Icon(Icons.image),
        ),
      );
}
