import 'package:go_router/go_router.dart';

import '../features/home/home_page.dart';
import '../features/links/links_page.dart';

final appRouter = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const HomePage()),
    GoRoute(path: '/links', builder: (context, state) => const LinksPage()),
  ],
  redirect: (context, state) => withoutTrailingSlash(state.uri),
  // Unknown paths (typos, old URLs) land on the home page instead of an
  // error screen.
  onException: (context, state, router) => router.go('/'),
);

/// The location to redirect to when [uri] ends in a slash, or null when it
/// does not.
///
/// The /links page is a real file on the server (web/links/index.html) so
/// that search engines get HTTP 200 for it. A static host serves that file
/// at `/links/`, with the slash, and the route is declared as `/links`.
String? withoutTrailingSlash(Uri uri) {
  final path = uri.path;
  if (path.length < 2 || !path.endsWith('/')) return null;
  return uri.replace(path: path.substring(0, path.length - 1)).toString();
}
