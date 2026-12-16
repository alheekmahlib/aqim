part of '../teaching.dart';

class SunnahsAndHeresies extends StatelessWidget {
  final bool isSunnah;
  const SunnahsAndHeresies({super.key, required this.isSunnah});

  @override
  Widget build(BuildContext context) {
    final ctrl = TeachingPrayerController.instance;
    final eventCtrl = EventController.instance;
    final currentMonth = eventCtrl.hijriNow.hMonth;

    // التحقق من وجود بيانات للشهر الحالي
    if (!ctrl.hasDataForMonth(currentMonth)) {
      return const SizedBox.shrink();
    }

    final monthData = ctrl.getMonthData(currentMonth);
    if (monthData == null || !monthData.hasContent) {
      return const SizedBox.shrink();
    }

    final sunnahs = ctrl.getSunnahsForMonth(currentMonth);
    final heresies = ctrl.getHeresiesForMonth(currentMonth);
    final lang = ctrl.currentLang;

    return ListView(
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      children: [
        // عرض الحديث/الآية إن وُجد
        // if (hadith != null) _HadithCard(hadith: hadith),

        // عرض السنن
        if (isSunnah && sunnahs.isNotEmpty) ...[
          // _CategoryHeader(
          //   title: _getLocalizedText('sunnahs', lang),
          //   icon: Icons.check_circle_outline,
          //   color: Colors.green,
          // ),
          const Gap(8),
          _ItemsGrid(
            items: sunnahs,
            lang: lang,
            title: _getLocalizedText('sunnahs', lang),
            isSunnah: true,
          ),
          const Gap(8),
        ],

        // عرض البدع
        if (!isSunnah && heresies.isNotEmpty) ...[
          // _CategoryHeader(
          //   title: _getLocalizedText('heresies', lang),
          //   icon: Icons.warning_amber_rounded,
          //   color: Colors.orange,
          // ),
          const Gap(8),
          _ItemsGrid(
            items: heresies,
            lang: lang,
            title: _getLocalizedText('heresies', lang),
            isSunnah: false,
          ),
        ],

        const Gap(8),
      ],
    );
  }

  static String _getLocalizedText(String key, String lang) {
    const Map<String, Map<String, String>> texts = {
      'sunnahs': {
        'ar': 'السُّنن',
        'en': 'Sunnahs',
        'tr': 'Sünnetler',
        'ur': 'سنتیں',
        'id': 'Sunnah',
        'ms': 'Sunnah',
        'bn': 'সুন্নাহ',
        'es': 'Sunnas',
      },
      'heresies': {
        'ar': 'البِدَع',
        'en': 'Innovations (Bid\'ah)',
        'tr': 'Bid\'atler',
        'ur': 'بدعات',
        'id': 'Bid\'ah',
        'ms': 'Bid\'ah',
        'bn': 'বিদ\'আত',
        'es': 'Innovaciones',
      },
    };
    return texts[key]?[lang] ?? texts[key]?['ar'] ?? key;
  }
}

/// بطاقة عرض الحديث/الآية
class _HadithCard extends StatelessWidget {
  final HadithInfo hadith;
  const _HadithCard({required this.hadith});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ArabicJustifiedRichText(
          textSpan: TextSpan(
            children: hadith.ayahOrHadith.buildTextString(),
            style: TextStyle(
              color: context.theme.colorScheme.inversePrimary,
              fontSize: 8,
              fontFamily: AppFonts.current,
              height: 1.8,
            ),
          ),
          textAlign: TextAlign.justify,
        ),
        if (hadith.bookInfo.isNotEmpty) ...[
          const Gap(12),
          Text(
            hadith.bookInfo,
            style: TextStyle(
              color: context.theme.colorScheme.inversePrimary
                  .withValues(alpha: .6),
              fontSize: 12,
              fontFamily: AppFonts.current,
            ),
            textAlign: TextAlign.start,
          ),
        ],
      ],
    );
  }
}

/// شبكة عرض العناصر (سنن أو بدع)
class _ItemsGrid extends StatelessWidget {
  final List<dynamic> items;
  final String lang;
  final bool isSunnah;
  final String title;

  const _ItemsGrid({
    required this.items,
    required this.lang,
    required this.isSunnah,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      children: items.map((item) {
        final name = isSunnah
            ? (item as SunnahItem).resolveName(lang)
            : (item as HeresyItem).resolveName(lang);
        final description = isSunnah
            ? (item as SunnahItem).resolveDescription(lang)
            : (item as HeresyItem).resolveDescription(lang);

        return _BranchTile(
          name: name,
          title: title,
          subtitle: description,
          isSunnah: isSunnah,
        );
      }).toList(),
    );
  }
}
