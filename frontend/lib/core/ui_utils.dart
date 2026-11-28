import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:intl/intl.dart';
import 'constants.dart';

class UiUtils {
  static const Map<String, String> _bnDigits = {
    '0': '০', '1': '১', '2': '২', '3': '৩', '4': '৪',
    '5': '৫', '6': '৬', '7': '৭', '8': '৮', '9': '৯'
  };

  static const List<String> _bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'
  ];

  static String toBangla(String input, String lang) {
    if (lang != 'bn') return input;
    String result = input;
    _bnDigits.forEach((en, bn) {
      result = result.replaceAll(en, bn);
    });
    return result;
  }

  static String formatAmount(dynamic num, String lang) {
    final value = double.tryParse(num.toString()) ?? 0.0;
    final formatted = '৳${NumberFormat("#,##0", "en_US").format(value)}';
    return toBangla(formatted, lang);
  }

  static String formatMonthYear(DateTime dt, String lang) {
    if (lang == 'bn') {
      final monthName = (dt.month >= 1 && dt.month <= 12) ? _bnMonths[dt.month - 1] : dt.month.toString();
      return '$monthName ${toBangla(dt.year.toString(), 'bn')}';
    }
    return DateFormat('MMMM yyyy').format(dt);
  }

  static String formatDate(dynamic date, String lang, {String format = 'MM/dd/yyyy'}) {
    if (date == null) return '';
    DateTime? dt;
    if (date is DateTime) {
      dt = date;
    } else if (date is String) {
      dt = DateTime.tryParse(date);
    }
    if (dt == null) return '';
    final formatted = DateFormat(format).format(dt);
    return toBangla(formatted, lang);
  }

  static Future<void> showSuccessPopup(
    BuildContext context,
    String message, {
    IconData icon = LucideIcons.checkCircle2,
    Color color = AppColors.income,
    Duration duration = const Duration(milliseconds: 1800),
  }) {
    HapticFeedback.mediumImpact();
    return showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.65),
      builder: (ctx) {
        Future.delayed(duration, () {
          if (ctx.mounted && Navigator.of(ctx, rootNavigator: true).canPop()) {
            Navigator.of(ctx, rootNavigator: true).pop();
          }
        });
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutBack,
            builder: (context, value, child) {
              return Transform.scale(
                scale: value,
                child: Opacity(
                  opacity: value.clamp(0.0, 1.0),
                  child: child,
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
              decoration: BoxDecoration(
                color: const Color(0xFF2E1538),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white24, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.5),
                    blurRadius: 24,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.18),
                      shape: BoxShape.circle,
                      border: Border.all(color: color.withOpacity(0.35), width: 1),
                    ),
                    child: Icon(icon, color: color, size: 40),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontFamily: 'Hind Siliguri',
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static Future<bool?> showConfirmDialog({
    required BuildContext context,
    required String title,
    required String message,
    String? subtitle,
    IconData icon = LucideIcons.triangleAlert,
    Color iconColor = const Color(0xFFFF6B6B),
    String? confirmText,
    String? cancelText,
    Color confirmColor = const Color(0xFFE53935),
  }) async {
    HapticFeedback.lightImpact();
    return showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.65),
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2E1538),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Colors.white24, width: 1.2),
        ),
        title: Row(
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Hind Siliguri',
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (subtitle != null && subtitle.isNotEmpty) ...[
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.gold,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              message,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontFamily: 'Hind Siliguri',
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              cancelText ?? 'Cancel',
              style: const TextStyle(color: Colors.white60),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: confirmColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmText ?? 'Confirm'),
          ),
        ],
      ),
    );
  }
}

