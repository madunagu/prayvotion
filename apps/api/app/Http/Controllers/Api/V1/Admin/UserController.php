<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1\Admin;

use App\Domain\Identity\Actions\ManageRole;
use App\Enums\Role;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\AssignRoleRequest;
use App\Http\Resources\Api\V1\UserResource;
use App\Models\AdminAuditLog;
use App\Models\User;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\Gate;
use RuntimeException;

class UserController extends Controller
{
    public function __construct(private readonly ManageRole $manageRole) {}

    public function index(): AnonymousResourceCollection
    {
        $this->authorize('viewAny', User::class);

        return UserResource::collection(User::query()->with('roles')->paginate(15));
    }

    public function show(User $user): UserResource
    {
        $this->authorize('view', $user);

        return new UserResource($user->load('roles'));
    }

    public function assignRole(AssignRoleRequest $request, User $user): JsonResponse
    {
        Gate::authorize('assign.roles');
        $role = Role::from($request->string('role')->toString());

        try {
            $this->manageRole->assign($request->user(), $user, $role);
        } catch (RuntimeException $exception) {
            throw new AuthorizationException($exception->getMessage());
        }

        return response()->json([
            'message' => 'Role assigned.',
            'data' => new UserResource($user->load('roles')),
        ]);
    }

    public function revokeRole(Request $request, User $user, string $role): JsonResponse
    {
        Gate::authorize('assign.roles');

        try {
            $parsedRole = Role::from($role);
        } catch (\ValueError) {
            abort(422, 'Unknown role.');
        }

        try {
            $this->manageRole->revoke($request->user(), $user, $parsedRole);
        } catch (RuntimeException $exception) {
            throw new AuthorizationException($exception->getMessage());
        }

        return response()->json([
            'message' => 'Role revoked.',
            'data' => new UserResource($user->load('roles')),
        ]);
    }

    public function deactivate(Request $request, User $user): JsonResponse
    {
        $this->authorize('delete', $user);

        try {
            $this->manageRole->deactivate($request->user(), $user);
        } catch (RuntimeException $exception) {
            throw new AuthorizationException($exception->getMessage());
        }

        return response()->json([
            'message' => 'Account deactivated.',
            'data' => new UserResource($user->load('roles')),
        ]);
    }

    public function update(Request $request, User $user): JsonResponse
    {
        $this->authorize('update', $user);
        $data = $request->validate([
            'name' => ['sometimes', 'string', 'max:255'],
            'email' => ['sometimes', 'email', 'max:255', 'unique:users,email,'.$user->id.',id'],
        ]);
        $user->fill($data);
        $user->save();

        return response()->json(['data' => new UserResource($user->load('roles'))]);
    }

    public function auditLogs(): JsonResponse
    {
        Gate::authorize('view.audit.logs');

        return response()->json([
            'data' => AdminAuditLog::query()->latest('created_at')->paginate(15),
        ]);
    }
}
