import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:safespend/UTAMA/HOME/detailhutang.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:async';
import 'package:safespend/LOGIN/user_helper.dart';

class HutangPage extends StatefulWidget {
  const HutangPage({Key? key}) : super(key: key);

  @override
  State<HutangPage> createState() => _HutangPageState();
}

class _HutangPageState extends State<HutangPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? effectiveUid; // Tambahkan ini
  List<Map<String, dynamic>> hutangData = [];
  List<Map<String, dynamic>> piutangData = [];
  bool isLoading = true;
  String selectedFilter = 'Semua';

  // StreamSubscription untuk real-time updates
  StreamSubscription<QuerySnapshot>? _hutangSubscription;
  StreamSubscription<QuerySnapshot>? _piutangSubscription;

  late AnimationController _progressAnimationController;
  late Animation<double> _progressAnimation;

  @override
  void initState() {
    super.initState();
    _initializeUser();
    WidgetsBinding.instance.addObserver(this);

    _progressAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _progressAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _progressAnimationController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _hutangSubscription?.cancel();
    _piutangSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _progressAnimationController.dispose();
    super.dispose();
  }

  // HAPUS method _getCurrentUser() yang lama dan ganti dengan:
  Future<void> _initializeUser() async {
    try {
      final uid = await UserHelper.getEffectiveUserUid();
      if (mounted) {
        setState(() {
          effectiveUid = uid;
          effectiveUid = uid; // Tetap set untuk kompatibilitas
        });
        _setupRealtimeListeners();
      }
    } catch (e) {
      print('Error initializing user: $e');
      setState(() {
        isLoading = false;
      });
    }
  }

  void _setupRealtimeListeners() {
    if (effectiveUid == null) return;

    setState(() {
      isLoading = true;
    });

    //   hutang collection
    _hutangSubscription = _firestore
        .collection('hutang')
        .where('user_id', isEqualTo: effectiveUid)
        .snapshots()
        .listen((QuerySnapshot snapshot) {
      List<Map<String, dynamic>> newHutangData = snapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();

      _checkAndUpdateLunasTransactions(newHutangData, 'hutang').then((_) {
        if (mounted) {
          setState(() {
            hutangData = newHutangData;
            if (!isLoading) {
              _progressAnimationController.reset();
              _progressAnimationController.forward();
            }
          });
        }
      });
    });

    //  piutang collection
    _piutangSubscription = _firestore
        .collection('piutang')
        .where('user_id', isEqualTo: effectiveUid)
        .snapshots()
        .listen((QuerySnapshot snapshot) {
      List<Map<String, dynamic>> newPiutangData = snapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();

      _checkAndUpdateLunasTransactions(newPiutangData, 'piutang').then((_) {
        if (mounted) {
          setState(() {
            piutangData = newPiutangData;
            isLoading = false;
          });
          _progressAnimationController.reset();
          _progressAnimationController.forward();
        }
      });
    });
  }

  Future<void> _refreshData() async {
    // Restart animation
    _progressAnimationController.reset();
    _progressAnimationController.forward();

    _hutangSubscription?.cancel();
    _piutangSubscription?.cancel();
    _setupRealtimeListeners();
    await _initializeUser();
  }

  Future<void> _updateSaldoForLunasTransaction(
      String docId, String type, double amount) async {
    try {
      DocumentReference userSaldoRef =
          _firestore.collection('saldo').doc(effectiveUid);

      await _firestore.runTransaction((transaction) async {
        DocumentSnapshot saldoSnapshot = await transaction.get(userSaldoRef);

        if (saldoSnapshot.exists) {
          Map<String, dynamic> saldoData =
              saldoSnapshot.data() as Map<String, dynamic>;
          double currentSaldo = _toDouble(saldoData['saldo']);

          double newSaldo;
          if (type == 'hutang') {
            newSaldo = currentSaldo + amount;
          } else {
            newSaldo = currentSaldo + amount;
          }

          transaction.update(userSaldoRef, {
            'saldo': newSaldo,
            'updated_at': FieldValue.serverTimestamp(),
          });

          DocumentReference transactionRef =
              _firestore.collection(type).doc(docId);
          transaction.update(transactionRef, {
            'saldo_updated': true,
            'saldo_update_timestamp': FieldValue.serverTimestamp(),
          });
        }
      });

      print('Saldo updated successfully for $type transaction');
    } catch (e) {
      print('Error updating saldo: $e');
    }
  }

  Future<void> fetchData() async {
    if (effectiveUid == null) return;

    try {
      QuerySnapshot hutangSnapshot = await _firestore
          .collection('hutang')
          .where('user_id', isEqualTo: effectiveUid)
          .get();

      QuerySnapshot piutangSnapshot = await _firestore
          .collection('piutang')
          .where('user_id', isEqualTo: effectiveUid)
          .get();

      List<Map<String, dynamic>> newHutangData = hutangSnapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();

      List<Map<String, dynamic>> newPiutangData = piutangSnapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();

      await _checkAndUpdateLunasTransactions(newHutangData, 'hutang');
      await _checkAndUpdateLunasTransactions(newPiutangData, 'piutang');

      setState(() {
        hutangData = newHutangData;
        piutangData = newPiutangData;
        isLoading = false;
      });

      _progressAnimationController.forward();
    } catch (e) {
      print('Error fetching data: $e');
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _checkAndUpdateLunasTransactions(
      List<Map<String, dynamic>> transactions, String type) async {
    for (var transaction in transactions) {
      if (isLunas(transaction) && transaction['saldo_updated'] != true) {
        double amount = _toDouble(transaction['jumlah']);
        await _updateSaldoForLunasTransaction(transaction['id'], type, amount);
      }
    }
  }

  String formatCurrency(double amount) {
    if (amount == 0) return 'Rp. 0';
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp. ',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value) ?? 0.0;
    }
    return 0.0;
  }

  double calculateTotalPayment(Map<String, dynamic> data) {
    double total = 0;
    data.forEach((key, value) {
      if (key.startsWith('bayar') &&
          key != 'bayar' &&
          value is Map<String, dynamic>) {
        dynamic jumlahValue = value['jumlah'];
        total += _toDouble(jumlahValue);
      }
    });
    return total;
  }

  double calculateRemainingAmount(Map<String, dynamic> data) {
    double totalAmount = _toDouble(data['jumlah']);
    double totalPayment = calculateTotalPayment(data);
    double remaining = totalAmount - totalPayment;
    return remaining > 0 ? remaining : 0;
  }

  bool isLunas(Map<String, dynamic> data) {
    double totalAmount = _toDouble(data['jumlah']);
    double totalPayment = calculateTotalPayment(data);
    return totalPayment >= totalAmount;
  }

  Map<String, dynamic> getTransactionStatus(Map<String, dynamic> data) {
    double totalAmount = _toDouble(data['jumlah']);
    double totalPayment = calculateTotalPayment(data);

    if (totalPayment >= totalAmount) {
      return {
        'status': 'LUNAS',
        'color': Colors.green,
      };
    }

    DateTime now = DateTime.now();
    DateTime? deadline;

    if (data['tanggal_akhir'] is Timestamp) {
      deadline = (data['tanggal_akhir'] as Timestamp).toDate();
    } else if (data['tanggal_akhir'] is String) {
      deadline = DateTime.tryParse(data['tanggal_akhir']);
    }

    if (deadline != null) {
      int daysDifference = deadline.difference(now).inDays;
      if (daysDifference <= 1) {
        return {
          'status': 'WARNING BELUM LUNAS!',
          'color': Colors.red,
        };
      }
    }

    return {
      'status': 'BELUM LUNAS',
      'color': Colors.orange,
    };
  }

  List<Map<String, dynamic>> getFilteredData() {
    List<Map<String, dynamic>> allData = [...hutangData, ...piutangData];

    if (selectedFilter == 'Lunas') {
      return allData.where((item) => isLunas(item)).toList();
    } else if (selectedFilter == 'Belum Lunas') {
      return allData.where((item) => !isLunas(item)).toList();
    }
    return allData;
  }

  Color _getFilterColor(String filter) {
    if (selectedFilter == filter) {
      switch (filter) {
        case 'Lunas':
          return Colors.green;
        case 'Belum Lunas':
          return Colors.red;
        case 'Semua':
        default:
          return const Color(0xFF021526);
      }
    }
    return Colors.white;
  }

  String _formatDate(DateTime date) {
    return DateFormat('yyyy-MM-dd HH:mm').format(date);
  }

  Widget TotalHutangPiutang({
    required String title,
    required String amount,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            child: Icon(
              icon,
              size: 30.sp,
              color: iconColor,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 16.sp,
              color: Colors.black,
              fontFamily: 'OpenSans',
            ),
            textAlign: TextAlign.center,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              amount,
              style: TextStyle(
                fontSize: 15.sp,
                color:
                    title.toLowerCase() == 'hutang' ? Colors.green : Colors.red,
                fontFamily: 'Lato',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterButtons() {
    return Row(
      children: ['Semua', 'Lunas', 'Belum Lunas'].map((filter) {
        bool isSelected = selectedFilter == filter;
        return Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  selectedFilter = filter;
                });
              },
              child: Container(
                height: 40.h,
                decoration: BoxDecoration(
                  color: _getFilterColor(filter),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey, width: 0.2),
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      filter,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.grey[500],
                        fontSize: 12.sp,
                        fontFamily: 'OpenSans',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTransaksiHeader({
    required String nama,
    required String catatan,
    required IconData icon,
    required Color iconColor,
    required Map<String, dynamic> status,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          size: 30.sp,
          color: iconColor,
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nama,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.black,
                  fontFamily: 'OpenSans',
                ),
                overflow: TextOverflow.ellipsis,
              ),
              if (catatan.isNotEmpty) ...[
                SizedBox(height: 2.h),
                Text(
                  catatan,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey,
                    fontFamily: 'OpenSans 1',
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        Text(
          status['status'],
          style: TextStyle(
            fontSize: 13.sp,
            color: status['color'],
            fontFamily: 'OpenSans',
          ),
        ),
        SizedBox(width: 5.w),
        Icon(
          Icons.chevron_right,
          color: Colors.grey[400],
          size: 25,
        ),
      ],
    );
  }

  Widget _buildPaymentInfo({
    required double totalPayment,
    required double remainingAmount,
    required String jenisTransaksi,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              jenisTransaksi == 'piutang' ? 'Dibayar' : 'Terbayar',
              style: TextStyle(
                fontSize: 13.sp,
                color: Colors.black54,
                fontFamily: 'OpenSans 1',
              ),
            ),
            Text(
              jenisTransaksi == 'piutang' ? 'Belum Dibayar' : 'Belum Terbayar',
              style: TextStyle(
                fontSize: 13.sp,
                color: Colors.black54,
                fontFamily: 'OpenSans 1',
              ),
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                jenisTransaksi == 'hutang'
                    ? '${formatCurrency(totalPayment)}'
                    : formatCurrency(totalPayment),
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.green,
                  fontFamily: 'Lato',
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Flexible(
              child: Text(
                formatCurrency(remainingAmount),
                style: TextStyle(
                  fontSize: 13.sp,
                  color: (remainingAmount) > 0 ? Colors.red : Colors.green,
                  fontFamily: 'Lato',
                ),
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProgressBar(double progressPercentage) {
    return Container(
      height: 25.h,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(14.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14.r),
        child: AnimatedBuilder(
          animation: _progressAnimation,
          builder: (context, child) {
            return LinearProgressIndicator(
              value: (progressPercentage * _progressAnimation.value)
                  .clamp(0.0, 1.0),
              backgroundColor: Colors.transparent,
              color: const Color(0xFF03346E),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTransaksiFooter({
    required String formattedDate,
    required double jumlah,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Jatuh tempo',
                style: TextStyle(
                  fontFamily: 'OpenSans 1',
                  fontSize: 13.sp,
                  color: Colors.black54,
                ),
              ),
              Text(
                formattedDate,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.black,
                  fontFamily: 'Lato',
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Total Jumlah',
                style: TextStyle(
                  fontFamily: 'OpenSans 1',
                  fontSize: 13.sp,
                  color: Colors.black54,
                ),
              ),
              Text(
                formatCurrency(jumlah),
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.black,
                  fontFamily: 'Lato',
                ),
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionItem({
    required Map<String, dynamic> transactionData,
    required String jenisTransaksi,
  }) {
    final nama = transactionData['nama'] ?? '';
    final catatan = transactionData['catatan'] ?? '';
    final jumlah = _toDouble(transactionData['jumlah']);
    final isHutang = jenisTransaksi == 'hutang';

    final totalPayment = calculateTotalPayment(transactionData);
    final remainingAmount = calculateRemainingAmount(transactionData);
    final progressPercentage =
        jumlah > 0 ? (totalPayment / jumlah).toDouble() : 0.0;

    final status = getTransactionStatus(transactionData);

    String formattedDate = '';
    if (transactionData['tanggal_akhir'] != null) {
      DateTime date;
      if (transactionData['tanggal_akhir'] is Timestamp) {
        date = (transactionData['tanggal_akhir'] as Timestamp).toDate();
      } else if (transactionData['tanggal_akhir'] is String) {
        date = DateTime.parse(transactionData['tanggal_akhir']);
      } else {
        date = DateTime.now();
      }
      formattedDate = _formatDate(date);
    }

    return GestureDetector(
      onTap: () async {
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => Detailhutang(
              transactionData: transactionData,
              jenisTransaksi: jenisTransaksi,
            ),
          ),
        );

        // Tidak perlu manual fetchData() karena sudah real-time
        // Real-time listener akan otomatis update data
        if (result == true) {
          _progressAnimationController.reset();
          _progressAnimationController.forward();
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey, width: 0.4),
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              spreadRadius: 1,
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTransaksiHeader(
              nama: nama,
              catatan: catatan,
              icon: isHutang ? Icons.move_to_inbox : Icons.outbox_rounded,
              iconColor: isHutang ? Colors.green : Colors.red,
              status: status,
            ),
            SizedBox(height: 10.h),
            const Divider(
              height: 1,
              thickness: 1,
              color: Color(0xFFEEEEEE),
            ),
            SizedBox(height: 10.h),
            _buildPaymentInfo(
              totalPayment: totalPayment,
              remainingAmount: remainingAmount,
              jenisTransaksi: jenisTransaksi,
            ),
            SizedBox(height: 12.h),
            _buildProgressBar(progressPercentage),
            SizedBox(height: 12.h),
            _buildTransaksiFooter(
              formattedDate: formattedDate,
              jumlah: jumlah,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHutangKosong() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(
        height: 400.h,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.inbox_outlined,
                size: 64,
                color: Colors.grey,
              ),
              SizedBox(height: 16.h),
              Text(
                'Tidak ada data',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                  fontFamily: 'OpenSans',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double totalHutang = 0;
    for (var hutang in hutangData) {
      double jumlah = _toDouble(hutang['jumlah']);
      double pembayaran = calculateTotalPayment(hutang);
      totalHutang += (jumlah - pembayaran);
    }

    double totalPiutang = 0;
    for (var piutang in piutangData) {
      double jumlah = _toDouble(piutang['jumlah']);
      double pembayaran = calculateTotalPayment(piutang);
      totalPiutang -= (jumlah - pembayaran);
    }

    final filteredData = getFilteredData();

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: const Color(0xFF021526),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Hutang & Piutang',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontFamily: 'OpenSans',
          ),
        ),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.only(top: 15),
        child: RefreshIndicator(
          onRefresh: _refreshData,
          color: const Color(0xFF021526),
          child: Column(
            children: [
              // Total Cards
              Container(
                padding: const EdgeInsets.fromLTRB(30, 16, 30, 24),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        spreadRadius: 3,
                        blurRadius: 2,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TotalHutangPiutang(
                          title: 'Hutang',
                          amount: formatCurrency(totalHutang),
                          icon: Icons.move_to_inbox,
                          iconColor: Colors.green,
                        ),
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: TotalHutangPiutang(
                          title: 'Piutang',
                          amount: formatCurrency(totalPiutang),
                          icon: Icons.outbox_rounded,
                          iconColor: Colors.red,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Filter Buttons
              Padding(
                padding: EdgeInsets.all(16.r),
                child: _buildFilterButtons(),
              ),
              // Transaction List
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: filteredData.isEmpty
                      ? _buildHutangKosong()
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: filteredData.length,
                          itemBuilder: (context, index) {
                            var item = filteredData[index];
                            bool isHutang =
                                hutangData.any((h) => h['id'] == item['id']);

                            return _buildTransactionItem(
                              transactionData: item,
                              jenisTransaksi: isHutang ? 'hutang' : 'piutang',
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
