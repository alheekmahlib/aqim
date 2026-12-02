import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:aqim/presentation/prayers/domain/adhan_window_policy.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../../services/api_client.dart';
import '../../../services/notifications_helper.dart';
import '../../../utils/constants/api_constants.dart';
import '../data/model/post_model.dart';

class LocalNotificationsController extends GetxController {
  static LocalNotificationsController get instance =>
      Get.isRegistered<LocalNotificationsController>()
      ? Get.find<LocalNotificationsController>()
      : Get.put(LocalNotificationsController(), permanent: true);

  RxList<PostModel> postsList = <PostModel>[].obs;
  final box = GetStorage();
  Timer? _timer;

  @override
  void onInit() {
    super.onInit();
    // NotifyHelper().notificationBadgeListener();
    // fetchNewNotifications();
    loadReadStatus();
  }

  int get unreadCount =>
      postsList.where((n) => n.appName == 'zad' && !n.opened).length;

  Future<bool> fetchNewNotifications() async {
    // box.remove('lastSeenPostId');
    // box.remove('readPosts');
    try {
      final response = await ApiClient().request(
        endpoint: ApiConstants.notificationsUrl,
        method: HttpMethod.get,
      );

      if (response.isRight) {
        // فك ترميز JSON الخام إلى كائن Dart
        List<dynamic> jsonData = jsonDecode(response.right as String);
        List<PostModel> jsonResponse = jsonData
            .map((item) => PostModel.fromJson(item))
            .toList();
        postsList.value = jsonResponse;
        log('Posts loaded: ${postsList.length}');

        loadReadStatus();
        int lastSeenPostId = box.read('lastSeenPostId') ?? 0;

        int newLastSeenPostId = lastSeenPostId;
        update();
        final freshPosts = jsonResponse
            .where((post) => post.id > lastSeenPostId && post.appName == 'zad')
            .toList();

        // iOS/macOS: لا يتجاوز مجموع الإشعارات المحجوزة خانات المنصة (64/100)،
        // وإلا حذف النظام إشعاراتٍ عشوائيًا. المنشورات تُجدول بعد 10 ثوانٍ فلا
        // تتراكم، فيكفي قصر كل جلبٍ على الخانات المحجوزة. الأحدث تُختار بترتيب
        // المعرّف صراحةً: لا نفترض أن جواب الخادم مرتّب من الأقدم للأحدث.
        final postsToSchedule = Platform.isIOS || Platform.isMacOS
            ? AdhanWindowPolicy.keepNewest(
                freshPosts,
                AdhanWindowPolicy.reservedPostSlots,
                (post) => post.id,
              )
            : freshPosts;

        for (var post in postsToSchedule) {
          await NotifyHelper().scheduledNotification(
            reminderId: post.id,
            title: post.title,
            summary: post.title,
            body: post.body,
            time: DateTime.now().add(const Duration(seconds: 10)),
            isRepeats: false,
            payload: {'sound_type': 'bell'},
          );
        }

        for (final post in freshPosts) {
          if (post.id > newLastSeenPostId) newLastSeenPostId = post.id;
        }

        await box.write('lastSeenPostId', newLastSeenPostId);
        return true;
      } else {
        log('Failed to load posts, status code: ${response.left.message}');
        return false;
      }
    } catch (e) {
      log('Error fetching notifications: $e');
      return false;
    }
  }

  void markNotificationAsRead(int postId) {
    int index = postsList.indexWhere(
      (notification) => notification.id == postId,
    );
    if (index != -1) {
      postsList[index].opened = true;
      postsList.refresh();
      _saveReadStatus(postId, true);
      NotifyHelper().notificationBadgeListener();
      update();
    }
  }

  void _saveReadStatus(int postId, bool isRead) {
    List<dynamic> readPostsDynamic = box.read<List<dynamic>>('readPosts') ?? [];
    List<int> readPosts = readPostsDynamic.map((e) => e as int).toList();

    if (isRead) {
      if (!readPosts.contains(postId)) {
        readPosts.add(postId);
        log('post read: $postId');
        box.write('readPosts', readPosts);
      }
    } else {
      readPosts.remove(postId);
    }
  }

  void loadReadStatus() {
    List<dynamic> readPostsDynamic = box.read<List<dynamic>>('readPosts') ?? [];
    List<int> readPosts = readPostsDynamic.map((e) => e as int).toList();
    log('Read posts IDs: $readPosts');

    for (var post in postsList) {
      post.opened = readPosts.contains(post.id);
      log('Post ID: ${post.id}, opened: ${post.opened}');
    }
    postsList.refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
