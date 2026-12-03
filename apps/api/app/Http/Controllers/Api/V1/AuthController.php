<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Enums\Role;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\LoginRequest;
use App\Http\Requests\Api\V1\RegisterRequest;
use App\Http\Resources\Api\V1\UserResource;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
    public function register(RegisterRequest $request): JsonResponse
    {
        $user = new User;
        $user->name = $request->string('name')->toString();
        $user->email = $request->string('email')->toString();
        $user->password = Hash::make($request->string('password')->toString());
        $user->is_active = true;
        $user->save();

        $user->assignRole(Role::User->value);

        return response()->json([
            'message' => 'Account created.',
            'data' => [
                'user' => new UserResource($user->load('roles')),
                'token' => $user->createToken('mobile')->plainTextToken,
                'token_type' => 'Bearer',
            ],
        ], 201);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $credentials = $request->only('email', 'password');

        if (! auth()->attempt($credentials)) {
            return response()->json(['message' => 'Invalid credentials.'], 401);
        }

        /** @var User $user */
        $user = auth()->user();

        if (! $user->isActive()) {
            auth()->logout();
            $user->tokens()->delete();

            return response()->json(['message' => 'This account is not active.'], 403);
        }

        return response()->json([
            'message' => 'Authenticated.',
            'data' => [
                'user' => new UserResource($user->load('roles')),
                'token' => $user->createToken('mobile')->plainTextToken,
                'token_type' => 'Bearer',
            ],
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()?->currentAccessToken()?->delete();

        return response()->json(['message' => 'Logged out.']);
    }

    public function me(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        return response()->json([
            'data' => new UserResource($user->load('roles')),
        ]);
    }
}
