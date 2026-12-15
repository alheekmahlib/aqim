import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:hijri_date/hijri_date.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart' as intl;

import '/core/services/macos_widget_service.dart';
import '/core/utils/constants/extensions/bottom_sheet_extension.dart';
import '/core/utils/constants/extensions/convert_number_extension.dart';
import '/core/utils/constants/string_constants.dart';
import '/core/utils/helpers/app_router.dart';
import '/core/services/location/locations.dart';
import '/core/widgets/home_widget/hijri_widget_service.dart';
import '/core/widgets/home_widget/prayer_log_widget_service.dart';
import '/core/widgets/home_widget/widget_content_service.dart';
import '../../../presentation/home/home.dart';
import '../../../presentation/prayers/prayers.dart';
import '../../../presentation/ramadan/events.dart';
import '../../utils/constants/lists.dart';
import '../../utils/helpers/date_formatter.dart';

part 'prayers_widget/prayers_widget_config.dart';
