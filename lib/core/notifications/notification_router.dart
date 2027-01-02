import 'package:go_router/go_router.dart';

import '../../nav.dart';
import 'notification_constants.dart';
import 'notification_models.dart';

class NotificationRouter {
  const NotificationRouter(this._router);
  final GoRouter _router;

  void open(ParsedNotification notification) {
    final id = notification.orderId;
    switch (notification.action) {
      case NotificationConstants.trackOrder when id != null:
        _router.go('${AppRoutes.tracking}/$id');
      case NotificationConstants.openPayment when id != null:
        _router.go('${AppRoutes.payment}?commande=$id');
      case NotificationConstants.rateOrder when id != null:
        _router.go('${AppRoutes.reviews}?commande=$id');
      case NotificationConstants.openPromotion:
        _router.go(AppRoutes.coupons);
      case NotificationConstants.openReward:
        _router.go(AppRoutes.rewards);
      case NotificationConstants.openMeals:
        _router.go(AppRoutes.mealWeek);
      case NotificationConstants.openSubscription:
        _router.go(AppRoutes.subscription);
      case NotificationConstants.openCakeQuote:
        _router.go(AppRoutes.cakeBuilder);
      case NotificationConstants.openSupport:
        _router.go(AppRoutes.helpCenter);
      case NotificationConstants.openOrder when id != null:
        _router.go('${AppRoutes.orderDetail}/$id');
      default:
        _router.go(AppRoutes.notifications);
    }
  }
}
