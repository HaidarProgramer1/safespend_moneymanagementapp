import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:safespend/Tanggal/bulantahun.dart';
import 'package:safespend/LOGIN/user_helper.dart'; // Import UserHelper
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/cekinternet.dart';

class DetailAnggaran extends StatefulWidget {
  @override
  _DetailAnggaranState createState() => _DetailAnggaranState();
}

class _DetailAnggaranState extends State<DetailAnggaran> with WidgetsBindingObserver {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Formatters
  final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // Variable untuk menyimpan effective user ID
  String? _effectiveUserId;
  DateTime selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeUser();
  }

  // Method untuk initialize user ID
  Future<void> _initializeUser() async {
    try {
      final effectiveUid = await UserHelper.getEffectiveUserUid();
      if (mounted) {
        setState(() {
          _effectiveUserId = effectiveUid;
        });
      }
    } catch (e) {
      print('Error initializing user: $e');
      // Fallback ke current user jika ada error
      if (mounted) {
        setState(() {
          _effectiveUserId = _auth.currentUser?.uid;
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // Refresh user ID dan state ketika app resumed
      _initializeUser();
      if (mounted) {
        setState(() {});
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Update getter untuk menggunakan effective user ID
  String? get currentUserId => _effectiveUserId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  // MARK: - AppBar
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Text(
        'Detail Anggaran',
        style: TextStyle(
          fontSize: 20.sp,
          fontFamily: 'OpenSans',
        ),
      ),
      backgroundColor: Color(0xFF021526),
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          icon: Icon(Icons.filter_list),
          tooltip: 'Filter Periode',
          onPressed: () async {
            final pickedDate = await showBulanTahunPicker(
              context: context,
              initialDate: selectedDate,
            );
            if (pickedDate != null) {
              setState(() {
                selectedDate = pickedDate;
              });
            }
          },
        ),
      ],
    );
  }

  // MARK: - Body
  Widget _buildBody() {
    // Jika effective user ID belum di-load, tampilkan loading
    if (_effectiveUserId == null) {
      return Center(child: CircularProgressIndicator());
    }

    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('anggarans')
          .where('user_id', isEqualTo: currentUserId)
          .snapshots(),
      builder: (context, anggaranSnapshot) {
        if (anggaranSnapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        }

        if (!anggaranSnapshot.hasData) {
          return _buildAnggaranKosong();
        }

        final filteredAnggarans =
            _FilterMencariAnggaran(anggaranSnapshot.data!.docs);

        if (filteredAnggarans.isEmpty) {
          return _buildAnggaranKosong();
        }

        return StreamBuilder<QuerySnapshot>(
          stream: _firestore
              .collection('transactions')
              .where('user_id', isEqualTo: currentUserId)
              .where('type', isEqualTo: 'pengeluaran')
              .snapshots(),
          builder: (context, transactionSnapshot) {
            if (transactionSnapshot.connectionState == ConnectionState.waiting) {
              return Center(child: CircularProgressIndicator());
            }

            return _buildAnggaranList(
              filteredAnggarans,
              transactionSnapshot.data?.docs ?? [],
            );
          },
        );
      },
    );
  }

  Widget _buildAnggaranKosong() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32.r),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.calendar_month,
              size: 80.sp,
              color: Colors.grey[400],
            ),
            SizedBox(height: 16.h),
            Text(
              'Tidak ada anggaran untuk\n${DateFormat('MMMM yyyy', 'id_ID').format(selectedDate)}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey[600],
                fontFamily: 'OpenSans',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // MARK: - Anggaran List
  Widget _buildAnggaranList(
    List<QueryDocumentSnapshot> anggarans,
    List<QueryDocumentSnapshot> transactions,
  ) {
    final expenseByCategory = _MenghitungPengeluaranKategori(transactions);
    final anggaranSummary =
        _MenghitungTotalAnggaran(anggarans, expenseByCategory);

    return SingleChildScrollView(
      padding: EdgeInsets.all(16.r),
      child: Column(
        children: [
          _TotalAnggaran(anggaranSummary),
          SizedBox(height: 16.h),
          _HistoryAnggaran(anggarans, expenseByCategory),
          SizedBox(height: 20.h),
        ],
      ),
    );
  }

  // MARK: -  TotalAnggaran
  Widget _TotalAnggaran(Map<String, double> summary) {
    final totalAnggaran = summary['totalAnggaran']!;
    final totalUsed = summary['totalUsed']!;
    final remaining = summary['remaining']!;
    final usedPercentage =
        totalAnggaran > 0 ? (totalUsed / totalAnggaran).toDouble() : 0.0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              color: Color(0xFF03346E),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16.r),
                topRight: Radius.circular(16.r),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.analytics_outlined,
                    color: Colors.white, size: 20.sp),
                SizedBox(width: 8.w),
                Text(
                  'Anggaran ${DateFormat('MMMM yyyy', 'id_ID').format(selectedDate)}',
                  style: TextStyle(
                    fontSize: 16.sp,
                    color: Colors.white,
                    fontFamily: 'OpenSans',
                  ),
                ),
              ],
            ),
          ),

          // Content
          Padding(
            padding: EdgeInsets.all(20.r),
            child: Column(
              children: [
                // Total Anggaran
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Anggaran',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontFamily: 'OpenSans',
                        color: Colors.black,
                      ),
                    ),
                    Text(
                      _currencyFormat.format(totalAnggaran),
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontFamily: 'Lato',
                        color: Colors.black,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16.h),

                // Progress Bar
                LinearPercentIndicator(
                  padding: EdgeInsets.zero,
                  lineHeight: 24.h,
                  percent: usedPercentage > 1.0 ? 1.0 : usedPercentage,
                  backgroundColor: Colors.grey[200],
                  progressColor: _getProgressColor(usedPercentage),
                  barRadius: const Radius.circular(12),
                  animation: true,
                  animationDuration: 400,
                  center: Text(
                    '${(usedPercentage * 100).toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontFamily: 'OpenSans',
                      color:
                          usedPercentage > 0.3 ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
                SizedBox(height: 16.h),

                //Terpakai dan Sisa
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              Text(
                                'Terpakai',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.grey[600],
                                  fontFamily: 'OpenSans 1',
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            _currencyFormat.format(totalUsed),
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontFamily: 'Lato',
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 16.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                'Sisa',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.grey[600],
                                  fontFamily: 'OpenSans 1',
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            _currencyFormat.format(remaining),
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontFamily: 'Lato',
                              color: remaining >= 0
                                  ? Colors.green.shade600
                                  : Colors.red.shade600,
                            ),
                          ),
                        ],
                      ),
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

  Widget _HistoryAnggaran(
    List<QueryDocumentSnapshot> anggarans,
    Map<String, double> expenseByCategory,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: anggarans.asMap().entries.map((entry) {
          int index = entry.key;
          QueryDocumentSnapshot anggaran = entry.value;
          bool isLast = index == anggarans.length - 1;

          final data = anggaran.data() as Map<String, dynamic>;
          final oldCategoryData = _parseCategoryData(data['kategori']);
          final categoryId = oldCategoryData['id'];

          return _buildAnggaranItem(
              anggaran, categoryId, expenseByCategory, isLast);
        }).toList(),
      ),
    );
  }

// Buat widget terpisah untuk setiap item anggaran
  Widget _buildAnggaranItem(
    QueryDocumentSnapshot anggaran,
    String categoryId,
    Map<String, double> expenseByCategory,
    bool isLast,
  ) {
    if (categoryId.isEmpty) {
      return Container();  
    }

    return FutureBuilder<DocumentSnapshot>(
      future: _firestore.collection('kategori').doc(categoryId).get(),
      builder: (context, categorySnapshot) {
        if (!categorySnapshot.hasData) {
          return _buildLoadingItem(isLast);
        }

        if (!categorySnapshot.data!.exists) return SizedBox();

        final categoryData =
            categorySnapshot.data!.data() as Map<String, dynamic>;
        final data = anggaran.data() as Map<String, dynamic>;

        final categoryInfo = {
          'id': categorySnapshot.data!.id,
          'nama': categoryData['nama'] ?? 'Kategori Tidak Diketahui',
          'icon': categoryData['icon'] ?? 'question',
          'color': categoryData['color'] ?? 0xFF666666,
        };

        final jumlahTarget = _parseDouble(data['jumlah_target']);
        final terpakai = expenseByCategory[categoryId] ?? 0;
        final percentage =
            jumlahTarget > 0 ? (terpakai / jumlahTarget).toDouble() : 0.0;
        final periode = _parsePeriode(data['periode']);

        return Column(
          children: [
            Container(
              child: Padding(
                padding: EdgeInsets.all(16.r),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header dengan tombol delete
                    Row(
                      children: [
                        Container(
                          width: 35.w,
                          height: 35.h,
                          decoration: BoxDecoration(
                            color: Color(categoryInfo['color']),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            _getIconData(categoryInfo['icon']),
                            color: Colors.white,
                            size: 15.sp,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Text(
                            categoryInfo['nama'],
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontFamily: 'OpenSans 1',
                              color: Colors.black,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          _currencyFormat.format(jumlahTarget),
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontFamily: 'Lato',
                            color: Colors.black87,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.delete,
                            color: Colors.red.shade400,
                            size: 20.sp,
                          ),
                          onPressed: () => _DeleteAnggaranFungsi(
                              anggaran.id, categoryInfo['nama']),
                          tooltip: 'Hapus Anggaran',
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),

                    // Progress bar
                    LinearPercentIndicator(
                      padding: EdgeInsets.zero,
                      lineHeight: 20.h,
                      percent: percentage > 1.0 ? 1.0 : percentage,
                      backgroundColor: Colors.grey[200],
                      progressColor: _getProgressColor(percentage),
                      barRadius: const Radius.circular(10),
                      animation: true,
                      animationDuration: 400,
                      center: Text(
                        '${(percentage * 100).toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 10.sp,
                          fontFamily: 'OpenSans',
                          color:
                              percentage > 0.3 ? Colors.white : Colors.black87,
                        ),
                      ),
                    ),
                    SizedBox(height: 12.h),

                    // Bottom info
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          periode != null
                              ? DateFormat('MMMM yyyy', 'id_ID').format(periode)
                              : '-',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.grey[600],
                            fontFamily: 'OpenSans 1',
                          ),
                        ),
                        Text(
                          'Terpakai ${_currencyFormat.format(terpakai)}',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.grey[600],
                            fontFamily: 'OpenSans 1',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (!isLast)
              Container(
                height: 1.h,
                color: Colors.grey[300],
              ),
          ],
        );
      },
    );
  }

// Widget loading untuk sementara data belum ready
  Widget _buildLoadingItem(bool isLast) {
    return Column(
      children: [
        Container(
          child: Padding(
            padding: EdgeInsets.all(16.r),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40.w,
                      height: 40.h,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.hourglass_empty,
                        color: Colors.grey[500],
                        size: 20.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Container(
                        height: 16.h,
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Container(
                      width: 80.w,
                      height: 16.h,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16.h),
                Container(
                  height: 20.h,
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!isLast)
          Container(
            height: 1.h,
            color: Colors.grey[300],
          ),
      ],
    );
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

// Tambahkan method untuk menampilkan dialog konfirmasi hapus
  Future<void> _DeleteAnggaranFungsi(
      String anggaranId, String categoryName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
        contentPadding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
        title: Text(
          'Hapus Anggaran',
          style: TextStyle(
            fontSize: 18.sp,
            fontFamily: 'OpenSans',
            color: Colors.red.shade600,
          ),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus anggaran untuk kategori ini?',
          style: TextStyle(
            fontSize: 14.sp,
            fontFamily: 'OpenSans 1',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'BATAL',
              style: TextStyle(
                fontSize: 13.sp,
                fontFamily: 'OpenSans',
                color: Colors.black,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red.shade600,
            ),
            child: Text(
              'HAPUS',
              style: TextStyle(
                fontSize: 13.sp,
                fontFamily: 'OpenSans',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final hasConnection = await hasInternetConnection();
      if (!hasConnection) {
        showError("Tidak ada koneksi internet. Coba lagi nanti.");
        return;
      }
      await _deleteAnggaran(anggaranId);
    }
  }

// Method untuk menghapus anggaran dengan menggunakan effective user ID
  Future<void> _deleteAnggaran(String anggaranId) async {
    try {
      // Pastikan kita menggunakan effective user ID untuk validasi
      final effectiveUserId = await UserHelper.getEffectiveUserUid();
      
      // Validasi bahwa anggaran milik user yang benar
      final anggaranDoc = await _firestore.collection('anggarans').doc(anggaranId).get();
      if (anggaranDoc.exists) {
        final data = anggaranDoc.data() as Map<String, dynamic>;
        if (data['user_id'] == effectiveUserId) {
          await _firestore.collection('anggarans').doc(anggaranId).delete();
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Anggaran berhasil dihapus'),
                backgroundColor: Colors.green.shade600,
              ),
            );
          }
        } else {
          if (mounted) {
            showError("Tidak memiliki izin untuk menghapus anggaran ini.");
          }
        }
      } else {
        if (mounted) {
          showError("Anggaran tidak ditemukan.");
        }
      }
    } catch (e) {
      print('Error deleting anggaran: $e');
      if (mounted) {
        showError("Terjadi kesalahan saat menghapus anggaran.");
      }
    }
  }

// Hapus method _getCategoryDataRealTime karena sudah tidak digunakan
  // MARK: - Helper Methods
  List<QueryDocumentSnapshot> _FilterMencariAnggaran(
      List<QueryDocumentSnapshot> anggarans) {
    return anggarans.where((anggaran) {
      final data = anggaran.data() as Map<String, dynamic>;
      final periode = _parsePeriode(data['periode']);
      final kategoriData = _parseCategoryData(data['kategori']);

      if (periode == null) return false;

      // Filter berdasarkan periode dan pastikan kategori memiliki ID yang valid
      return periode.year == selectedDate.year &&
          periode.month == selectedDate.month &&
          kategoriData['id'].isNotEmpty;
    }).toList();
  }

  Map<String, double> _MenghitungPengeluaranKategori(
      List<QueryDocumentSnapshot> transactions) {
    Map<String, double> expenseByCategory = {};

    for (var transaction in transactions) {
      final data = transaction.data() as Map<String, dynamic>;
      final categoryData = _parseCategoryData(data['kategori']);
      final categoryId = categoryData['id'];

      if (categoryId.isEmpty) continue;

      final transactionDate = _parsePeriode(data['waktu']);
      if (transactionDate == null) continue;

      if (transactionDate.year == selectedDate.year &&
          transactionDate.month == selectedDate.month) {
        final jumlah = _parseDouble(data['jumlah']);
        expenseByCategory[categoryId] =
            (expenseByCategory[categoryId] ?? 0) + jumlah;
      }
    }

    return expenseByCategory;
  }

  Map<String, double> _MenghitungTotalAnggaran(
    List<QueryDocumentSnapshot> anggarans,
    Map<String, double> expenseByCategory,
  ) {
    double totalAnggaran = 0;
    double totalUsed = 0;

    for (var anggaran in anggarans) {
      final data = anggaran.data() as Map<String, dynamic>;
      final jumlahTarget = _parseDouble(data['jumlah_target']);
      totalAnggaran += jumlahTarget;

      final categoryData = _parseCategoryData(data['kategori']);
      final categoryId = categoryData['id'];
      totalUsed += expenseByCategory[categoryId] ?? 0;
    }

    return {
      'totalAnggaran': totalAnggaran,
      'totalUsed': totalUsed,
      'remaining': totalAnggaran - totalUsed,
    };
  }

// Tambahkan method ini di class _DetailAnggaranState
  Future<Map<String, dynamic>> _getCategoryDataRealTime(
      String categoryId) async {
    if (categoryId.isEmpty)
      return {'id': '', 'nama': '', 'icon': '', 'color': 0};

    try {
      final categoryDoc =
          await _firestore.collection('kategori').doc(categoryId).get();

      if (categoryDoc.exists) {
        final data = categoryDoc.data() as Map<String, dynamic>;
        return {
          'id': categoryDoc.id,
          'nama': data['nama'] ?? '',
          'icon': data['icon'] ?? '',
          'color': data['color'] ?? 0,
        };
      }
    } catch (e) {
      print('Error fetching category: $e');
    }

    return {'id': '', 'nama': '', 'icon': '', 'color': 0};
  }

  Map<String, dynamic> _parseCategoryData(dynamic kategoriValue) {
    if (kategoriValue != null && kategoriValue is Map<String, dynamic>) {
      return {
        'id': kategoriValue['id'] ?? '',
        'nama': kategoriValue['nama'] ?? '',
        'icon': kategoriValue['icon'] ?? '',
        'color': kategoriValue['color'] ?? 0,
      };
    }
    return {'id': '', 'nama': '', 'icon': '', 'color': 0};
  }

  DateTime? _parsePeriode(dynamic periode) {
    if (periode == null) return null;

    if (periode is Timestamp) {
      return periode.toDate();
    } else if (periode is String) {
      return DateTime.tryParse(periode);
    }

    return null;
  }

  double _parseDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  IconData _getIconData(String iconName) {
    return iconMap[iconName] ?? FontAwesomeIcons.question;
  }

  Color _getProgressColor(double percentage) {
    if (percentage >= 1.0) return Colors.red.shade600;
    if (percentage > 0.8) return Colors.orange.shade600;
    if (percentage > 0.6) return Colors.yellow.shade700;
    return Color(0xFF03346E);
  }
}