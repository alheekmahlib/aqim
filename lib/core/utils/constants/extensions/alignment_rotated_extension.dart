import 'package:get/get.dart';
import 'package:flutter/material.dart';

const rtlLang = ['العربية', 'עברית', 'فارسی', 'اردو', 'کوردیی سۆرانی'];
const rtlLangCodes = {'ar', 'he', 'fa', 'ur', 'ku'};

extension StringExtension on String {
  bool isRtlLanguage() {
    return rtlLang.contains(this);
  }

  bool isRtlLanguageWPassLang(String language) {
    return rtlLang.contains(language) || rtlLangCodes.contains(language);
  }
}

extension RotatedAndAlignmentExtension on Widget {
  Widget rotatedRtlLayout() {
    if ('lang'.tr.isRtlLanguage()) {
      return RotatedBox(quarterTurns: 0, child: this);
    } else {
      return RotatedBox(quarterTurns: 2, child: this);
    }
  }

  dynamic alignmentLayout(var rtl, var ltr) {
    if ('lang'.tr.isRtlLanguage()) {
      return rtl;
    } else {
      return ltr;
    }
  }

  dynamic alignmentLayoutWPassLang(String language, var rtl, var ltr) {
    if ('lang'.tr.isRtlLanguageWPassLang(language)) {
      return rtl;
    } else {
      return ltr;
    }
  }
}
