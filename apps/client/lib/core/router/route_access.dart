const _localPages = {
  '/',
  '/acervo',
  '/entrar',
  '/leitura',
  '/perfil',
  '/configuracoes',
  '/configuracoes/armazenamento',
};
const _signIn = '/entrar';
const _recovery = '/recuperar-senha';

String? offlineRedirect(String matchedPath) =>
    _localPages.contains(matchedPath) ? null : '/';

String? accessRedirect({
  required bool authenticated,
  required bool recoveryPending,
  required String matchedPath,
  required Uri uri,
}) {
  if (authenticated && recoveryPending) {
    return matchedPath == _recovery ? null : _recovery;
  }
  if (matchedPath == _recovery) return authenticated ? '/' : _signIn;

  if (!authenticated &&
      !_localPages.contains(matchedPath) &&
      matchedPath != '/acervo-local' &&
      matchedPath != _signIn) {
    return Uri(
      path: _signIn,
      queryParameters: {'redirect': uri.toString()},
    ).toString();
  }

  if (authenticated && matchedPath == _signIn) {
    return _returnDestination(uri.queryParameters['redirect']);
  }
  return null;
}

String _returnDestination(String? value) {
  final target = Uri.tryParse(value ?? '')?.normalizePath();
  if (target == null ||
      target.hasScheme ||
      target.hasAuthority ||
      !target.path.startsWith('/') ||
      target.path.startsWith('//') ||
      target.pathSegments.any(
        (segment) => segment.contains('/') || segment.contains('\\'),
      ) ||
      const {'entrar', 'recuperar-senha'}.contains(
        target.pathSegments.where((part) => part.isNotEmpty).firstOrNull,
      )) {
    return '/';
  }
  return target.toString();
}
