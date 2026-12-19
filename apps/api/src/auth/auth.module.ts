import {
  CanActivate, ExecutionContext, Injectable, Module,
  ServiceUnavailableException, UnauthorizedException,
} from '@nestjs/common';
import { createRemoteJWKSet, customFetch, errors, jwtVerify } from 'jose';

class JwksUnavailableError extends Error {}

export type AccountRequest = { headers: { authorization?: string }; accountId: string; catalogModerator: boolean; socialModerator: boolean; premium: boolean; premiumAdmin: boolean; email?: string };

@Injectable()
export class SupabaseAuthGuard implements CanActivate {
  private jwks?: ReturnType<typeof createRemoteJWKSet>;

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AccountRequest>();
    const token = request.headers.authorization?.match(/^Bearer ([^\s]+)$/i)?.[1];
    if (!token) {
      throw new UnauthorizedException('Entre na sua conta para continuar.');
    }

    const supabaseUrl = process.env.SUPABASE_URL;
    if (!supabaseUrl) {
      throw new ServiceUnavailableException('Autenticação indisponível.');
    }

    const issuer = process.env.SUPABASE_JWT_ISSUER ?? supabaseUrl.replace(/\/$/, '') + '/auth/v1';
    const options = { issuer, audience: 'authenticated', requiredClaims: ['sub', 'iat', 'exp'] };
    const legacySecret = process.env.SUPABASE_JWT_SECRET;

    try {
      const result = legacySecret
        ? await jwtVerify(token, new TextEncoder().encode(legacySecret), {
            ...options, algorithms: ['HS256'],
          })
        : await jwtVerify(token, this.jwks ??= createRemoteJWKSet(
            new URL(supabaseUrl.replace(/\/$/, '') + '/auth/v1/.well-known/jwks.json'),
            {
              [customFetch]: async (url, init) => {
                try {
                  const response = await fetch(url, init);
                  if (response.status !== 200) {
                    await response.body?.cancel();
                    throw new JwksUnavailableError();
                  }
                  return response;
                } catch (cause) {
                  throw new JwksUnavailableError('Falha ao obter JWKS.', { cause });
                }
              },
            },
          ), { ...options, algorithms: ['ES256', 'RS256', 'EdDSA'] });

      const { payload } = result;
      if (payload.role !== 'authenticated' ||
          !payload.sub?.match(/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i)) {
        throw new UnauthorizedException();
      }
      request.accountId = payload.sub;
      request.email = typeof payload.email === 'string' ? payload.email : undefined;
      const metadata = payload.app_metadata;
      request.catalogModerator = typeof metadata === 'object' && metadata !== null &&
        'meu_acervo_catalog_moderator' in metadata && metadata.meu_acervo_catalog_moderator === true;
      request.socialModerator = typeof metadata === 'object' && metadata !== null &&
        'meu_acervo_social_moderator' in metadata && metadata.meu_acervo_social_moderator === true;
      request.premiumAdmin = typeof metadata === 'object' && metadata !== null &&
        'meu_acervo_premium_admin' in metadata && metadata.meu_acervo_premium_admin === true;
      request.premium = typeof metadata === 'object' && metadata !== null &&
        'meu_acervo_premium' in metadata && metadata.meu_acervo_premium === true;
      return true;
    } catch (error) {
      if (error instanceof JwksUnavailableError ||
          error instanceof errors.JWKSTimeout ||
          error instanceof errors.JWKSInvalid ||
          (error instanceof errors.JOSEError && error.cause instanceof SyntaxError)) {
        throw new ServiceUnavailableException('Autenticação temporariamente indisponível.');
      }
      throw new UnauthorizedException('Sessão inválida ou expirada.');
    }
  }
}

@Module({ providers: [SupabaseAuthGuard], exports: [SupabaseAuthGuard] })
export class AuthModule {}
