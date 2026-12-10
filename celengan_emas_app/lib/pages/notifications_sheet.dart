import 'package:flutter/material.dart';

import '../models/user_notification.dart';
import '../services/api_service.dart';
import 'common.dart';

/// Menampilkan modal BottomSheet berisi daftar notifikasi pergerakan harga emas.
Future<int?> showNotificationsSheet(BuildContext context) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: CeColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _NotificationsSheet(),
  );
}

class _NotificationsSheet extends StatefulWidget {
  const _NotificationsSheet();

  @override
  State<_NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<_NotificationsSheet> {
  List<UserNotification> _notifications = const <UserNotification>[];
  int _unreadCount = 0;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final feed = await ApiService.fetchNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = feed.notifications;
        _unreadCount = feed.unreadCount;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat notifikasi.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _markAsRead(UserNotification item) async {
    if (item.isRead) return;
    setState(() {
      _notifications = _notifications
          .map((n) => n.id == item.id ? n.copyWith(isRead: true) : n)
          .toList();
      _unreadCount = _unreadCount > 0 ? _unreadCount - 1 : 0;
    });
    try {
      await ApiService.markNotificationRead(item.id);
    } catch (_) {
      await _loadNotifications();
    }
  }

  Future<void> _markAllRead() async {
    if (_unreadCount == 0) return;
    setState(() {
      _notifications =
          _notifications.map((n) => n.copyWith(isRead: true)).toList();
      _unreadCount = 0;
    });
    try {
      await ApiService.markAllNotificationsRead();
    } catch (_) {
      await _loadNotifications();
    }
  }

  Future<void> _deleteOne(UserNotification item) async {
    setState(() {
      _notifications =
          _notifications.where((n) => n.id != item.id).toList();
      if (!item.isRead && _unreadCount > 0) {
        _unreadCount--;
      }
    });
    try {
      await ApiService.deleteNotification(item.id);
    } catch (_) {
      await _loadNotifications();
    }
  }

  Future<void> _clearAll() async {
    if (_notifications.isEmpty) return;
    setState(() {
      _notifications = const <UserNotification>[];
      _unreadCount = 0;
    });
    try {
      await ApiService.clearAllNotifications();
    } catch (_) {
      await _loadNotifications();
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.72;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_unreadCount);
        }
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: CeColors.cardHigh,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.notifications_active_outlined,
                        color: CeColors.gold,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Notifikasi Harga Emas',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: CeColors.text,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(_unreadCount),
                    icon: const Icon(
                      Icons.close,
                      color: CeColors.textMuted,
                      size: 20,
                    ),
                  ),
                ],
              ),
              if (_notifications.isNotEmpty)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _unreadCount > 0 ? _markAllRead : null,
                      child: Text(
                        'Tandai Semua Dibaca',
                        style: TextStyle(
                          fontSize: 12,
                          color: _unreadCount > 0
                              ? CeColors.gold
                              : CeColors.textMuted,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _clearAll,
                      child: const Text(
                        'Hapus Semua',
                        style: TextStyle(fontSize: 12, color: CeColors.red),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 6),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: CeColors.gold),
                      )
                    : _errorMessage != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _errorMessage!,
                                  style: const TextStyle(
                                    color: CeColors.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: _loadNotifications,
                                  child: const Text(
                                    'Coba Lagi',
                                    style: TextStyle(color: CeColors.gold),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : _notifications.isEmpty
                            ? const Center(
                                child: Text(
                                  'Belum ada notifikasi pergerakan harga emas.',
                                  style: TextStyle(
                                    color: CeColors.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: _notifications.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, index) {
                                  final item = _notifications[index];
                                  final isUp = item.title
                                      .toLowerCase()
                                      .contains('naik');
                                  return Dismissible(
                                    key: ValueKey('notif-${item.id}'),
                                    direction: DismissDirection.endToStart,
                                    onDismissed: (_) => _deleteOne(item),
                                    background: Container(
                                      alignment: Alignment.centerRight,
                                      padding: const EdgeInsets.only(right: 16),
                                      decoration: BoxDecoration(
                                        color: const Color(0x33F87171),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.delete_outline,
                                        color: CeColors.red,
                                      ),
                                    ),
                                    child: InkWell(
                                      onTap: () => _markAsRead(item),
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: CeColors.cardDeep,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: item.isRead
                                              ? null
                                              : Border.all(
                                                  color: CeColors.gold
                                                      .withValues(alpha: 0.4),
                                                ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: (isUp
                                                        ? CeColors.green
                                                        : CeColors.red)
                                                    .withValues(alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Icon(
                                                isUp
                                                    ? Icons.trending_up
                                                    : Icons.trending_down,
                                                size: 18,
                                                color: isUp
                                                    ? CeColors.green
                                                    : CeColors.red,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          item.title,
                                                          style: TextStyle(
                                                            fontSize: 13,
                                                            fontWeight: item.isRead
                                                                ? FontWeight.w500
                                                                : FontWeight.bold,
                                                            color: CeColors.text,
                                                          ),
                                                        ),
                                                      ),
                                                      if (!item.isRead)
                                                        Container(
                                                          width: 7,
                                                          height: 7,
                                                          decoration:
                                                              const BoxDecoration(
                                                            color: CeColors.gold,
                                                            shape:
                                                                BoxShape.circle,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    item.body,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: CeColors.textMuted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: () => _deleteOne(item),
                                              icon: const Icon(
                                                Icons.close,
                                                size: 16,
                                                color: CeColors.textMuted,
                                              ),
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints.tightFor(
                                                width: 24,
                                                height: 24,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
