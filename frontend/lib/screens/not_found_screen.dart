import 'package:go_router/go_router.dart';

import '../ui.dart';
import '../widgets/buttons.dart';
import '../widgets/feedback.dart';

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key, this.title = 'Page not found', this.message});

  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: EmptyState(
          icon: Icons.travel_explore_rounded,
          title: title,
          message: message ?? "The page you're looking for doesn't exist or was moved.",
          action: PrimaryButton(label: 'Back to my notes', icon: Icons.home_rounded, onPressed: () => context.go('/notes')),
        ),
      );
}
