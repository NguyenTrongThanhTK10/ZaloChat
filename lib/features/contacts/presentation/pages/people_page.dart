import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/people_search.dart';

class PeoplePage extends StatelessWidget {
  const PeoplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mọi người')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: PeopleSearch(
            onViewProfile: (id) =>
                context.push('/people/${Uri.encodeComponent(id)}'),
            onOpenChat: (conversation) =>
                context.push('/chat/${Uri.encodeComponent(conversation.id)}'),
          ),
        ),
      ),
    );
  }
}
