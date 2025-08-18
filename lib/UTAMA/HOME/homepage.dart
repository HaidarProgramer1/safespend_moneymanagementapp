import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:safespend/UTAMA/HOME/hutang.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/Tanggal/formatdate.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:safespend/LOGIN/user_helper.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  int pemasukanTotal = 0;
  int pengeluaranTotal = 0;
  int jumlah = 0;
  int totalHutang = 0;
  int totalPiutang = 0;
  String firstName = '';
  bool isDropdownOpen = false;
  int pemasukanBulanan = 0;
  int pengeluaranBulanan = 0;
  // Untuk transaksi terakhir
  List<Map<String, dynamic>> todayTransactions = [];
  int currentPage = 0;
  int transactionsPerPage = 5;

  String effectiveUid = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    initializeDateFormatting('id_ID', null);
    _initializeUser(); // Tambahkan ini
  }

  // Tambahkan method baru ini
  Future<void> _initializeUser() async {
    try {
      final uid = await UserHelper.getEffectiveUserUid();
      if (mounted) {
        setState(() {
          effectiveUid = uid;
        });
      }
    } catch (e) {
      print('Error initializing user: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      setState(() {});
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        fetchData();
      }
    });
  }

  void _calculateMonthlyTransactions(List<QueryDocumentSnapshot> docs) {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final endOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59);

    int pemasukan = 0;
    int pengeluaran = 0;

    for (var doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      final jumlahTransaksi = data['jumlah'] ?? 0;
      final type = data['type'] ?? '';

      final waktuTimestamp = data['waktu'] as Timestamp?;
      final createdAtTimestamp = data['createdAt'] as Timestamp?;
      final timestamp = waktuTimestamp ?? createdAtTimestamp;

      if (timestamp != null) {
        final transDate = timestamp.toDate();
        if (transDate.isAfter(startOfMonth) && transDate.isBefore(endOfMonth)) {
          int finalJumlah =
              (jumlahTransaksi is num) ? jumlahTransaksi.toInt() : 0;

          if (type == 'pemasukan') {
            pemasukan += finalJumlah;
          } else if (type == 'pengeluaran') {
            pengeluaran += finalJumlah;
          }
        }
      }
    }

    pemasukanBulanan = pemasukan;
    pengeluaranBulanan = pengeluaran;
  }

  int _calculateTotalHutang(Map<String, dynamic> data) {
    int totalHutang =
        (data['jumlah'] ?? 0) is num ? (data['jumlah'] as num).toInt() : 0;
    for (int i = 1; i <= 10; i++) {
      final bayarField = data['bayar$i'];
      if (bayarField != null && bayarField is Map<String, dynamic>) {
        totalHutang -= (bayarField['jumlah'] ?? 0) is num
            ? (bayarField['jumlah'] as num).toInt()
            : 0;
      }
    }
    return totalHutang > 0 ? totalHutang : 0;
  }

  int _calculateTotalPiutang(Map<String, dynamic> data) {
    int totalPiutang =
        (data['jumlah'] ?? 0) is num ? (data['jumlah'] as num).toInt() : 0;
    for (int i = 1; i <= 10; i++) {
      final bayarField = data['bayar$i'];
      if (bayarField != null && bayarField is Map<String, dynamic>) {
        totalPiutang -= (bayarField['jumlah'] ?? 0) is num
            ? (bayarField['jumlah'] as num).toInt()
            : 0;
      }
    }
    return totalPiutang; // Total piutang bisa lebih dari 0
  }

  Future<void> fetchData() async {
    try {
      final effectiveUid = await UserHelper.getEffectiveUserUid();

      // Untuk username, gunakan UID sendiri langsung
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid) // Gunakan UID sendiri untuk username
            .get();

        if (userDoc.exists) {
          final fullName = userDoc.data()?['username'] ?? '';
          firstName = fullName.split(' ').first;
        }
      }

      // Sisa data tetap menggunakan effectiveUid
      final transSnapshot = await FirebaseFirestore.instance
          .collection('transactions')
          .where('user_id', isEqualTo: effectiveUid)
          .get();

      int pemasukan = 0;
      int pengeluaran = 0;
      List<Map<String, dynamic>> todayTrans = [];

      final today = DateTime.now();
      final startOfDay = DateTime(today.year, today.month, today.day);
      final endOfDay = DateTime(today.year, today.month, today.day, 23, 59, 59);

      for (var doc in transSnapshot.docs) {
        final data = doc.data();
        final jumlahTransaksi = data['jumlah'] ?? 0;
        final type = data['type'] ?? '';

        final waktuTimestamp = data['waktu'] as Timestamp?;
        final createdAtTimestamp = data['createdAt'] as Timestamp?;
        final timestamp = waktuTimestamp ?? createdAtTimestamp;

        int finalJumlah =
            (jumlahTransaksi is num) ? jumlahTransaksi.toInt() : 0;

        if (type == 'pemasukan') {
          pemasukan += finalJumlah;
        } else if (type == 'pengeluaran') {
          pengeluaran += finalJumlah;
        }

        if (timestamp != null) {
          final transDate = timestamp.toDate();
          if (transDate.isAfter(startOfDay) && transDate.isBefore(endOfDay)) {
            Map<String, dynamic>? kategoriData;
            String kategoriNama = 'Lainnya';

            final kategoriField = data['kategori'];
            if (kategoriField != null) {
              if (kategoriField is Map<String, dynamic>) {
                kategoriData = kategoriField;
                kategoriNama = kategoriData['nama']?.toString() ?? 'Lainnya';
              } else if (kategoriField is String) {
                kategoriNama = kategoriField;
                kategoriData = null;
              }
            }

            todayTrans.add({
              'id': data['id'] ?? doc.id,
              'type': type,
              'jumlah': finalJumlah,
              'kategori': kategoriNama,
              'catatan': data['catatan']?.toString() ?? '',
              'timestamp': transDate,
              'kategori_data': kategoriData,
            });
          }
        }
      }

      todayTrans.sort((a, b) => b['timestamp'].compareTo(a['timestamp']));
      final hutangSnapshot = await FirebaseFirestore.instance
          .collection('hutang')
          .where('user_id', isEqualTo: effectiveUid)
          .get();

      int hutang = 0;
      for (var doc in hutangSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        hutang += _calculateTotalHutang(data);
      }

      final piutangSnapshot = await FirebaseFirestore.instance
          .collection('piutang')
          .where('user_id', isEqualTo: effectiveUid)
          .get();

      int piutang = 0;
      for (var doc in piutangSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        piutang -= _calculateTotalPiutang(data);
      }
      if (mounted) {
        setState(() {
          pemasukanTotal = pemasukan;
          pengeluaranTotal = pengeluaran;

          // Tetap update data bulanan
          _calculateMonthlyTransactions(transSnapshot.docs);

          totalHutang = hutang;
          totalPiutang = piutang;
          todayTransactions = todayTrans;
          currentPage = 0;

          // Hitung total saldo dengan data yang benar
          jumlah = (pemasukanTotal + totalHutang) -
              (pengeluaranTotal + totalPiutang);
        });
      }
    } catch (e) {
      print('Error fetching data: $e');
    }
  }

  String formatCurrency(int amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp. ',
      decimalDigits: 0,
    ).format(amount);
  }

  //MENGATUR PEMBUATAN .0 DIBELAKANG SALDO
  String formatTotalSaldo(int amount) {
    if (amount.abs() >= 1000000000000) {
      double value = amount / 1000000000000.0;
      return 'Rp. ${value.toStringAsFixed(value == value.truncate() ? 0 : 0)} Triliun';
    } else {
      return formatCurrency(amount);
    }
  }

  String formatCurrencyCompact(int amount) {
    if (amount.abs() >= 1000000000000) {
      // Trilliun
      double value = amount / 1000000000000.0;
      return 'Rp. ${value.toStringAsFixed(value == value.truncate() ? 0 : 0)} Triliun';
    } else if (amount.abs() >= 1000000000) {
      // Miliar
      double value = amount / 1000000000.0;
      return 'Rp. ${value.toStringAsFixed(value == value.truncate() ? 0 : 0)} Miliar';
    } else if (amount.abs() >= 1000000) {
      // Juta
      double value = amount / 1000000.0;
      return 'Rp. ${value.toStringAsFixed(value == value.truncate() ? 0 : 0)} Juta';
    } else {
      return formatCurrency(amount);
    }
  }

  String formatTime(DateTime dateTime) {
    return DateFormat('HH:mm').format(dateTime);
  }

  String formatDateTime(DateTime dateTime) {
    return DateFormat('dd MMM yyyy, HH:mm').format(dateTime);
  }

  Widget _DetailRincian(
    String label,
    int amount,
    Color valueColor,
    IconData icon,
    Color iconColor,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'OpenSans 1',
            fontSize: 13.sp,
            color: const Color(0xFF666666),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14.sp,
              color: iconColor,
            ),
            SizedBox(width: 6.w),
            Text(
              formatCurrency(amount),
              style: TextStyle(
                fontFamily: 'Lato',
                fontSize: 13.sp,
                color: valueColor,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Helper function untuk mendapatkan icon dari kategori
  IconData _getCategoryIcon(Map<String, dynamic>? kategoriData) {
    final iconName = kategoriData?['icon'] as String?;
    return iconMap[iconName] ?? FontAwesomeIcons.question;
  }

  // Helper function untuk mendapatkan color dari kategori
  Color _getCategoryColor(Map<String, dynamic>? kategoriData) {
    if (kategoriData == null) return const Color(0xFF666666);

    // Cek apakah field color ada dan konversi ke string dengan aman
    final colorField = kategoriData['color'];
    if (colorField == null) return const Color(0xFF666666);

    String colorHex;
    if (colorField is String) {
      colorHex = colorField;
    } else if (colorField is int) {
      colorHex = colorField.toRadixString(16).padLeft(8, '0');
    } else {
      return const Color(0xFF666666);
    }

    try {
      String hexColor = colorHex.replaceAll('#', '');
      if (hexColor.length == 6) {
        hexColor = 'FF' + hexColor;
      } else if (hexColor.length == 8) {
      } else {
        return const Color(0xFF666666);
      }

      return Color(int.parse(hexColor, radix: 16));
    } catch (e) {
      return const Color(0xFF666666); // Default color jika parsing gagal
    }
  }

  @override
  Widget build(BuildContext context) {
    if (effectiveUid.isEmpty) {
      return Center(child: Text('User not logged in'));
    }
    final uid = effectiveUid;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() {});
        },
        child: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(FirebaseAuth.instance.currentUser!
                  .uid) // Gunakan UID sendiri untuk username
              .snapshots(),
          builder: (context, userSnapshot) {
            if (!userSnapshot.hasData) {
              return Center(child: CircularProgressIndicator());
            }

            final userData = userSnapshot.data!.data() as Map<String, dynamic>;
            firstName = userData['username']?.split(' ').first ?? '';

            // StreamBuilder untuk transactions tetap menggunakan uid (effectiveUid)
            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('transactions')
                  .where('user_id',
                      isEqualTo: uid) // Tetap gunakan uid (effectiveUid)
                  .snapshots(),
              builder: (context, transSnapshot) {
                if (!transSnapshot.hasData) {
                  return Center(child: CircularProgressIndicator());
                }

                int pemasukan = 0;
                int pengeluaran = 0;
                List<Map<String, dynamic>> todayTrans = [];

                final today = DateTime.now();
                final startOfDay = DateTime(today.year, today.month, today.day);
                final endOfDay =
                    DateTime(today.year, today.month, today.day, 23, 59, 59);

                // Tambahkan perhitungan bulanan
                _calculateMonthlyTransactions(transSnapshot.data!.docs);

                for (var doc in transSnapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  final jumlahTransaksi = data['jumlah'] ?? 0;
                  final type = data['type'] ?? '';

                  final waktuTimestamp = data['waktu'] as Timestamp?;
                  final createdAtTimestamp = data['createdAt'] as Timestamp?;
                  final timestamp = waktuTimestamp ?? createdAtTimestamp;

                  int finalJumlah =
                      (jumlahTransaksi is num) ? jumlahTransaksi.toInt() : 0;

                  // Untuk total keseluruhan (saldo)
                  if (type == 'pemasukan') {
                    pemasukan += finalJumlah;
                  } else if (type == 'pengeluaran') {
                    pengeluaran += finalJumlah;
                  }

                  // Filter transaksi hari ini (untuk bagian transaksi hari ini)
                  if (timestamp != null) {
                    final transDate = timestamp.toDate();
                    if (transDate.isAfter(startOfDay) &&
                        transDate.isBefore(endOfDay)) {
                      Map<String, dynamic>? kategoriData;
                      String kategoriNama = 'Lainnya';

                      final kategoriField = data['kategori'];
                      if (kategoriField != null) {
                        if (kategoriField is Map<String, dynamic>) {
                          kategoriData = kategoriField;
                          kategoriNama =
                              kategoriData['nama']?.toString() ?? 'Lainnya';
                        } else if (kategoriField is String) {
                          kategoriNama = kategoriField;
                          kategoriData = null;
                        }
                      }

                      todayTrans.add({
                        'id': data['id'] ?? doc.id,
                        'type': type,
                        'jumlah': finalJumlah,
                        'kategori': kategoriNama,
                        'catatan': data['catatan']?.toString() ?? '',
                        'timestamp': transDate,
                        'kategori_data': kategoriData,
                      });
                    }
                  }
                }
                pemasukanTotal = pemasukan;
                pengeluaranTotal = pengeluaran;
                todayTrans
                    .sort((a, b) => b['timestamp'].compareTo(a['timestamp']));
                todayTransactions = todayTrans;

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('hutang')
                      .where('user_id', isEqualTo: uid)
                      .snapshots(),
                  builder: (context, hutangSnapshot) {
                    if (!hutangSnapshot.hasData) {
                      return Center(child: CircularProgressIndicator());
                    }

                    // Calculate hutang total
                    int hutang = 0;
                    for (var doc in hutangSnapshot.data!.docs) {
                      final data = doc.data() as Map<String, dynamic>;
                      hutang += _calculateTotalHutang(data);
                    }

                    totalHutang = hutang;

                    return StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('piutang')
                          .where('user_id', isEqualTo: uid)
                          .snapshots(),
                      builder: (context, piutangSnapshot) {
                        if (!piutangSnapshot.hasData) {
                          return Center(child: CircularProgressIndicator());
                        }

                        // Calculate piutang total
                        int piutang = 0;
                        for (var doc in piutangSnapshot.data!.docs) {
                          final data = doc.data() as Map<String, dynamic>;
                          piutang -= _calculateTotalPiutang(data);
                        }

                        totalPiutang = piutang;

                        jumlah = (pemasukan + totalHutang) -
                            (pengeluaran - totalPiutang);

                        return LayoutBuilder(
                          builder: (context, constraints) {
                            double height = constraints.maxHeight;
                            double width = constraints.maxWidth;

                            return SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: Column(
                                children: [
                                  _buildTotalUser(height, width),
                                  _buildDropDown(height, width),
                                  _buildPemasukanPengeluaran(height, width),
                                  _buildHutangPiutang(height, width),
                                  _buildTransaksi(height, width),
                                  SizedBox(height: 200.h),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

// Container Total Saldo
  Widget _buildTotalUser(double height, double width) {
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Container(
          width: double.infinity,
          height: 220.h,
          decoration: BoxDecoration(
            color: Color(0xFF03346E),
            borderRadius: BorderRadius.circular(16.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 32.w,
              vertical: 25.h,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(height: 12.h),
                _buildUser(width),
                _buildTotalSaldo(height, width),
              ],
            ),
          ),
        ),
      ],
    );
  }

// PROFILE DAN NAMA
  Widget _buildUser(double width) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(9.w),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            Icons.person,
            color: Color(0xFF03346E),
          ),
        ),
        SizedBox(width: 13.w),
        Expanded(
          child: Text(
            'Hi, $firstName!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19.sp,
              fontFamily: 'OpenSans',
            ),
          ),
        ),
      ],
    );
  }

// TOTAL SALDO BANG
  Widget _buildTotalSaldo(double height, double width) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          formatTotalSaldo(jumlah),
          style: TextStyle(
            fontFamily: 'Lato',
            fontSize: 32.sp,
            color: Colors.white,
          ),
        ),
        SizedBox(height: 10.h),
        Text(
          'Saldo Utama',
          style: TextStyle(
            color: Colors.white,
            fontSize: 17.sp,
            fontFamily: 'Lato',
          ),
        ),
      ],
    );
  }

// Dropdown Detail Saldo
  Widget _buildDropDown(double height, double width) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 30.w),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(16.r),
                bottomRight: Radius.circular(16.r),
                topLeft: Radius.zero,
                topRight: Radius.zero,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                GestureDetector(
                  onTap: () {
                    setState(() {
                      isDropdownOpen = !isDropdownOpen;
                    });
                  },
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 19.w,
                      vertical: 7.h,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Detail Rincian',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.black,
                            fontFamily: 'OpenSans 1',
                          ),
                        ),
                        AnimatedRotation(
                          duration: const Duration(milliseconds: 300),
                          turns: isDropdownOpen ? 0.5 : 0,
                          child: Icon(
                            Icons.keyboard_arrow_down,
                            color: Colors.black87,
                            size: 18.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Konten dropdown
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  height: isDropdownOpen ? null : 0,
                  child: isDropdownOpen
                      ? Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.only(
                              bottomLeft: Radius.circular(16.r),
                              bottomRight: Radius.circular(16.r),
                            ),
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: 19.w,
                            vertical: 5.h,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: Color(0xFFEEEEEE),
                              ),
                              SizedBox(height: 12.h),
                              _DetailRincian(
                                'Pemasukan',
                                pemasukanTotal,
                                const Color.fromARGB(255, 139, 211, 142),
                                Icons.arrow_upward,
                                Colors.green,
                              ),
                              SizedBox(height: 12.h),
                              _DetailRincian(
                                'Pengeluaran',
                                -pengeluaranTotal,
                                const Color.fromARGB(255, 246, 166, 160),
                                Icons.arrow_downward,
                                Colors.red,
                              ),
                              SizedBox(height: 12.h),
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: Color(0xFFEEEEEE),
                              ),
                              SizedBox(height: 12.h),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Total Saldo Awal\n(2 Transaksi)',
                                      style: TextStyle(
                                        fontFamily: 'OpenSans 1',
                                        fontSize: 13.sp,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                  Text(
                                    formatCurrency(
                                        pemasukanTotal - pengeluaranTotal),
                                    style: TextStyle(
                                      fontFamily: 'Lato',
                                      fontSize: 14.sp,
                                      color:
                                          (pemasukanTotal - pengeluaranTotal) >=
                                                  0
                                              ? const Color(0xFF333333)
                                              : Colors.red,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 12.h),
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: Color(0xFFEEEEEE),
                              ),
                              SizedBox(height: 12.h),
                              _DetailRincian(
                                'Hutang',
                                totalHutang,
                                const Color.fromARGB(255, 139, 211, 142),
                                Icons.arrow_upward,
                                Colors.green,
                              ),
                              SizedBox(height: 12.h),
                              _DetailRincian(
                                'Piutang',
                                totalPiutang,
                                const Color.fromARGB(255, 246, 166, 160),
                                Icons.arrow_downward,
                                Colors.red,
                              ),
                              SizedBox(height: 12.h),
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: Color(0xFFEEEEEE),
                              ),
                              SizedBox(height: 12.h),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Total Saldo Akhir\n(4 Transaksi)',
                                      style: TextStyle(
                                        fontFamily: 'OpenSans 1',
                                        fontSize: 13.sp,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                  Text(
                                    formatCurrency(jumlah),
                                    style: TextStyle(
                                      fontFamily: 'Lato',
                                      fontSize: 14.sp,
                                      color: jumlah >= 0
                                          ? Colors.black
                                          : Colors.red,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 12.h),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 24.h),
      ],
    );
  }

  Widget _buildMonthHeader(double height, double width) {
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(10.r),
          topRight: Radius.circular(10.r),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.calendar_month,
                color: Colors.black,
                size: 15.sp,
              ),
              SizedBox(width: 4.w),
              Text(
                '1 - $daysInMonth ${months[now.month - 1]} ${now.year}',
                style: TextStyle(
                  fontFamily: 'OpenSans',
                  fontSize: 12.5.sp,
                  color: Colors.black,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

// Memanggil Widget Pemasukan dan Pengeluaran
  Widget _buildPemasukanPengeluaran(double height, double width) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 30.w),
      child: Row(
        children: [
          _buildPemasukan(height, width),
          SizedBox(width: 15.w),
          _buildPengeluaran(height, width),
        ],
      ),
    );
  }

//Pemasukan
  Widget _buildPemasukan(double height, double width) {
    return Expanded(
      child: Column(
        children: [
          _buildMonthHeader(height, width),
          Container(
            padding: EdgeInsets.all(16.r),
            width: width,
            decoration: BoxDecoration(
              color: Color(0xFFB9E3C4),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(10.r),
                bottomRight: Radius.circular(10.r),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.4),
                  blurRadius: 2,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.arrow_upward_outlined,
                        size: 12.sp,
                        color: Color(0xFF225C31),
                      ),
                      SizedBox(width: 2.w),
                      Text(
                        'Pemasukan',
                        style: TextStyle(
                          fontFamily: 'OpenSans 1',
                          fontSize: 13.sp,
                          color: Color(0xFF225C31),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 5.h),
                Text(
                  textAlign: TextAlign.center,
                  formatCurrencyCompact(pemasukanBulanan),
                  style: TextStyle(
                    fontFamily: 'Lato',
                    fontSize: 17.sp,
                    color: Color(0xFF225C31),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

//Pengeluaran
  Widget _buildPengeluaran(double height, double width) {
    return Expanded(
        child: Column(children: [
      _buildMonthHeader(height, width),
      Container(
          padding: EdgeInsets.all(16.r),
          width: width,
          decoration: BoxDecoration(
            color: Color(0xFFECECC0),
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(10.r),
              bottomRight: Radius.circular(10.r),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.4),
                blurRadius: 2,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_downward,
                    color: Color(0xFF5F5F28),
                    size: 12.sp,
                  ),
                  SizedBox(width: 2.w),
                  Text(
                    'Pengeluaran',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'OpenSans 1',
                      fontSize: 13.sp,
                      color: Color(0xFF5F5F28),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 5.h),
            Text(
              formatCurrencyCompact(pengeluaranBulanan),
              style: TextStyle(
                fontFamily: 'Lato',
                fontSize: 17.sp,
                color: Color(0xFF5F5F28),
              ),
            ),
          ]))
    ]));
  }

//HUTANG DAN PIUTANG
  Widget _buildHutangPiutang(double height, double width) {
    return Column(
      children: [
        SizedBox(height: 24.h),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 30.w),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HutangPage()),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.5),
                    blurRadius: 3,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildHutangHeader(),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFEEEEEE),
                  ),
                  _buildHutangFooter(),
                ],
              ),
            ),
          ),
        )
      ],
    );
  }

  Widget _buildHutangHeader() {
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(10.r),
          topRight: Radius.circular(10.r),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.menu_book,
            color: Color(0xFF333333),
            size: 20.sp,
          ),
          SizedBox(width: 8.w),
          Text(
            'Utang & Piutang',
            style: TextStyle(
              fontFamily: 'OpenSans',
              fontSize: 15.sp,
            ),
          ),
          const Spacer(),
          _AnimatedDetailButton(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const HutangPage(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHutangFooter() {
    return Padding(
      padding: EdgeInsets.all(16.r),
      child: Row(
        children: [
          _buildContainerHutang('Hutang', totalHutang),
          SizedBox(width: 12.w),
          _buildContainerHutang('Piutang', totalPiutang),
        ],
      ),
    );
  }

  Widget _buildContainerHutang(String title, dynamic amount) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.all(14.r),
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.4),
              blurRadius: 1,
              offset: const Offset(0, 2),
            ),
          ],
          color: Color(0xFF03346E),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                color: Colors.white,
                fontFamily: 'OpenSans 1',
                fontSize: 13.5.sp,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              formatCurrencyCompact(amount),
              style: TextStyle(
                color: Colors.white,
                fontFamily: 'Lato',
                fontSize: 16.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }

// Transaction Hari Ini
  Widget _buildTransaksi(double height, double width) {
    return Column(
      children: [
        SizedBox(height: 24.h),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 30.w),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Icon(Icons.history, color: Color(0xFF1262BA), size: 22.sp),
                  SizedBox(width: 8.w),
                  Text(
                    'Transaksi Hari Ini',
                    style: TextStyle(
                      fontFamily: 'OpenSans',
                      color: Color(0xFF333333),
                      fontSize: 15.sp,
                    ),
                  )
                ],
              ),
              SizedBox(height: 13.h),
              _buildMemanggilTransaksi(width),
            ],
          ),
        ),
      ],
    );
  }

// Transaction Container
  Widget _buildMemanggilTransaksi(double width) {
    if (todayTransactions.isEmpty) {
      return _buildTransaksiKosong(width);
    } else {
      return TotalTransaksiHariIni(width);
    }
  }

// Empty Transaction Container
  Widget _buildTransaksiKosong(double width) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(28.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(height: 8.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.bookmark_remove_rounded,
                size: 20.sp,
                color: Colors.black38,
              ),
              SizedBox(width: 5.w),
              Text(
                'Tidak Ada Transaksi Hari Ini',
                style: TextStyle(
                  fontFamily: 'opensans 1',
                  fontSize: 13.sp,
                  color: Colors.black38,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
        ],
      ),
    );
  }

  Widget TotalTransaksiHariIni(double width) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header Total Transaksi + Tanggal
          Container(
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
            decoration: BoxDecoration(
              color: Color(0xFFF8F9FA),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(12.r),
                topRight: Radius.circular(12.r),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total: ${todayTransactions.length} transaksi',
                  style: TextStyle(
                    fontFamily: 'OpenSans 1',
                    fontSize: 13.sp,
                    color: const Color(0xFF666666),
                  ),
                ),
                Text(
                  DateFormat('dd MMM yyyy').format(DateTime.now()),
                  style: TextStyle(
                    fontFamily: 'OpenSans 1',
                    fontSize: 13.sp,
                    color: const Color(0xFF666666),
                  ),
                ),
              ],
            ),
          ),

          // Isi Daftar Transaksi + Pagination
          Padding(
            padding: EdgeInsets.all(12.r),
            child: Column(
              children: [
                ...todayTransactions
                    .skip(currentPage * transactionsPerPage)
                    .take(transactionsPerPage)
                    .map((transaction) => _TransaksiHariIni(transaction, width))
                    .toList(),
                if (todayTransactions.length > transactionsPerPage)
                  _buildPaginationControls(width),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _TransaksiHariIni(Map<String, dynamic> transaction, double width) {
    final isIncome = transaction['type'] == 'pemasukan';
    final amount = transaction['jumlah'] as int;
    final kategoriData = transaction['kategori_data'] as Map<String, dynamic>?;

    // Ambil icon dan color dari kategori
    final categoryIcon = _getCategoryIcon(kategoriData);
    final categoryColor = _getCategoryColor(kategoriData);

    return Container(
      margin: EdgeInsets.only(bottom: 10.r),
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: const Color(0xFFE0E0E0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Icon dari kategori
          Container(
            height: 45.h,
            width: 45.w,
            padding: EdgeInsets.all(12.r),
            decoration: BoxDecoration(
                color: categoryColor,
                borderRadius: BorderRadius.circular(10.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.4),
                    blurRadius: 5,
                    offset: const Offset(0, 3),
                  ),
                ]),
            child: Center(
              child: FaIcon(
                categoryIcon,
                color: Colors.white,
                size: 15.sp,
              ),
            ),
          ),
          SizedBox(width: 16.w),

          // Detail transaksi
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        transaction['kategori'],
                        style: TextStyle(
                          fontFamily: 'OpenSans 2',
                          fontSize: 14.sp,
                          color: Colors.black,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '${isIncome ? '+' : '-'}${formatCurrencyCompact(amount)}',
                      style: TextStyle(
                        fontFamily: 'Lato',
                        fontSize: 14.sp,
                        color: isIncome ? Colors.green : Colors.red,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 2.h),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        transaction['catatan'].isEmpty
                            ? 'Tidak ada catatan'
                            : transaction['catatan'],
                        style: TextStyle(
                          fontFamily: 'OpenSans 2',
                          fontSize: 12.sp,
                          color: Colors.grey,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Row(
                      children: [
                        SizedBox(width: 4.w),
                        Text(
                          formatTime(transaction['timestamp']),
                          style: TextStyle(
                            fontFamily: 'OpenSans 2',
                            fontSize: 12.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationControls(double width) {
    final totalPages = (todayTransactions.length / transactionsPerPage).ceil();

    if (totalPages <= 1) return const SizedBox.shrink();

    return Container(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              color:
                  currentPage > 0 ? const Color(0xFF1262BA) : Colors.grey[300],
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: IconButton(
              onPressed:
                  currentPage > 0 ? () => setState(() => currentPage--) : null,
              icon: const Icon(Icons.chevron_left),
              color: currentPage > 0 ? Colors.white : Colors.grey[500],
              iconSize: 20,
            ),
          ),
          SizedBox(width: 16.w),
          //Keterangan Paggination 1 dari 2
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FA),
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: const Color(0xFFE0E0E0)),
            ),
            child: Text(
              '${currentPage + 1} dari $totalPages',
              style: TextStyle(
                fontFamily: 'OpenSans',
                fontSize: 14.sp,
                color: const Color(0xFF333333),
              ),
            ),
          ),
          SizedBox(width: 16.w),
          Container(
            decoration: BoxDecoration(
              color: currentPage < totalPages - 1
                  ? const Color(0xFF1262BA)
                  : Colors.grey[300],
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: IconButton(
              onPressed: currentPage < totalPages - 1
                  ? () => setState(() => currentPage++)
                  : null,
              icon: const Icon(Icons.chevron_right),
              color: currentPage < totalPages - 1
                  ? Colors.white
                  : Colors.grey[500],
              iconSize: 20,
            ),
          ),
        ],
      ),
    );
  }
}

//ANIMASI PADA BUTTON DETAIL
class _AnimatedDetailButton extends StatefulWidget {
  final VoidCallback onTap;
  const _AnimatedDetailButton({required this.onTap});

  @override
  State<_AnimatedDetailButton> createState() => _AnimatedDetailButtonState();
}

class _AnimatedDetailButtonState extends State<_AnimatedDetailButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 50),
        curve: Curves.easeInOut,
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
        transform: Matrix4.identity()..scale(_isPressed ? 0.95 : 1.0),
        decoration: BoxDecoration(
          color: _isPressed
              ? const Color.fromARGB(255, 1, 20, 43)
              : Color(0xFF03346E),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(10.r),
            bottomLeft: Radius.circular(10.r),
            topRight: Radius.circular(10.r),
            bottomRight: Radius.zero,
          ),
          boxShadow: _isPressed
              ? []
              : [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          children: [
            Text(
              'Detail',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.sp,
                  fontFamily: "OpenSans 2"),
            ),
            SizedBox(width: 2.w),
            Icon(
              Icons.chevron_right,
              color: Colors.white,
              size: 15.sp,
            ),
          ],
        ),
      ),
    );
  }
}
