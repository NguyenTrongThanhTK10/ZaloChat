import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/chat_preferences_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/chat_avatar.dart';
import '../../../../core/widgets/content_state.dart';
import '../../../../core/widgets/search_input.dart';
import '../../../contacts/presentation/widgets/people_search.dart';
import '../../domain/entities/conversation.dart';
import '../providers/conversation_providers.dart';

enum _ConversationFilter { all, unread }

class ConversationsPage extends ConsumerStatefulWidget {
  const ConversationsPage({super.key});

  @override
  ConsumerState<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends ConsumerState<ConversationsPage> {
  final _searchController = TextEditingController();
  String _query = '';
  _ConversationFilter _filter = _ConversationFilter.all;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final query = _searchController.text.trim().toLowerCase();
      if (query != _query) setState(() => _query = query);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final conversations = ref.watch(conversationListProvider);
    final showPreview = ref.watch(messagePreviewProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tin nhắn'),
        actions: [
          IconButton.filled(
            tooltip: 'Tin nhắn mới',
            onPressed: _showNewChatSheet,
            icon: const Icon(Icons.edit_square),
          ),
          const SizedBox(width: AppSpacing.lg),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              _SearchAndFilters(
                controller: _searchController,
                filter: _filter,
                onFilterChanged: (value) => setState(() => _filter = value),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: conversations.when(
                    loading: () => const ConversationListSkeleton(),
                    error: (_, _) => ContentState(
                      icon: Icons.wifi_off_rounded,
                      title: 'Không tải được tin nhắn',
                      message: 'Kiểm tra kết nối rồi thử lại.',
                      actionLabel: 'Thử lại',
                      onAction: _refresh,
                    ),
                    data: (items) => _conversationList(items, showPreview),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _refresh() =>
      ref.read(conversationListProvider.notifier).refresh();

  Widget _conversationList(List<Conversation> items, bool showPreview) {
    if (items.isEmpty) {
      return ContentState(
        icon: Icons.forum_outlined,
        title: 'Chưa có cuộc trò chuyện',
        message: 'Tìm một người để gửi tin nhắn đầu tiên.',
        actionLabel: 'Tin nhắn mới',
        actionIcon: Icons.edit_square,
        onAction: _showNewChatSheet,
      );
    }

    final visible =
        items.where((conversation) {
          if (_filter == _ConversationFilter.unread &&
              conversation.unreadCount == 0) {
            return false;
          }
          if (_query.isEmpty ||
              conversation.title.toLowerCase().contains(_query)) {
            return true;
          }
          return showPreview &&
              conversation.lastMessagePreview?.toLowerCase().contains(_query) ==
                  true;
        }).toList()..sort((a, b) {
          if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
          final aTime = a.lastMessageAt;
          final bTime = b.lastMessageAt;
          if (aTime == null) return bTime == null ? 0 : 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });

    if (visible.isEmpty) {
      if (_query.isNotEmpty) {
        return ContentState(
          icon: Icons.search_off_rounded,
          title: 'Không tìm thấy cuộc trò chuyện',
          message: showPreview
              ? 'Thử tìm bằng tên hoặc nội dung khác.'
              : 'Thử tìm bằng tên cuộc trò chuyện.',
          actionLabel: 'Xóa tìm kiếm',
          actionIcon: Icons.close_rounded,
          onAction: _searchController.clear,
        );
      }
      return ContentState(
        icon: Icons.mark_chat_read_outlined,
        title: 'Bạn đã đọc hết tin nhắn',
        message: 'Các cuộc trò chuyện vẫn có trong mục Tất cả.',
        actionLabel: 'Xem tất cả',
        actionIcon: Icons.forum_outlined,
        onAction: () => setState(() => _filter = _ConversationFilter.all),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      itemCount: visible.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final conversation = visible[index];
        return _ConversationTile(
          conversation: conversation,
          showPreview: showPreview,
          onAvatarTap: () => context.push(
            '/people/${Uri.encodeComponent(conversation.peerId)}',
          ),
          onTap: () =>
              context.push('/chat/${Uri.encodeComponent(conversation.id)}'),
        );
      },
    );
  }

  void _showNewChatSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheetContext) {
        final router = GoRouter.of(sheetContext);

        void open(String location) {
          Navigator.of(sheetContext).pop();
          router.push(location);
        }

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 520,
              child: LayoutBuilder(
                builder: (context, constraints) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (constraints.maxHeight >= 150)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.sm,
                          0,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Tin nhắn mới',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Đóng',
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: PeopleSearch(
                        forNewChat: true,
                        onViewProfile: (id) =>
                            open('/people/${Uri.encodeComponent(id)}'),
                        onOpenChat: (conversation) => open(
                          '/chat/${Uri.encodeComponent(conversation.id)}',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SearchAndFilters extends StatelessWidget {
  const _SearchAndFilters({
    required this.controller,
    required this.filter,
    required this.onFilterChanged,
  });

  final TextEditingController controller;
  final _ConversationFilter filter;
  final ValueChanged<_ConversationFilter> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        children: [
          SearchInput(controller: controller, hint: 'Tìm cuộc trò chuyện'),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: AppSpacing.sm,
              children: [
                _chip('Tất cả', _ConversationFilter.all),
                _chip('Chưa đọc', _ConversationFilter.unread),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, _ConversationFilter value) {
    return ChoiceChip(
      label: Text(label),
      showCheckmark: false,
      selected: filter == value,
      onSelected: (_) => onFilterChanged(value),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.onTap,
    required this.onAvatarTap,
    required this.showPreview,
  });

  final Conversation conversation;
  final VoidCallback onTap;
  final VoidCallback onAvatarTap;
  final bool showPreview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unread = conversation.unreadCount > 0;
    final scheme = theme.colorScheme;
    final preview = conversation.lastMessagePreview?.trim();
    final previewLabel = switch ((conversation.isTyping, showPreview)) {
      (true, _) => 'Đang nhập…',
      (_, false) => 'Nội dung tin nhắn đã ẩn',
      _ => preview == null || preview.isEmpty ? 'Chưa có tin nhắn' : preview,
    };

    return Material(
      color: unread
          ? Color.alphaBlend(
              scheme.primary.withValues(alpha: 0.07),
              scheme.surface,
            )
          : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Xem thông tin ${conversation.title}',
                padding: EdgeInsets.zero,
                iconSize: 52,
                onPressed: onAvatarTap,
                icon: ChatAvatar(
                  name: conversation.title,
                  imageUrl: conversation.avatarUrl,
                  online: conversation.isOnline == true,
                  isGroup: conversation.isGroup,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.title,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          _timeLabel(conversation.lastMessageAt),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: unread
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                            fontWeight: unread
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            previewLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: conversation.isTyping
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                              fontWeight: unread
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (conversation.isPinned || conversation.isMuted) ...[
                          const SizedBox(width: AppSpacing.xs),
                          if (conversation.isPinned)
                            Tooltip(
                              message: 'Đã ghim',
                              child: Icon(
                                Icons.push_pin_rounded,
                                size: 15,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          if (conversation.isMuted)
                            Tooltip(
                              message: 'Đã tắt thông báo',
                              child: Icon(
                                Icons.notifications_off_outlined,
                                size: 15,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                        if (unread) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Semantics(
                            label:
                                '${conversation.unreadCount} tin nhắn chưa đọc',
                            excludeSemantics: true,
                            child: Badge(
                              label: Text(
                                conversation.unreadCount > 99
                                    ? '99+'
                                    : '${conversation.unreadCount}',
                              ),
                              backgroundColor: scheme.primary,
                              textColor: scheme.onPrimary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _timeLabel(DateTime? timestamp) {
    if (timestamp == null) return '';
    final date = timestamp.toLocal();
    final today = DateTime.now();
    if (date.year == today.year &&
        date.month == today.month &&
        date.day == today.day) {
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';
  }
}
