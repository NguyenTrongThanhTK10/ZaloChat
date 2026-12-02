import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/chat_avatar.dart';
import '../../../../core/widgets/content_state.dart';
import '../../../../core/widgets/search_input.dart';
import '../../../conversations/domain/entities/conversation.dart';
import '../../../conversations/presentation/providers/conversation_providers.dart';

class PeopleSearch extends ConsumerStatefulWidget {
  const PeopleSearch({
    super.key,
    required this.onViewProfile,
    required this.onOpenChat,
    this.forNewChat = false,
  });

  final ValueChanged<String> onViewProfile;
  final ValueChanged<Conversation> onOpenChat;
  final bool forNewChat;

  @override
  ConsumerState<PeopleSearch> createState() => _PeopleSearchState();
}

class _PeopleSearchState extends ConsumerState<PeopleSearch> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _input = '';
  String _query = '';
  String? _startingId;

  int get _minimumQueryLength => widget.forNewChat ? 2 : 0;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final input = _search.text.trim();
    if (input == _input) return;
    _debounce?.cancel();
    setState(() {
      _input = input;
      if (input.isEmpty) _query = '';
    });
    if (input == _query || input.length < _minimumQueryLength) return;
    _debounce = Timer(const Duration(milliseconds: 300), () {
      setState(() => _query = input);
    });
  }

  Future<void> _openChat(String userId) async {
    if (_startingId != null) return;
    setState(() => _startingId = userId);
    try {
      final conversation = await ref
          .read(conversationListProvider.notifier)
          .start(userId);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        widget.onOpenChat(conversation);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiException.from(error).message)),
        );
      }
    } finally {
      if (mounted) setState(() => _startingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: SearchInput(
            controller: _search,
            hint: 'Tìm theo tên hoặc email',
            maxLength: 80,
            autofocus: widget.forNewChat,
          ),
        ),
        Expanded(child: _results(context)),
      ],
    );
  }

  Widget _results(BuildContext context) {
    if (_input.length < _minimumQueryLength) {
      return ContentState(
        icon: Icons.person_search_rounded,
        title: 'Tìm người để trò chuyện',
        message: 'Nhập ít nhất $_minimumQueryLength ký tự để tìm kiếm.',
      );
    }
    if (_input != _query) return const ConversationListSkeleton();

    final scheme = Theme.of(context).colorScheme;
    final search = userSearchProvider(_query);
    return ref
        .watch(search)
        .when(
          loading: () => const ConversationListSkeleton(),
          error: (_, _) => ContentState(
            icon: Icons.wifi_off_rounded,
            title: 'Không tải được danh sách',
            message: 'Kiểm tra kết nối rồi thử lại.',
            actionLabel: 'Thử lại',
            onAction: () => ref.invalidate(search),
          ),
          data: (people) {
            if (people.isEmpty) {
              return ContentState(
                icon: Icons.person_search_rounded,
                title: _query.isEmpty
                    ? 'Chưa có người dùng'
                    : 'Không có kết quả',
                message: _query.isEmpty
                    ? 'Quay lại sau hoặc làm mới danh sách.'
                    : 'Thử tìm bằng tên hoặc email khác.',
                actionLabel: _query.isEmpty ? 'Làm mới' : null,
                onAction: _query.isEmpty ? () => ref.invalidate(search) : null,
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
              itemCount: people.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final person = people[index];
                void viewProfile() => widget.onViewProfile(person.id);
                void openChat() => _openChat(person.id);
                return Material(
                  color: scheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.xs,
                      AppSpacing.sm,
                      AppSpacing.xs,
                    ),
                    onTap: _startingId == null
                        ? (widget.forNewChat ? openChat : viewProfile)
                        : null,
                    leading: ChatAvatar(
                      name: person.displayName,
                      imageUrl: person.avatarUrl,
                      size: 44,
                    ),
                    title: Text(
                      person.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      person.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: _startingId == person.id
                        ? SizedBox.square(
                            dimension: 48,
                            child: Center(
                              child: SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  semanticsLabel: 'Đang mở cuộc trò chuyện',
                                ),
                              ),
                            ),
                          )
                        : IconButton(
                            tooltip: widget.forNewChat
                                ? 'Xem thông tin ${person.displayName}'
                                : 'Nhắn tin cho ${person.displayName}',
                            onPressed: _startingId == null
                                ? (widget.forNewChat ? viewProfile : openChat)
                                : null,
                            color: scheme.primary,
                            icon: Icon(
                              widget.forNewChat
                                  ? Icons.info_outline_rounded
                                  : Icons.chat_bubble_outline_rounded,
                            ),
                          ),
                  ),
                );
              },
            );
          },
        );
  }
}
