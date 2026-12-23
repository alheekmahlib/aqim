part of '../../prayers.dart';

class CountryPickerSheetController extends GetxController {
  final adhanCtrl = AdhanController.instance;
  final TextEditingController searchController = TextEditingController();
  final RxString query = ''.obs;

  /// صفوف المنتقي من المستودع المحمَّل: صفٌّ لكل رمز (أول مدخل في الملف يفوز)
  /// والمداخل بلا رمز، مرتبة بالاسم المعروض — فيبقى ترتيبها في نتائج البحث.
  List<CountryDefaults> entries = const <CountryDefaults>[];

  @override
  void onInit() {
    super.onInit();
    entries = pickerEntries(
      all: CountryDefaultsRepository.all,
      displayName: countryDisplayName,
    );
    searchController.addListener(() {
      query.value = searchController.text;
    });
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  /// الصفوف المطابقة للبحث: الاسم الإنجليزي الصغير أو الاسم المعروض الصغير.
  List<CountryDefaults> get filteredCountries {
    final q = query.value.trim().toLowerCase();
    if (q.isEmpty) return entries;
    return entries
        .where(
          (entry) =>
              entry.name.toLowerCase().contains(q) ||
              countryDisplayName(entry).toLowerCase().contains(q),
        )
        .toList();
  }

  void clearSearch() => searchController.clear();
}

class CountryPickerBottomSheet extends StatelessWidget {
  CountryPickerBottomSheet({super.key})
      : controller = Get.isRegistered<CountryPickerSheetController>()
            ? Get.find<CountryPickerSheetController>()
            : Get.put(CountryPickerSheetController()) {
    controller.clearSearch();
  }

  final CountryPickerSheetController controller;

  void _disposeControllerIfNeeded() {
    if (Get.isRegistered<CountryPickerSheetController>()) {
      Get.delete<CountryPickerSheetController>();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (b, t) async {
        _disposeControllerIfNeeded();
        // return true;
      },
      child: SizedBox(
        height: Get.height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: TextField(
                controller: controller.searchController,
                decoration: InputDecoration(
                  hintText: 'enterCountryName'.tr,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: Obx(
                    () => controller.query.value.trim().isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            onPressed: controller.clearSearch,
                            icon: const Icon(Icons.close),
                          ),
                  ),
                  contentPadding: EdgeInsets.zero,
                  constraints: const BoxConstraints(maxHeight: 45),
                  filled: true,
                  fillColor:
                      context.panelColor(.2),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: context.isAndalus
                          ? Colors.transparent
                          : context.theme.colorScheme.surface,
                      width: 1,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: context.isAndalus
                          ? Colors.transparent
                          : context.theme.colorScheme.surface,
                      width: 1,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: context.isAndalus
                          ? Colors.transparent
                          : context.theme.colorScheme.surface,
                      width: 1,
                    ),
                  ),
                ),
                style: TextStyle(
                  fontFamily: AppFonts.current,
                  fontSize: 14,
                  color: context.theme.colorScheme.inversePrimary,
                ),
              ),
            ),
            const Gap(12),
            Expanded(
              child: Obx(() {
                // القيمة المخزَّنة رمز أو اسم قديم: تُحلّ إلى مدخلها، فالتمييز
                // بالرمز (وبالاسم للمدخل بلا رمز) يصيب صفَّها أيًّا كان شكلها.
                final selected = CountryDefaultsRepository.resolveSelected(
                  controller.adhanCtrl.state.selectedCountry.value,
                );
                final filtered = controller.filteredCountries;

                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      'noResults'.tr,
                      style: TextStyle(
                        fontFamily: AppFonts.current,
                        fontSize: 14,
                        color: context.theme.colorScheme.inversePrimary
                            .withValues(alpha: 0.7),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const Gap(4),
                  itemBuilder: (context, index) {
                    final entry = filtered[index];
                    final isSelected = pickerEntryIsSelected(entry, selected);

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected
                              ? context.panelColor(0.22)
                              : Colors.transparent,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(12),
                          ),
                          border: Border.all(
                            color: isSelected
                                ? context.theme.colorScheme.primary
                                    .withValues(alpha: 0.45)
                                : Colors.transparent,
                          ),
                        ),
                        child: ListTile(
                          dense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 12),
                          title: Text(
                            countryDisplayName(entry),
                            style: TextStyle(
                              fontFamily: AppFonts.current,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              fontSize: 16,
                              color: context.theme.colorScheme.inversePrimary,
                            ),
                          ),
                          trailing: isSelected
                              ? Icon(
                                  Icons.check_circle,
                                  color: context.panelAccent,
                                )
                              : Icon(
                                  Icons.circle_outlined,
                                  color: context
                                      .theme.colorScheme.inversePrimary
                                      .withValues(alpha: 0.25),
                                ),
                          onTap: () {
                            // القرار 3: الحفظ بالرمز؛ والمدخل بلا رمز باسمه
                            // الإنجليزي كما اليوم.
                            final value = entry.code.isNotEmpty
                                ? entry.code
                                : entry.name;
                            controller.adhanCtrl.state.selectedCountry.value =
                                value;
                            controller.adhanCtrl.state.box.write(
                              PRAYER_CALCULATION_COUNTRY,
                              value,
                            );
                            unawaited(() async {
                              await controller.adhanCtrl.initializeStoredAdhan(
                                forceUpdate: true,
                              );
                              await PrayersNotificationsCtrl.instance.reschedulePrayers();
                            }());
                            _disposeControllerIfNeeded();
                            Get.back();
                          },
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
