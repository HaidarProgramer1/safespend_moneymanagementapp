import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:safespend/UTAMA/ANALISIS/analisispage.dart';
import 'package:safespend/UTAMA/CREATE/create_anggaran.dart';
import 'package:safespend/UTAMA/CREATE/create_page.dart';
import 'package:safespend/UTAMA/CREATE/create_utang.dart';
import 'package:safespend/UTAMA/HOME/homepage.dart';
import 'package:safespend/UTAMA/PROFILE/Profilepage.dart';
import 'package:safespend/UTAMA/TRANSAKSI/transaksipage.dart';
import 'package:safespend/CHATBOT/chatbot.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart'; // pastikan import ini
class BottomNavBar extends StatefulWidget {
  final int initialIndex;
  const BottomNavBar({
    super.key,
    this.initialIndex = 0,
  });

  @override
  State<BottomNavBar> createState() => _BottomNavBarState();
}

class _BottomNavBarState extends State<BottomNavBar> {
  late int _currentIndex;
  DateTime? _lastBackPressed;
String? userRole;
String? mainUserId;
  final List<Widget> _pages = [
    HomePage(),
    TransaksiPage(),
    const SizedBox(), // Kosong untuk CREATE
    AnalisisPage(),
    const ProfilePage(),
  ];

  //FUNGSI BACK KE BOTTOMNAVBAR PAGE
  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _loadSessionData(); // Tambahkan ini
  }
void _loadSessionData() async {
  final prefs = await SharedPreferences.getInstance();
  setState(() {
    userRole = prefs.getString('role');
    mainUserId = prefs.getString('mainUserId');
  });

  print('ROLE: $userRole');
  print('MAIN UID: $mainUserId');
}
  // Fungsi untuk KELUAR APLIKASI
  Future<bool> _onWillPop() async {
    final now = DateTime.now();
    const maxDuration = Duration(seconds: 2);

    if (_lastBackPressed == null ||
        now.difference(_lastBackPressed!) > maxDuration) {
      _lastBackPressed = now;

      // Tampilkan snackbar atau toast
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tekan sekali lagi untuk keluar',
          ),
          backgroundColor: Colors.red,
        ),
      );

      return false; // Tidak keluar aplikasi
    }

    // Keluar aplikasi
    SystemNavigator.pop();
    return true;
  }

  void _onItemTapped(int index) {
    if (index == 2) {
      _showModal();
    } else {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  void _showModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30.r)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.fromLTRB(12.h, 0.h, 12.h, 28.h),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15.r),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading:
                        const Icon(Icons.add_card_rounded, color: Colors.black),
                    title: Text(
                      "Tambah Transaksi",
                      style: TextStyle(
                        fontFamily: 'OpenSans 1',
                        fontSize: 14.sp,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              const CreatePage(type: "pemasukan"),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1, thickness: 1),
                  ListTile(
                    leading:
                        const Icon(Icons.book_rounded, color: Colors.black),
                    title: Text(
                      "Hutang Dan Piutang",
                      style: TextStyle(
                        fontFamily: 'OpenSans 1',
                        fontSize: 14.sp,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              const CreateUtang(type: "Hutang"),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1, thickness: 1),
                  ListTile(
                    leading:
                        const Icon(Icons.savings_outlined, color: Colors.black),
                    title: Text(
                      "Tambah Anggaran",
                      style: TextStyle(
                        fontFamily: 'OpenSans 1',
                        fontSize: 14.sp,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const CreateAnggaran(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    double fabSize = screenWidth * 0.15;
    if (fabSize > 70) fabSize = 70;

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        extendBody: true,
        body: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _pages[_currentIndex],
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: child,
                );
              },
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 35,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                height: 60.h,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(20.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.35),
                      blurRadius: 8,
                    )
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _navBarItem(Icons.home, 0),
                    _navBarItem(Icons.assignment, 1),
                    SizedBox(width: fabSize),
                    _navBarItem(Icons.bar_chart, 3),
                    _navBarItem(Icons.person, 4),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 55,
              child: SizedBox(
                height: fabSize,
                width: fabSize,
                child: FloatingActionButton(
                  heroTag: "mainFAB",
                  onPressed: _showModal,
                  backgroundColor: const Color(0xFF03346E),
                  elevation: 8,
                  shape: const CircleBorder(),
                  child: const Icon(Icons.add_rounded,
                      size: 40, color: Colors.white),
                ),
              ),
            ),
            DraggableFloatingButton(),
          ],
        ),
      ),
    );
  }

  Widget _navBarItem(IconData icon, int index) {
    return IconButton(
      icon: Icon(
        icon,
        color: _currentIndex == index ? const Color(0xFF03346E) : Colors.black,
      ),
      onPressed: () => _onItemTapped(index),
    );
  }
}

class DraggableFloatingButton extends StatefulWidget {
  const DraggableFloatingButton({super.key});

  @override
  State<DraggableFloatingButton> createState() =>
      _DraggableFloatingButtonState();
}

class _DraggableFloatingButtonState extends State<DraggableFloatingButton>
    with SingleTickerProviderStateMixin {
  late Offset position;
  bool isDragging = false;
  bool isTapped = false;

  final double buttonSize = 60;
  final double margin = 16;
  final double navbarHeight = 105;
  final double snapPadding = 25;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _resetPosition();
    });
  }

  /// Reset FLOATING saat halaman kembali aktif
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent) {
      // Halaman ini aktif kembali, reset posisi
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _resetPosition();
      });
    }
  }

  void _resetPosition() {
    final screenSize = MediaQuery.of(context).size;
    setState(() {
      position = Offset(
        screenSize.width - buttonSize - snapPadding,
        screenSize.height - 175,
      );
    });
  }

  void _handleDragEnd(Size screenSize) {
    final double safeTop = position.dy.clamp(
      margin + kToolbarHeight,
      screenSize.height - navbarHeight - buttonSize - margin,
    );

    final double snapLeft =
        (position.dx + buttonSize / 2) < screenSize.width / 2
            ? snapPadding
            : screenSize.width - buttonSize - snapPadding;

    setState(() {
      position = Offset(snapLeft, safeTop);
      isDragging = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;

    final scale = isDragging
        ? 0.9
        : isTapped
            ? 0.99
            : 1.0;

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 0),
      curve: Curves.easeOut,
      left: position.dx,
      top: position.dy,
      child: GestureDetector(
        onPanStart: (_) => setState(() => isDragging = true),
        onPanUpdate: (details) {
          setState(() {
            position += details.delta;
          });
        },
        onPanEnd: (_) => _handleDragEnd(screenSize),
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 100),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            elevation: 4,
            child: InkWell(
              onTapDown: (_) => setState(() => isTapped = true),
              onTapUp: (_) => setState(() => isTapped = false),
              onTapCancel: () => setState(() => isTapped = false),
              onTap: () async {
                await Navigator.of(context).push(
                  PageRouteBuilder(
                    pageBuilder: (_, __, ___) => Chatbot(),
                    transitionsBuilder: (_, animation, __, child) =>
                        FadeTransition(opacity: animation, child: child),
                    transitionDuration: const Duration(milliseconds: 300),
                  ),
                );
              },
              customBorder: const CircleBorder(),
              splashColor: Colors.white24,
              highlightColor: Colors.white10,
              child: Container(
                width: buttonSize,
                height: buttonSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF03346E)
                      .withOpacity(isDragging ? 0.9 : 0.65),
                ),
                child: Center(
                  child: Image.asset(
                    'assets/images/chat.png',
                    width: 28.w,
                    height: 28.h,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
