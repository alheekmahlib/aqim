part of '../whats_new.dart';

/// «ما الجديد»: صفحة لكل إصدار لم يره المستخدم، من الأقدم إلى الأحدث.
class WhatsNewScreen extends StatefulWidget {
  const WhatsNewScreen({super.key, required this.newFeatures});

  final List<WhatsNewRelease> newFeatures;

  @override
  State<WhatsNewScreen> createState() => _WhatsNewScreenState();
}

class _WhatsNewScreenState extends State<WhatsNewScreen> {
  final _pageController = PageController();
  int _page = 0;

  int get _pageCount => widget.newFeatures.length;
  bool get _isLastPage => _page >= _pageCount - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _finish() {
    WhatsNewController.instance.markAsSeen();
    Get.offAllNamed(AppRouter.homeScreen);
  }

  void _next() {
    if (_isLastPage) {
      _finish();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colorScheme;
    final isGlass = context.glassTokens != null;
    final languageCode = Get.locale?.languageCode ?? 'ar';
    // شاشة البداية تفرض RTL لكل اللغات؛ النص هنا يتبع لغة التطبيق.
    final direction = rtlLangCodes.contains(languageCode)
        ? TextDirection.rtl
        : TextDirection.ltr;

    return Directionality(
      textDirection: direction,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_pageCount > 1)
                  SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        WhatsNewPageDots(count: _pageCount, current: _page),
                        const Spacer(),
                        if (!_isLastPage)
                          TextButton(
                            onPressed: _finish,
                            style: TextButton.styleFrom(
                              foregroundColor: context.splashAccent,
                              minimumSize: const Size(64, 44),
                            ),
                            child: Text(
                              'skip'.tr,
                              style: TextStyle(
                                fontFamily: AppFonts.current,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  // تلاشٍ عند الحافة السفلى: يدل على أن القائمة تُمرَّر تحت الزر.
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black, Colors.black, Colors.transparent],
                      stops: [0, .9, 1],
                    ).createShader(bounds),
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _pageCount,
                      onPageChanged: (page) => setState(() => _page = page),
                      itemBuilder: (context, index) => WhatsNewReleasePage(
                        release: widget.newFeatures[index],
                      ),
                    ),
                  ),
                ),
                const Gap(16),
                ContainerButtonWidget(
                  onPressed: _next,
                  height: 52,
                  width: double.infinity,
                  borderRadius: 14,
                  useGradient: false,
                  withShape: false,
                  backgroundColor: colors.surface,
                  borderColor: colors.surface,
                  shadowColor: Colors.transparent,
                  // الزجاج شفاف فوق خلفية داكنة: النص فاتح هناك.
                  titleColor: isGlass
                      ? context.theme.canvasColor
                      : colors.primary,
                  title: _isLastPage ? 'start'.tr : 'whatsNewNext'.tr,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
