import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:safespend/UTAMA/ANALISIS/anggaran/detailanggaran.dart';
import 'package:safespend/LOGIN/user_helper.dart'; // Import UserHelper
import 'dart:async';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class Anggaran extends StatefulWidget {
  @override
  _AnggaranState createState() => _AnggaranState();
}

class _AnggaranState extends State<Anggaran> with WidgetsBindingObserver {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // Variable untuk menyimpan effective user ID
  String? _effectiveUserId;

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
  DateTime currentDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    // Jika effective user ID belum di-load, tampilkan loading
    if (_effectiveUserId == null) {
      return Container(
        height: 200.h,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('anggarans')
          .where('user_id', isEqualTo: currentUserId)
          .snapshots(),
      builder: (context, anggaranSnapshot) {
        if (anggaranSnapshot.connectionState == ConnectionState.waiting) {
          return Container(
            height: 200.h,
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final filteredAnggarans = anggaranSnapshot.data!.docs.where((anggaran) {
          final data = anggaran.data() as Map<String, dynamic>;
          if (data['periode'] != null && data['user_id'] == currentUserId) {
            DateTime anggaranPeriode;
            if (data['periode'] is Timestamp) {
              anggaranPeriode = (data['periode'] as Timestamp).toDate();
            } else if (data['periode'] is String) {
              anggaranPeriode = DateTime.parse(data['periode']);
            } else {
              return false;
            }

            return anggaranPeriode.year == currentDate.year &&
                anggaranPeriode.month == currentDate.month;
          }
          return false;
        }).toList();

        return StreamBuilder<QuerySnapshot>(
          stream: _firestore
              .collection('transactions')
              .where('user_id', isEqualTo: currentUserId)
              .where('type', isEqualTo: 'pengeluaran')
              .snapshots(),
          builder: (context, transactionSnapshot) {
            if (transactionSnapshot.connectionState ==
                ConnectionState.waiting) {
              return Container(
                height: 200.h,
                child: Center(child: CircularProgressIndicator()),
              );
            }

            // Filter transaksi berdasarkan waktu bulan saat ini
            final filteredTransactions =
                (transactionSnapshot.data?.docs ?? []).where((transaction) {
              final data = transaction.data() as Map<String, dynamic>;
              if (data['waktu'] != null && data['user_id'] == currentUserId) {
                DateTime transactionDate;
                if (data['waktu'] is Timestamp) {
                  transactionDate = (data['waktu'] as Timestamp).toDate();
                } else if (data['waktu'] is String) {
                  transactionDate = DateTime.parse(data['waktu']);
                } else {
                  return false;
                }

                return transactionDate.year == currentDate.year &&
                    transactionDate.month == currentDate.month;
              }
              return false;
            }).toList();

            return _buildAnggaranSummary(
              filteredAnggarans,
              filteredTransactions,
            );
          },
        );
      },
    );
  }

  Widget _buildAnggaranSummary(List<QueryDocumentSnapshot> anggarans,
      List<QueryDocumentSnapshot> transactions) {
    // Hitung total anggaran berdasarkan effective user_id dan periode bulan saat ini
    double totalAnggaran = 0;
    Map<String, double> anggaranByCategory = {};

    for (var anggaran in anggarans) {
      try {
        final data = anggaran.data() as Map<String, dynamic>;

        // Safe parsing untuk jumlah_target
        var jumlahTargetValue = data['jumlah_target'];
        double jumlahTarget = 0;
        if (jumlahTargetValue != null) {
          if (jumlahTargetValue is num) {
            jumlahTarget = jumlahTargetValue.toDouble();
          } else if (jumlahTargetValue is String) {
            jumlahTarget = double.tryParse(jumlahTargetValue) ?? 0;
          }
        }
        totalAnggaran += jumlahTarget;

        // Safe parsing untuk kategori
        var kategoriValue = data['kategori'];
        String kategoriId = '';
        if (kategoriValue != null && kategoriValue is Map<String, dynamic>) {
          kategoriId = kategoriValue['id'] ?? '';
          if (kategoriId.isNotEmpty) {
            anggaranByCategory[kategoriId] =
                (anggaranByCategory[kategoriId] ?? 0) + jumlahTarget;
          }
        }
      } catch (e) {
        print('Error parsing anggaran data: $e');
        continue;
      }
    }

    double totalUsed = 0;
    for (var transaction in transactions) {
      try {
        final data = transaction.data() as Map<String, dynamic>;

        var kategoriValue = data['kategori'];
        String kategoriId = '';
        if (kategoriValue != null && kategoriValue is Map<String, dynamic>) {
          kategoriId = kategoriValue['id'] ?? '';
        }

        if (anggaranByCategory.containsKey(kategoriId)) {
          var jumlahValue = data['jumlah'];
          double jumlah = 0;
          if (jumlahValue != null) {
            if (jumlahValue is num) {
              jumlah = jumlahValue.toDouble();
            } else if (jumlahValue is String) {
              jumlah = double.tryParse(jumlahValue) ?? 0;
            }
          }
          totalUsed += jumlah;
        }
      } catch (e) {
        print('Error parsing transaction data: $e');
        continue;
      }
    }

    double remaining = totalAnggaran - totalUsed;
    double usedPercentage = totalAnggaran > 0 ? (totalUsed / totalAnggaran) : 0;

    return InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => DetailAnggaran()),
          );
        },
        child: Column(
          children: [
            // Header Container

            // Content Container
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(20.r),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!),
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: LayoutBuilder(builder: (context, constraints) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.savings,
                          color: Colors.black,
                          size: 20.sp,
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          'Anggaran',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.black,
                            fontFamily: 'OpenSans',
                          ),
                        ),
                        Spacer(),
                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => DetailAnggaran()),
                            );
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 12.w, vertical: 6.h),
                            decoration: BoxDecoration(
                              color: Color(0xFF03346E),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Detail',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.sp,
                                  ),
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
                        ),
                      ],
                    ),
                    Divider(
                      height: 32.h,
                      thickness: 1,
                      color: Colors.black26,
                    ),
                    // Current Month with Total Anggaran
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          DateFormat('MMMM yyyy', 'id_ID').format(currentDate),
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
                            fontFamily: 'OpenSans',
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),

                    // Progress Bar menggunakan percent_indicator
                    Container(
                      width: double.infinity,
                      child: LinearPercentIndicator(
                        padding: EdgeInsets.zero,
                        lineHeight: 24.h,
                        percent: usedPercentage > 1.0 ? 1.0 : usedPercentage,
                        backgroundColor: Colors.grey[300],
                        progressColor: usedPercentage > 0.8
                            ? Colors.red[600]
                            : usedPercentage > 0.6
                                ? Colors.orange[600]
                                : Color(0xFF03346E),
                        barRadius: const Radius.circular(14),
                        animation: true,
                        animationDuration: 400,
                        center: Text(
                          '${(usedPercentage * 100).toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontFamily: 'OpenSans',
                            color: usedPercentage > 0.3
                                ? Colors.white
                                : Colors.black87,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 16.h),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Terpakai',
                                    style: TextStyle(
                                      fontSize: 13.sp,
                                      color: Colors.grey[600],
                                      fontFamily: 'OpenSans 2',
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                _currencyFormat.format(totalUsed),
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontFamily: 'OpenSans',
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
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
                                      fontSize: 13.sp,
                                      color: Colors.grey[600],
                                      fontFamily: 'OpenSans 2',
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                _currencyFormat.format(remaining),
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontFamily: 'OpenSans',
                                  color: remaining >= 0
                                      ? Colors.green[600]
                                      : Colors.red[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 14.h),
                    // Informasi tambahan jika Anggaran hampir habis atau sudah melebihi
                    if (usedPercentage > 0.8)
                      Container(
                        padding: EdgeInsets.all(12.r),
                        decoration: BoxDecoration(
                          color: usedPercentage >= 1.0
                              ? Colors.red[50]
                              : Colors.orange[50],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: usedPercentage >= 1.0
                                ? Colors.red[200]!
                                : Colors.orange[200]!,
                            width: 1.w,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              usedPercentage >= 1.0
                                  ? Icons.warning
                                  : Icons.info,
                              color: usedPercentage >= 1.0
                                  ? Colors.red[600]
                                  : Colors.orange[600],
                              size: 16.sp,
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: Text(
                                usedPercentage >= 1.0
                                    ? 'Anggaran Anda telah melebihi batas yang ditetapkan!'
                                    : 'Perhatian! Anggaran Anda hampir habis.',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: usedPercentage >= 1.0
                                      ? Colors.red[700]
                                      : Colors.orange[700],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              }),
            ),
          ],
        ));
  }

  Future<Map<String, double>> getAnggaranKategori() async {
    Map<String, double> anggaranByCategory = {};

    try {
      // Gunakan effective user ID
      final effectiveUserId = await UserHelper.getEffectiveUserUid();
      
      final anggaranSnapshot = await _firestore
          .collection('anggarans')
          .where('user_id', isEqualTo: effectiveUserId)
          .get();

      for (var anggaran in anggaranSnapshot.docs) {
        final data = anggaran.data() as Map<String, dynamic>;

        // Filter berdasarkan periode bulan saat ini
        if (data['periode'] != null) {
          DateTime anggaranPeriode;
          if (data['periode'] is Timestamp) {
            anggaranPeriode = (data['periode'] as Timestamp).toDate();
          } else if (data['periode'] is String) {
            anggaranPeriode = DateTime.parse(data['periode']);
          } else {
            continue;
          }

          // Skip jika bukan bulan saat ini
          if (anggaranPeriode.year != currentDate.year ||
              anggaranPeriode.month != currentDate.month) {
            continue;
          }
        } else {
          continue;
        }

        var jumlahTargetValue = data['jumlah_target'];
        double jumlahTarget = 0;
        if (jumlahTargetValue != null) {
          if (jumlahTargetValue is num) {
            jumlahTarget = jumlahTargetValue.toDouble();
          } else if (jumlahTargetValue is String) {
            jumlahTarget = double.tryParse(jumlahTargetValue) ?? 0;
          }
        }

        var kategoriValue = data['kategori'];
        if (kategoriValue != null && kategoriValue is Map<String, dynamic>) {
          String kategoriId = kategoriValue['id'] ?? '';
          if (kategoriId.isNotEmpty) {
            anggaranByCategory[kategoriId] =
                (anggaranByCategory[kategoriId] ?? 0) + jumlahTarget;
          }
        }
      }
    } catch (e) {
      print('Error getting anggaran by category: $e');
    }

    return anggaranByCategory;
  }

  Future<Map<String, double>> getPengeluaranKategori() async {
    Map<String, double> expenseByCategory = {};

    try {
      // Gunakan effective user ID
      final effectiveUserId = await UserHelper.getEffectiveUserUid();
      
      final transactionSnapshot = await _firestore
          .collection('transactions')
          .where('user_id', isEqualTo: effectiveUserId)
          .where('type', isEqualTo: 'pengeluaran')
          .get();

      for (var transaction in transactionSnapshot.docs) {
        final data = transaction.data() as Map<String, dynamic>;

        // Filter berdasarkan waktu bulan saat ini
        if (data['waktu'] != null) {
          DateTime transactionDate;
          if (data['waktu'] is Timestamp) {
            transactionDate = (data['waktu'] as Timestamp).toDate();
          } else if (data['waktu'] is String) {
            transactionDate = DateTime.parse(data['waktu']);
          } else {
            continue;
          }

          // Skip jika bukan bulan saat ini
          if (transactionDate.year != currentDate.year ||
              transactionDate.month != currentDate.month) {
            continue;
          }
        } else {
          continue;
        }

        var jumlahValue = data['jumlah'];
        double jumlah = 0;
        if (jumlahValue != null) {
          if (jumlahValue is num) {
            jumlah = jumlahValue.toDouble();
          } else if (jumlahValue is String) {
            jumlah = double.tryParse(jumlahValue) ?? 0;
          }
        }

        var kategoriValue = data['kategori'];
        if (kategoriValue != null && kategoriValue is Map<String, dynamic>) {
          String kategoriId = kategoriValue['id'] ?? '';
          if (kategoriId.isNotEmpty) {
            expenseByCategory[kategoriId] =
                (expenseByCategory[kategoriId] ?? 0) + jumlah;
          }
        }
      }
    } catch (e) {
      print('Error getting expense by category: $e');
    }

    return expenseByCategory;
  }

  // Method untuk check anggaran limit (untuk digunakan di create page)
  Future<bool> checkAnggaranLimit(String categoryId, double amount) async {
    try {
      final anggaranByCategory = await getAnggaranKategori();
      final expenseByCategory = await getPengeluaranKategori();

      double anggaranLimit = anggaranByCategory[categoryId] ?? 0;
      double currentExpense = expenseByCategory[categoryId] ?? 0;
      double newTotal = currentExpense + amount;

      return newTotal > anggaranLimit;
    } catch (e) {
      print('Error checking anggaran limit: $e');
      return false;
    }
  }
}