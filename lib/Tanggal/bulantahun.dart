// bulantahun.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

Future<DateTime?> showBulanTahunPicker({
  required BuildContext context,
  required DateTime initialDate,
}) {
  return showDialog<DateTime>(
    context: context,
    barrierDismissible: true,
    builder: (BuildContext context) {
      int selectedYear = initialDate.year;
      int selectedMonth = initialDate.month;
      TextEditingController yearController =
          TextEditingController(text: selectedYear.toString());
      FocusNode yearFocusNode = FocusNode();
      bool isEditingYear = false;
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Container(
              constraints: BoxConstraints(
                maxWidth: 400.w,
                maxHeight: 500.h,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(20.r),
                    decoration: BoxDecoration(
                      color: Color(0xFF03346E),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(16.r),
                        topRight: Radius.circular(16.r),
                      ),
                    ),
                    child: Text(
                      'Pilih Periode',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18.sp,
                        fontFamily: 'OpenSans',
                      ),
                    ),
                  ),

                  // Content
                  Flexible(
                    child: Padding(
                      padding: EdgeInsets.all(20.r),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildYearSelector(
                            selectedYear,
                            (year) {
                              selectedYear = year;
                              yearController.text = year.toString();  
                              setDialogState(() {});
                            },
                            yearController,
                            yearFocusNode,
                            isEditingYear,
                            (editing) {
                              isEditingYear = editing;
                              setDialogState(() {});
                            },
                          ),
                          SizedBox(height: 24.h),
                          _buildMonthSelector(selectedMonth, (month) {
                            setDialogState(() {
                              selectedMonth = month;
                            });
                          }),
                        ],
                      ),
                    ),
                  ),

                  // Actions
                  Padding(
                    padding: EdgeInsets.all(13.r),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: TextButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: BorderSide(color: Colors.grey[300]!),
                              ),
                            ),
                            child: Text(
                              'Batal',
                              style: TextStyle(
                                color: Colors.grey[700],
                                fontFamily: 'OpenSans',
                                fontSize: 13.sp,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              final typedYear =
                                  int.tryParse(yearController.text);
                              if (typedYear != null &&
                                  typedYear >= 1900 &&
                                  typedYear <= 2100) {
                                selectedYear = typedYear;
                              }

                              Navigator.of(context)
                                  .pop(DateTime(selectedYear, selectedMonth));
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Color(0xFF03346E),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 0,
                            ),
                            child: Text(
                              'Terapkan',
                              style: TextStyle(
                                fontFamily: 'OpenSans',
                                fontSize: 13.sp,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _buildYearSelector(
  int selectedYear,
  Function(int) onYearChanged,
  TextEditingController yearController,
  FocusNode yearFocusNode,
  bool isEditingYear,
  Function(bool) onEditModeChange,
) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        'Tahun:',
        style: TextStyle(
          fontSize: 16.sp,
          fontFamily: 'OpenSans',
          color: Colors.black87,
        ),
      ),
      Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[300]!),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: () => onYearChanged(selectedYear - 1),
              icon: Icon(Icons.remove, color: Color(0xFF03346E)),
            ),
            Container(
              width: 80,
              child: Center(
                child: isEditingYear
                    ? TextField(
                        controller: yearController,
                        focusNode: yearFocusNode,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontFamily: 'OpenSans',
                          color: Colors.black87,
                        ),
                        onSubmitted: (value) {
                          final parsed = int.tryParse(value);
                          if (parsed != null &&
                              parsed >= 1900 &&
                              parsed <= 2100) {
                            onYearChanged(parsed);
                          }
                          onEditModeChange(false);
                        },
                        onEditingComplete: () => onEditModeChange(false),
                      )
                    : GestureDetector(
                        onTap: () {
                          onEditModeChange(true);
                          yearFocusNode.requestFocus();
                        },
                        child: Text(
                          selectedYear.toString(),
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontFamily: 'OpenSans',
                            color: Colors.black87,
                          ),
                        ),
                      ),
              ),
            ),
            IconButton(
              onPressed: () => onYearChanged(selectedYear + 1),
              icon: Icon(Icons.add, color: Color(0xFF03346E)),
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _buildMonthSelector(int selectedMonth, Function(int) onMonthChanged) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Bulan:',
        style: TextStyle(
          fontSize: 16.sp,
          fontFamily: 'OpenSans',
          color: Colors.black87,
        ),
      ),
      SizedBox(height: 12.h),
      Container(
        height: 170.h,
        child: GridView.builder(
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 2.3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: 12,
          itemBuilder: (context, index) {
            int month = index + 1;
            bool isSelected = month == selectedMonth;

            return InkWell(
              onTap: () => onMonthChanged(month),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                decoration: BoxDecoration(
                  color: isSelected ? Color(0xFF03346E) : Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected ? Color(0xFF03346E) : Colors.grey[300]!,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Center(
                  child: Text(
                    DateFormat('MMM', 'id_ID').format(DateTime(2024, month)),
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.black87,
                      fontFamily: 'OpenSans',
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}
