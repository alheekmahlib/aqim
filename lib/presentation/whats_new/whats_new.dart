import 'package:aqim/core/utils/helpers/app_router.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '/core/utils/constants/extensions/alignment_rotated_extension.dart';
import '/core/utils/constants/extensions/convert_number_extension.dart';
import '/core/utils/helpers/glass_tokens.dart';
import '/presentation/controllers/general/extensions/general_getters.dart';
import '/presentation/controllers/general/general_controller.dart';
import '../../../../../core/utils/constants/shared_preferences_constants.dart';
import '../../core/widgets/container_button_widget.dart';
import 'data/whats_new_progress.dart';
import 'data/whats_new_release.dart';

export 'data/whats_new_progress.dart';
export 'data/whats_new_release.dart';

import 'package:aqim/core/utils/helpers/app_fonts.dart';
import 'package:aqim/core/widgets/andalus/andalus_ui.dart';
part 'controller/extensions/whats_new_getters.dart';
part 'controller/whats_new_controller.dart';
part 'controller/whats_new_state.dart';
part 'screen/whats_new_screen.dart';
part 'screen/widgets/whats_new_note_row.dart';
part 'screen/widgets/whats_new_page_dots.dart';
part 'screen/widgets/whats_new_release_page.dart';
