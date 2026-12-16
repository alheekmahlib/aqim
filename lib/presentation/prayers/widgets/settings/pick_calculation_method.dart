part of '../../prayers.dart';

class PickCalculationMethod extends StatelessWidget {
  PickCalculationMethod({super.key});

  final adhanCtrl = AdhanController.instance;

  /// الاسم المعروض للدولة المختارة: ترجمة مدخلها إن وُجدت وإلا اسمها الإنجليزي
  /// من الملف — فلا مفتاح خام؛ والقيمة الرمزية ('YE') والاسم القديم ('United
  /// States') يحلّان إلى مدخلهما (ترحيل بالقراءة)، وما لا يحلّ يُعرض كما خُزِّن.
  String get _selectedCountryDisplayName {
    final selected = adhanCtrl.state.selectedCountry.value;
    final entry = CountryDefaultsRepository.resolveSelected(selected);
    return entry == null ? selected : countryDisplayName(entry);
  }

  @override
  Widget build(BuildContext context) {
    final countryFuture =
        adhanCtrl.state.countryListFuture ??= adhanCtrl.getCountryList();
    return FutureBuilder<List<String>>(
        future: countryFuture,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            return Obx(
              () => Semantics(
                button: true,
                enabled: true,
                label: _selectedCountryDisplayName,
                child: ContainerButtonWidget(
                  onPressed: () => customBottomSheet(
                    textTitle: 'selectCountry'.tr,
                    containerColor: context.theme.colorScheme.primaryContainer,
                    child: CountryPickerBottomSheet(),
                  ),
                  height: 47,
                  width: Get.width,
                  useGradient: false,
                  withShape: false,
                  borderRadius: 8,
                  borderColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  backgroundColor:
                      context.theme.colorScheme.surface.withValues(alpha: .2),
                  horizontalPadding: 16,
                  verticalPadding: 8,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _selectedCountryDisplayName,
                        style: TextStyle(
                          color: context.theme.colorScheme.inversePrimary
                              .withValues(alpha: .7),
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          fontFamily: AppFonts.current,
                        ),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down_outlined,
                        size: 20,
                        color: context.theme.colorScheme.primary,
                      ),
                    ],
                  ),
                ),
              ),
            );
          } else if (snapshot.hasError) {
            return Text('failedToLoadCountries'.tr);
          } else {
            return CircularProgressIndicator(
              color: context.theme.canvasColor,
            );
          }
        });
  }
}
