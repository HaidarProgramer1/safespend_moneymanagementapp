import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:safespend/UTAMA/ANALISIS/piechart/piechart.dart';
import 'package:safespend/UTAMA/ANALISIS/linechart.dart';
import 'package:safespend/UTAMA/ANALISIS/anggaran/anggaran.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/LOGIN/user_helper.dart';

class AnalisisPage extends StatefulWidget {
  @override
  _AnalisisPageState createState() => _AnalisisPageState();
}

class _AnalisisPageState extends State<AnalisisPage>
    with WidgetsBindingObserver {
  final GlobalKey<RefreshIndicatorState> _refreshIndicatorKey =
      GlobalKey<RefreshIndicatorState>();

  StreamSubscription<QuerySnapshot>? _transactionSubscription;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshData();
      _setupAutoRefresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // Refresh ketika app kembali ke foreground
      _refreshData();
    }
  }

  // Setup auto refresh dengan Firestore stream dan timer
  Future<void> _setupAutoRefresh() async {
  final effectiveUid = await UserHelper.getEffectiveUserUid();
    if (effectiveUid != true) {
      // Listen to real-time changes in Firestore
      _transactionSubscription = FirebaseFirestore.instance
          .collection('transactions')
          .where('user_id', isEqualTo: effectiveUid)
          .snapshots()
          .listen((snapshot) {
        if (mounted) {
          // PERBAIKAN: Tambahkan debounce untuk menghindari refresh berlebihan
          _refreshTimer?.cancel();
          _refreshTimer = Timer(Duration(milliseconds: 500), () {
            if (mounted) {
              setState(() {
                // Trigger rebuild semua widget
              });
            }
          });
        }
      }, onError: (error) {
        print("Error listening to transaction changes: $error");
      });
    }
  }

  // Function untuk refresh data
  Future<void> _refreshData() async {
    try {
      if (mounted) {
        setState(() {
     
        });

        // Tambahkan delay untuk memastikan widget ter-rebuild
        await Future.delayed(Duration(milliseconds: 100));
      }
    } catch (e) {
      print("Error refreshing data: $e");
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _transactionSubscription?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title:   Text(
          'ANALISIS',
          style: TextStyle(
              fontSize: 20.sp, fontFamily: 'OpenSans', color: Colors.white),
        ),
        backgroundColor: const Color(0xFF021526),
        centerTitle: true,
      ),
      backgroundColor: Colors.grey[50],
      body: RefreshIndicator(
        key: _refreshIndicatorKey,
        onRefresh: _refreshData,
        color: Color(0xFF021526),
        backgroundColor: Colors.white,
        strokeWidth: 2.5,
        displacement: 40,
        child: SingleChildScrollView(
          // Tambahkan physics untuk memastikan scroll selalu bisa dilakukan
          physics: AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding:   EdgeInsets.all(20.r),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Pie Chart Section
                Container(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 10.h),
                      Piechart(),
                    ],
                  ),
                ),

                SizedBox(height: 20.h),
                const Divider(thickness: 1, color: Colors.black12),
                SizedBox(height: 20.h),

                Container(
                  // PERBAIKAN: Dynamic key
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Linechart(),
                    ],
                  ),
                ),

                SizedBox(height: 20.h),
                const Divider(thickness: 1, color: Colors.black12),
                SizedBox(height: 20.h),

                Container(
                  // PERBAIKAN: Dynamic key
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Anggaran(),
                    ],
                  ),
                ),

                SizedBox(height: 200.h),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
