import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

/// أيقونات المواقيت بترتيب دليلها — تشترك فيها شاشات التطبيق ولوحة شريط
/// القوائم (محرك ثانٍ بلا GetX)، فهي هنا خالصة وفي متناول الاثنين.
const kPrayerIcons = <IconData>[
  SolarIconsBold.moonFog, // الفجر
  SolarIconsBold.sunrise, // الشروق
  SolarIconsBold.sun, // الظهر
  SolarIconsBold.sun2, // العصر
  SolarIconsBold.sunset, // المغرب
  SolarIconsBold.moon, // العشاء
  SolarIconsBold.moonStars, // منتصف الليل
  SolarIconsBold.moonStars, // آخر الليل
];

/// أيقونة الموضع [index] في قائمة المواقيت، أو أيقونة ساعة لما خرج عنها.
IconData prayerIconAt(int index) => index >= 0 && index < kPrayerIcons.length
    ? kPrayerIcons[index]
    : Icons.schedule;
