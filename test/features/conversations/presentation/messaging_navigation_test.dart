import 'package:appchatdemo/app/app.dart';
import 'package:appchatdemo/app/chat_preferences_provider.dart';
import 'package:appchatdemo/core/theme/app_theme.dart';
import 'package:appchatdemo/features/auth/domain/entities/chat_user.dart';
import 'package:appchatdemo/features/contacts/presentation/pages/people_page.dart';
import 'package:appchatdemo/features/conversations/domain/entities/conversation.dart';
import 'package:appchatdemo/features/conversations/presentation/pages/conversations_page.dart';
import 'package:appchatdemo/features/conversations/presentation/providers/conversation_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _mai = ChatUser(id: 'mai', displayName: 'Mai', email: 'mai@example.com');
const _unread = Conversation(
  id: 'chat-mai',
  title: 'Mai',
  peerId: 'mai',
  unreadCount: 7,
  lastMessagePreview: 'Một bản nháp riêng tư',
);
const _read = Conversation(id: 'chat-linh', title: 'Linh', peerId: 'linh');

class _Conversations extends ConversationListNotifier {
  @override
  Future<List<Conversation>> build() async => [_unread, _read];

  @override
  Future<Conversation> start(String peerUserId) async {
    expect(peerUserId, _mai.id);
    return _unread;
  }
}

class _HiddenPreviews extends MessagePreviewNotifier {
  @override
  bool build() => false;
}

Future<void> _openApp(WidgetTester tester, {bool largeText = false}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) =>
            const AppShell(selectedIndex: 0, child: ConversationsPage()),
      ),
      GoRoute(
        path: '/people',
        builder: (_, _) =>
            const AppShell(selectedIndex: 1, child: PeoplePage()),
      ),
      GoRoute(
        path: '/people/:id',
        builder: (_, state) =>
            Scaffold(body: Text('Hồ sơ ${state.pathParameters['id']}')),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (_, state) =>
            Scaffold(body: Text('Phòng chat ${state.pathParameters['id']}')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        conversationListProvider.overrideWith(_Conversations.new),
        messagePreviewProvider.overrideWith(_HiddenPreviews.new),
        userSearchProvider.overrideWith(
          (_, query) => query.isEmpty || query.toLowerCase() == 'mai'
              ? const [_mai]
              : const [],
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: largeText ? ThemeMode.dark : ThemeMode.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(largeText ? 1.7 : 1)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets(
    'mobile inbox filters unread chats, keeps previews private and opens new chat',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      await _openApp(tester, largeText: true);

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('7'), findsNWidgets(2));
      expect(find.text('Linh'), findsOneWidget);
      await tester.tap(find.text('Chưa đọc'));
      await tester.pumpAndSettle();
      expect(find.text('Linh'), findsNothing);

      await tester.enterText(find.byType(TextField), 'riêng tư');
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy cuộc trò chuyện'), findsOneWidget);
      final clearSearch = find.widgetWithText(FilledButton, 'Xóa tìm kiếm');
      await tester.ensureVisible(clearSearch);
      await tester.tap(clearSearch);
      await tester.pumpAndSettle();
      expect(find.text('Mai'), findsOneWidget);

      await tester.tap(find.byTooltip('Tin nhắn mới'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      final sheetSearch = find.widgetWithText(
        TextField,
        'Tìm theo tên hoặc email',
      );
      await tester.enterText(sheetSearch, 'ma');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Không có kết quả'), findsOneWidget);
      await tester.enterText(sheetSearch, 'mai');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Mai'));
      await tester.pumpAndSettle();
      expect(find.text('Phòng chat chat-mai'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'wide directory opens profiles and chats from distinct controls',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1080, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await _openApp(tester);

      expect(find.byType(NavigationRail), findsOneWidget);
      await tester.tap(find.text('Mọi người').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Mai'));
      await tester.pumpAndSettle();
      expect(find.text('Hồ sơ mai'), findsOneWidget);
      Navigator.of(tester.element(find.text('Hồ sơ mai'))).pop();
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'linh');
      await tester.pump();
      expect(find.byTooltip('Nhắn tin cho Mai'), findsNothing);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Không có kết quả'), findsOneWidget);

      await tester.tap(find.byTooltip('Xóa tìm kiếm'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Nhắn tin cho Mai'));
      await tester.pumpAndSettle();
      expect(find.text('Phòng chat chat-mai'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
