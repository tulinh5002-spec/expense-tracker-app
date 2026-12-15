import 'package:expense_tracker/features/page/SettingsPage/settings_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/settings_colors.dart';

Future<void> showAppRatingDialog(BuildContext context, String uid) async {
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  int rating = prefs.getInt('rating.$uid') ?? 5;
  final feedbackController = TextEditingController(
    text: prefs.getString('feedback.$uid'),
  );

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        scrollable: true,
        backgroundColor: SettingsColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        title: Text(
          tr('Đánh giá DoctorĐồng'),
          style: TextStyle(color: SettingsColors.textPrimary),
        ),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('Bạn cảm thấy ứng dụng thế nào?'),
                textAlign: TextAlign.center,
                style: TextStyle(color: SettingsColors.textSecondary),
              ),
              SizedBox(height: 14.h),
              Wrap(
                alignment: WrapAlignment.center,
                children: List.generate(5, (index) {
                  final value = index + 1;
                  return IconButton(
                    onPressed: () => setDialogState(() => rating = value),
                    icon: Icon(
                      value <= rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: SettingsColors.gold,
                      size: 26,
                    ),
                  );
                }),
              ),
              SizedBox(height: 8.h),
              TextField(
                controller: feedbackController,
                maxLines: 3,
                style: const TextStyle(color: SettingsColors.textPrimary),
                decoration: InputDecoration(
                  hintText: tr('Góp ý của bạn...'),
                  hintStyle: const TextStyle(
                    color: SettingsColors.textSecondary,
                  ),
                  filled: true,
                  fillColor: SettingsColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(tr('Huỷ')),
          ),
          ElevatedButton(
            onPressed: () async {
              await prefs.setInt('rating.$uid', rating);
              await prefs.setString(
                'feedback.$uid',
                feedbackController.text.trim(),
              );
              // Gửi lên Firestore để web admin xem được (lỗi mạng thì bỏ qua)
              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                FirebaseFirestore.instance
                    .collection('AppRatings')
                    .doc(user.uid)
                    .set({
                      'userId': user.uid,
                      'email': user.email ?? '',
                      'rating': rating,
                      'feedback': feedbackController.text.trim(),
                      'createdAt': DateTime.now().toIso8601String(),
                    })
                    .catchError((_) {});
              }
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: SettingsColors.gold,
              foregroundColor: const Color(0xFF1A1200),
            ),
            child: Text(tr('Gửi đánh giá')),
          ),
        ],
      ),
    ),
  );

  await Future<void>.delayed(const Duration(milliseconds: 350));
  feedbackController.dispose();
}
