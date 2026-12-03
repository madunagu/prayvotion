<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Enums\Permission;
use App\Enums\Role;
use Illuminate\Database\Seeder;
use Spatie\Permission\Models\Permission as PermissionModel;
use Spatie\Permission\Models\Role as RoleModel;

class RolePermissionSeeder extends Seeder
{
    public function run(): void
    {
        foreach (Permission::cases() as $permission) {
            PermissionModel::findOrCreate($permission->value, 'web');
        }

        $matrix = [
            Role::User->value => [
                Permission::UploadMedia,
                Permission::ManageOwnSubmissions,
            ],
            Role::Admin->value => [
                Permission::UploadMedia,
                Permission::ManageOwnSubmissions,
                Permission::ReviewSubmissions,
                Permission::ApproveSubmissions,
                Permission::ManageCatalogue,
                Permission::ManageUsers,
            ],
            Role::SuperAdmin->value => Permission::cases(),
        ];

        foreach ($matrix as $roleName => $permissions) {
            $role = RoleModel::findOrCreate($roleName, 'web');
            $role->syncPermissions(array_map(
                static fn (Permission $permission): string => $permission->value,
                $permissions,
            ));
        }
    }
}
