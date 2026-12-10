/// Model satu notifikasi pengguna (mis. peringatan perubahan harga emas).
class UserNotification {
  const UserNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    this.createdAt,
  });

  final int id;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final String? createdAt;

  factory UserNotification.fromJson(Map<String, dynamic> json) {
    return UserNotification(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: (json['title'] ?? '') as String,
      body: (json['body'] ?? '') as String,
      type: (json['type'] ?? 'price_alert') as String,
      isRead: json['is_read'] == true,
      createdAt: json['created_at'] as String?,
    );
  }

  UserNotification copyWith({bool? isRead}) {
    return UserNotification(
      id: id,
      title: title,
      body: body,
      type: type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}

/// Ringkasan daftar notifikasi beserta jumlah yang belum dibaca.
class UserNotificationFeed {
  const UserNotificationFeed({
    required this.unreadCount,
    required this.notifications,
  });

  final int unreadCount;
  final List<UserNotification> notifications;

  factory UserNotificationFeed.fromJson(Map<String, dynamic> json) {
    final rawItems = json['notifications'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map(
              (item) => UserNotification.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList()
        : <UserNotification>[];

    return UserNotificationFeed(
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      notifications: items,
    );
  }
}
