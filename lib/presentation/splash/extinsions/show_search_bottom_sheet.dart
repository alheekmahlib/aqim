part of '../splash.dart';

final generalCtrl = GeneralController.instance;
final mapCtrl = FlutterMapController.instance;

extension ShowSearchBottomSheet on BuildContext {
  void showSearchBottomSheet(
    BuildContext context, {
    ValueChanged<Map<String, dynamic>>? onCitySelected,
  }) {
    if (context.isAndalus) {
      const SizedBox().customBottomSheet(
        textTitle: 'searchForCity'.tr,
        scrollChild: false,
        child: _AndalusCitySearch(onCitySelected: onCitySelected),
      );
      return;
    }
    const SizedBox().customBottomSheet(
      textTitle: 'searchForCity'.tr,
      containerColor: context.theme.colorScheme.primaryContainer,
      child: SizedBox(
        height: Get.height * 0.8,
        child: Column(
          children: [
            // Search TextField
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: TextField(
                controller: mapCtrl.searchController,
                decoration: InputDecoration(
                  hintText: 'enterCityName'.tr,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: Obx(() => mapCtrl.isSearching.value
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: Padding(
                            padding: EdgeInsets.all(13.0),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : const SizedBox.shrink()),
                  contentPadding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    maxHeight: 45,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: context.theme.colorScheme.surface,
                      width: 1,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: context.theme.colorScheme.surface,
                      width: 1,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: context.theme.colorScheme.surface,
                      width: 1,
                    ),
                  ),
                ),
                style: TextStyle(
                  fontFamily: AppFonts.current,
                  fontSize: 14,
                  color: context.theme.colorScheme.inversePrimary,
                ),
                onChanged: (value) {
                  // Debounce search
                  Future.delayed(const Duration(milliseconds: 500), () {
                    if (mapCtrl.searchController.text == value) {
                      mapCtrl.searchCities(value);
                    }
                  });
                },
              ),
            ),
            const Gap(16),
            // Search Results
            Obx(() => mapCtrl.searchResults.isEmpty
                ? const SizedBox.shrink()
                : Container(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: mapCtrl.searchResults.length,
                      itemBuilder: (context, index) {
                        final city = mapCtrl.searchResults[index];
                        return ListTile(
                          title: Text(
                            city['name'],
                            style: TextStyle(
                              fontFamily: AppFonts.current,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              color: context.theme.colorScheme.inversePrimary,
                            ),
                          ),
                          subtitle: Text(
                            city['country'],
                            style: TextStyle(
                              fontFamily: AppFonts.current,
                              fontSize: 14,
                              color: context.theme.colorScheme.inversePrimary
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                          trailing: Icon(Icons.location_on,
                              color: context.theme.colorScheme.surface),
                          onTap: () {
                            if (onCitySelected != null) {
                              onCitySelected(city);
                              mapCtrl.searchController.clear();
                              mapCtrl.searchResults.clear();
                              Get.back();
                              return;
                            }
                            mapCtrl.selectCity(city);
                          },
                        );
                      },
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}

/// بحث المدن في ثيم «أندلسي»: حقل ممتلئ، وبطاقة لكل نتيجة.
class _AndalusCitySearch extends StatelessWidget {
  const _AndalusCitySearch({this.onCitySelected});
  final ValueChanged<Map<String, dynamic>>? onCitySelected;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(26),
      borderSide: BorderSide.none,
    );
    return SizedBox(
      height: Get.height * .8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: mapCtrl.searchController,
              autofocus: true,
              cursorColor: p.accent,
              style: andalusText(context, 16),
              decoration: InputDecoration(
                filled: true,
                fillColor: p.card,
                hintText: 'enterCityName'.tr,
                hintStyle: andalusText(context, 16, muted: true),
                prefixIcon: Icon(Icons.search_rounded, color: p.accent),
                suffixIcon: Obx(
                  () => mapCtrl.isSearching.value
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: border,
                enabledBorder: border,
                focusedBorder: border.copyWith(
                  borderSide: BorderSide(color: p.accent, width: 1.5),
                ),
              ),
              onChanged: (value) =>
                  Future.delayed(const Duration(milliseconds: 500), () {
                    if (mapCtrl.searchController.text == value) {
                      mapCtrl.searchCities(value);
                    }
                  }),
            ),
          ),
          const Gap(14),
          Expanded(
            child: Obx(
              () => ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  16 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                children: [
                  for (final city in mapCtrl.searchResults.toList())
                    AndalusRow(
                      title: '${city['name']}',
                      subtitle: '${city['country']}',
                      leading: const AndalusArchIcon(
                        icon: Icons.location_on_outlined,
                      ),
                      chevron: false,
                      onTap: () => _select(city),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _select(Map<String, dynamic> city) {
    final onSelected = onCitySelected;
    if (onSelected == null) {
      mapCtrl.selectCity(city);
      return;
    }
    onSelected(city);
    mapCtrl.searchController.clear();
    mapCtrl.searchResults.clear();
    Get.back();
  }
}
