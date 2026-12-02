import 'package:aqim/presentation/prayers/domain/menu_bar_panel_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gap/gap.dart';

import 'menu_bar_panel_actions.dart';
import 'menu_bar_panel_bento.dart';
import 'menu_bar_panel_palette.dart';
import 'menu_bar_panel_surface.dart';

/// محتوى لوحة شريط القوائم على macOS (نافذة 340×440 بمحرك Flutter مستقل): عديم
/// الحالة وخالٍ من أي متحكم — نصوص جاهزة من [MenuBarPanelData] وأفعال تُرفع إلى
/// المستدعي. مقاسات ثابتة بلا ScreenUtil. Esc يغلق اللوحة.
class MenuBarPanel extends StatelessWidget {
  const MenuBarPanel({
    super.key,
    required this.data,
    this.onOpenApp,
    this.onOpenSettings,
    this.onStopAdhan,
    this.onEscape,
  });

  final MenuBarPanelData data;
  final VoidCallback? onOpenApp, onOpenSettings, onStopAdhan, onEscape;

  @override
  Widget build(BuildContext context) {
    // القطع المشتركة بين حالة وجود المواقيت وحالة «حدد موقعك».
    final coverageCard = MenuBarCoverageCard(data: data);
    final bottomBar = MenuBarBottomBar(
      openLabel: data.openLabel,
      settingsLabel: data.settingsLabel,
      stopLabel: data.stopLabel,
      playing: data.adhanPlaying,
      onOpen: onOpenApp,
      onSettings: onOpenSettings,
      onStop: onStopAdhan,
    );
    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          onEscape?.call();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: MenuBarSurface(
        child: data.prayers.isEmpty
            ? _LocationNeeded(
                data: data,
                coverageCard: coverageCard,
                bottomBar: bottomBar,
              )
            : MenuBarBento(
                data: data,
                coverageCard: coverageCard,
                bottomBar: bottomBar,
              ),
      ),
    );
  }
}

/// قبل جهوزية أي لقطة: مؤشر انتظار على جسم اللوحة (النافذة شفافة حتى أول لقطة).
class MenuBarPanelLoading extends StatelessWidget {
  const MenuBarPanelLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return MenuBarSurface(
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: MenuBarPalette.of(context).ink,
          ),
        ),
      ),
    );
  }
}

/// بلا مواقيت: نص «افتح أقم لتحديد موقعك»، وبطاقة التغطية تبقى (تخبر أن
/// شيئًا غير مجدول)، والشريط السفلي.
class _LocationNeeded extends StatelessWidget {
  const _LocationNeeded({
    required this.data,
    required this.coverageCard,
    required this.bottomBar,
  });

  final MenuBarPanelData data;
  final Widget coverageCard, bottomBar;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // البطاقتان مجموعة واحدة وسط المساحة، لا موزعتان على طرفيها.
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MenuBarCard(
                    glow: true,
                    child: Row(
                      children: [
                        const MenuBarIconBadge(
                          icon: Icons.location_off_outlined,
                        ),
                        const Gap(12),
                        Expanded(
                          child: Text(
                            data.locationNeeded,
                            style: menuBarText(
                              15,
                              color: palette.ink,
                              weight: FontWeight.w700,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Gap(10),
                  SizedBox(height: 96, child: coverageCard),
                ],
              ),
            ),
          ),
          const Gap(12),
          bottomBar,
        ],
      ),
    );
  }
}

/// بطاقة التغطية: آخر يوم تغطيه الإشعارات مختصرًا (والسطر الكامل تلميحًا)
/// مع مؤشر حالة — يطمئن المستخدم ويشخّص الانقطاع.
class MenuBarCoverageCard extends StatelessWidget {
  const MenuBarCoverageCard({super.key, required this.data});

  final MenuBarPanelData data;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    return Tooltip(
      message: data.coverageLine,
      child: MenuBarCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: MenuBarLabel(
                    data.notificationsLabel,
                    icon: Icons.notifications_none_rounded,
                  ),
                ),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: data.coverageActive
                        ? palette.sage
                        : palette.ink.withValues(alpha: .35),
                    boxShadow: data.coverageActive
                        ? [
                            BoxShadow(
                              color: palette.sage.withValues(alpha: .6),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              data.coverageUntil,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: menuBarText(
                13,
                color: palette.ink,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
