import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:safespend/navbar.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:safespend/CHATBOT/gemini_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/LOGIN/user_helper.dart';

class Chatbot extends StatefulWidget {
  @override
  _ChatbotState createState() => _ChatbotState();
}

class _ChatbotState extends State<Chatbot> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, String>> _messages = [];
  bool _isLoading = false;
  bool _sessionStarted = false;
  String? _currentSessionDocId;
  String _conversationContext = ''; //  menyimpan percakapan
  String? userId; // Ubah dari langsung menggunakan FirebaseAuth

  @override
  void initState() {
    super.initState();
    _messages.add({
      "role": "bot",
      "text":
          "Halo! 👋 Saya adalah SafeAssistant, asisten virtual keuangan Anda. Saya siap membantu dalam hal keuangan pribadi, anggaran, investasi dan lainnya. Silakan mulai dengan pertanyaan Anda 😊",
    });

    _initializeUserId(); // Initialize userId menggunakan UserHelper
    _createNewSessionDocument();
  }

  // Method baru untuk initialize userId
  Future<void> _initializeUserId() async {
    try {
      final effectiveUid = await UserHelper.getEffectiveUserUid();
      setState(() {
        userId = effectiveUid;
      });
    } catch (e) {
      print('Error initializing user ID: $e');
      // Fallback ke current user jika error
      setState(() {
        userId = FirebaseAuth.instance.currentUser?.uid;
      });
    }
  }

  Future<void> _showChatHistory() async {
    // Pastikan userId sudah terinisialisasi
    if (userId == null || userId!.isEmpty) {
      await _initializeUserId();
      if (userId == null || userId!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: User tidak terdeteksi')),
        );
        return;
      }
    }

    final querySnapshot = await FirebaseFirestore.instance
        .collection('chatbot')
        .where('userId', isEqualTo: userId)
        .orderBy('tanggal', descending: true)
        .get();

    final sessions = querySnapshot.docs;
    showModalBottomSheet(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
        ),
        context: context,
        builder: (context) =>
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: EdgeInsets.all(20.r),
                child: Text(
                  "History Chat",
                  style: TextStyle(
                    fontSize: 19.sp,
                    fontFamily: "OpenSans",
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: sessions.length,
                  separatorBuilder: (context, index) => Divider(
                    color: Colors.grey.shade400,
                    thickness: 0.8,
                  ),
                  itemBuilder: (context, index) {
                    final session = sessions[index];
                    final title = session['title'] ?? 'Percakapan';
                    final tanggal = (session['tanggal'] as Timestamp).toDate();

                    final formattedDate =
                        DateFormat('dd MMM yyyy, HH:mm').format(tanggal);

                    return InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        final messages = List<Map<String, dynamic>>.from(
                            session['messages'] ?? []);

                        setState(() {
                          _messages.clear();
                          _messages.addAll(messages.map((e) => {
                                'role': e['role']?.toString() ?? '',
                                'text': e['text']?.toString() ?? '',
                              }));
                          _currentSessionDocId = session.id;
                          _sessionStarted = true;

                          // Restore context dari session yang dipilih
                          _conversationContext =
                              session['conversationContext'] ?? '';
                        });
                      },
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16.w),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(width: 16.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(height: 4.h),
                                  Text(
                                    title,
                                    style: TextStyle(fontFamily: "OpenSans 1"),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    formattedDate,
                                    style: TextStyle(
                                      fontFamily: "OpenSans 2",
                                      color: Colors.grey[400],
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete, color: Colors.red),
                              onPressed: () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    backgroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.zero,
                                    ),
                                    contentPadding: const EdgeInsets.fromLTRB(
                                        24, 20, 24, 0),
                                    content: SizedBox(
                                      height: 80.h,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Hapus Riwayat',
                                            style: TextStyle(
                                              fontFamily: 'SfPro',
                                              fontSize: 20.sp,
                                            ),
                                          ),
                                          SizedBox(height: 12.h),
                                          Text(
                                              'Apakah Anda yakin ingin menghapus riwayat ini?'),
                                        ],
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        style: TextButton.styleFrom(
                                            foregroundColor: Colors.grey),
                                        child: Text(
                                          'BATAL',
                                          style: TextStyle(
                                            fontFamily: 'SfPro',
                                            color: Colors.black,
                                            fontSize: 13.sp,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        style: TextButton.styleFrom(
                                            foregroundColor: Colors.red),
                                        child: Text(
                                          'HAPUS',
                                          style: TextStyle(
                                            fontFamily: 'SfPro',
                                            fontSize: 13.sp,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );

                                if (confirm == true) {
                                  await FirebaseFirestore.instance
                                      .collection('chatbot')
                                      .doc(session.id)
                                      .delete();
                                  Navigator.pop(context); // Tutup modal

                                  if (_currentSessionDocId == session.id) {
                                    setState(() {
                                      _messages.clear();
                                      _sessionStarted = false;
                                      _currentSessionDocId = null;
                                      _conversationContext = '';
                                    });
                                    _createNewSessionDocument();
                                  }
                                  setState(() {
                                    sessions.removeAt(index);
                                  });
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              )
            ]));
  }

  Future<void> _sendMessage() async {
    // Pastikan userId sudah terinisialisasi
    if (userId == null || userId!.isEmpty) {
      await _initializeUserId();
      if (userId == null || userId!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: User tidak terdeteksi')),
        );
        return;
      }
    }

    //CEK SEDANG LOADING/KOSONG
    if (_isLoading) return;
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    //Tambahkan pesan pengguna ke field _messages.
    setState(() {
      _messages.add({"role": "user", "text": text});
      _isLoading = true;
    });

    _controller.clear();
    //Jika sesi baru, simpan metadata awal (title, tanggal, userId) ke Firestore.
    if (!_sessionStarted) {
      final now = DateTime.now();
      await FirebaseFirestore.instance
          .collection('chatbot')
          .doc(_currentSessionDocId)
          .set({
        'tanggal': now,
        'title': text,
        'messages': [],
        'userId': userId,
        'conversationContext': '',
      });
      _sessionStarted = true;
    }

    //BUAT PROMPT BERDASARKAN PERCAKAPAN 1 TERAKHIR
    final contextualPrompt = _buildContextualPrompt(text);

    // KIRIM KE FIRESTORE UNTUK DIPROSES AI
    final botReply = await GeminiService.generateReply(contextualPrompt);

    //BOT MENJAWAB
    setState(() {
      _messages.add({"role": "bot", "text": botReply});
      _isLoading = false;
    });

    // UPDATE DAN MENYIMPAN CONVERSATION PERCAKAPAN TERAKHIR UNTUK PERTANYAAN SELANJUTNYA
    _updateConversationTerakhir(text, botReply);

    //SIMPAN SEMUA UPDATE PERCAKAPAN KE FIRESTORE
    await _updateSessionDocument();
  }

  void _updateConversationTerakhir(String userMessage, String botReply) {
    _conversationContext = 'Pengguna: $userMessage\nAssistant: $botReply';
  }

  // MEMBUAT PROMPT LENGKAP YANG DIKIRIM KE GEMINI
  String _buildContextualPrompt(String currentMessage) {
    String basePrompt =
        "Kamu adalah asisten virtual profesional bernama **SafeAssistant**, ahli dalam keuangan pribadi, manajemen uang, investasi, dan aset digital (seperti crypto dan saham). ";

    //SAVE PERTANYAAN SEBELUMNYA UNTUK MENGOLAH JAWABAN PERTANYAAN DAN JAWABAN TERAKHIR
    if (_conversationContext.isNotEmpty) {
      basePrompt +=
          "Berikut adalah konteks percakapan sebelumnya:\n\n$_conversationContext\n\n";
      basePrompt +=
          "Berdasarkan konteks percakapan di atas, jawab pertanyaan berikut dengan mempertimbangkan topik yang telah dibahas sebelumnya. ";
      basePrompt +=
          "Jika pertanyaan baru masih berkaitan dengan topik sebelumnya, kaitkan jawabanmu dengan informasi yang telah dibahas. ";
    }

    //SISTEM PERATURAN PROMPTNYA
    basePrompt +=
        "Jika pengguna bertanya hal di luar keuangan, tetap arahkan jawabannya agar relevan ke topik keuangan, manajemen uang, investasi, dan aset digital (seperti crypto dan saham). ";
    basePrompt +=
        "Misalnya, jika mereka bertanya soal liburan, arahkan ke cara mengatur budget liburan. ";
    basePrompt +=
        "Jika topiknya tidak bisa diarahkan atau topik yang singkat, jawab dengan sopan bahwa kamu hanya membantu dalam hal finansial dan jawablah dengan paragraf singkat. ";
    basePrompt +=
        "Tampilkan jawaban dengan struktur rapi dan mudah dibaca. Gunakan penekanan **bold** untuk poin penting jika perlu. ";
    basePrompt +=
        "Jawaban HARUS maksimal dalam 3 paragraf panjang (setiap paragraf tidak lebih dari 4 kalimat, jika jawaban sekiranya memerlukan poin, jawablah). ";
    basePrompt +=
        "Jangan memberikan penjelasan panjang yang bertele tele, ringkas dan langsung pada intinya. ";

    return basePrompt + "Pertanyaan: $currentMessage";
  }

  Future<void> _createNewSessionDocument() async {
    final docRef = FirebaseFirestore.instance.collection('chatbot').doc();
    _currentSessionDocId = docRef.id;

    _conversationContext = '';
    _sessionStarted = false;
  }

  Future<void> _updateSessionDocument() async {
    if (_currentSessionDocId == null) return;
    final firstUserMsg = _messages.firstWhere((e) => e['role'] == 'user',
        orElse: () => {'text': 'Percakapan'});
    await FirebaseFirestore.instance
        .collection('chatbot')
        .doc(_currentSessionDocId)
        .update({
      'title': firstUserMsg['text'],
      'messages': _messages,
      'conversationContext': _conversationContext,
    });
  }

  @override
  void dispose() {
    _updateSessionDocument();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
        onWillPop: () async {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => BottomNavBar(initialIndex: 0)),
          );
          return false;
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFF1F2F3),
          appBar: AppBar(
            backgroundColor: const Color(0xFF021526),
            elevation: 6,
            shadowColor: Colors.black,
            leading: IconButton(
              icon: Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                      builder: (_) => BottomNavBar(initialIndex: 0)),
                );
              },
            ),
            automaticallyImplyLeading:
                false, // memastikan ikon back tidak muncul
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  "SafeAssistant",
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'OpenSans',
                    fontSize: 20.sp,
                  ),
                ),
                Text(
                  "Powered by Gemini",
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12.sp,
                  ),
                ),
              ],
            ),
            centerTitle: true,
            actions: [
              IconButton(
                icon: Icon(Icons.history, color: Colors.white),
                onPressed: _showChatHistory,
                tooltip: 'Riwayat Chat',
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    reverse: true,
                    padding: EdgeInsets.only(top: 20.h),
                    itemCount: _messages.length + (_isLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (_isLoading && index == 0) {
                        return Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 26.w, vertical: 8.h),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 20.w,
                                height: 20.h,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.w,
                                  color: Colors.black54,
                                ),
                              ),
                              SizedBox(width: 10.w),
                              Text("Sedang memproses...",
                                  style: TextStyle(
                                      color: Colors.black54,
                                      fontFamily: "Opensans 2")),
                            ],
                          ),
                        );
                      }

                      final msg = _messages[_messages.length -
                          1 -
                          (index - (_isLoading ? 1 : 0))];
                      final isUser = msg["role"] == "user";

                      return Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 16.w, vertical: 8.h),
                        child: Column(
                          crossAxisAlignment: isUser
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.of(context).size.width * 0.75,
                              ),
                              child: Container(
                                padding: EdgeInsets.all(12.r),
                                decoration: BoxDecoration(
                                  color:
                                      isUser ? Color(0xFF03346E) : Colors.white,
                                  borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(12),
                                    topRight: Radius.circular(12),
                                    bottomLeft: isUser
                                        ? Radius.circular(12)
                                        : Radius.circular(0),
                                    bottomRight: isUser
                                        ? Radius.circular(0)
                                        : Radius.circular(12),
                                  ),
                                ),
                                child: RichText(
                                  text: _formatText(
                                    msg["text"] ?? "",
                                    isUser ? Colors.white : Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.copy,
                                  size: 18.sp, color: Colors.grey),
                              onPressed: () {
                                Clipboard.setData(
                                    ClipboardData(text: msg["text"]!));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text("Disalin ke clipboard")),
                                );
                              },
                            )
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(16.r),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          decoration: InputDecoration(
                            hintText: "Katakan Sesuatu...",
                            hintStyle: TextStyle(
                                color: Colors.black.withOpacity(0.4),
                                fontFamily: 'OpenSans 2'),
                            filled: true,
                            fillColor: Colors.white,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  BorderSide(color: Colors.grey.shade400),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                  color: Color(0xFF03346E), width: 2.w),
                            ),
                          ),
                          onSubmitted: (_) => _sendMessage(),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Container(
                        decoration: BoxDecoration(
                          color: Color(0xFF03346E),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          icon: Icon(Icons.send, color: Colors.white),
                          onPressed: _sendMessage,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ));
  }

  TextSpan _formatText(String text, Color color) {
    final boldRegex = RegExp(r'\*\*(.*?)\*\*');
    final spans = <TextSpan>[];
    int start = 0;

    for (final match in boldRegex.allMatches(text)) {
      if (match.start > start) {
        spans.add(TextSpan(
          text: text.substring(start, match.start),
          style: TextStyle(color: color),
        ));
      }
      spans.add(TextSpan(
        text: match.group(1),
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ));
      start = match.end;
    }

    if (start < text.length) {
      spans.add(TextSpan(
        text: text.substring(start),
        style: TextStyle(color: color),
      ));
    }

    return TextSpan(children: spans);
  }
}