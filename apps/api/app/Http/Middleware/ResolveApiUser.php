<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use App\Models\User;
use Closure;
use Illuminate\Http\Request;
use Laravel\Sanctum\PersonalAccessToken;
use Symfony\Component\HttpFoundation\Response;

/**
 * Resolves the Sanctum user on public API routes when a valid bearer token
 * is present, so personalised fields (liked_by_me, my_reaction, attending)
 * work without making those routes authenticated. Never rejects: requests
 * without a token (or with an invalid one) continue as anonymous, and
 * protected routes still enforce auth:sanctum downstream.
 */
class ResolveApiUser
{
    public function handle(Request $request, Closure $next): Response
    {
        $token = $request->bearerToken();

        if ($token !== null && $token !== '') {
            $accessToken = PersonalAccessToken::findToken($token);
            $user = $accessToken?->tokenable;

            if ($user instanceof User) {
                // Attach the token so currentAccessToken() (logout) works
                // even though Sanctum's guard short-circuits on the resolver.
                $user->withAccessToken($accessToken);
                $request->setUserResolver(fn (): User => $user);
            }
        }

        return $next($request);
    }
}
