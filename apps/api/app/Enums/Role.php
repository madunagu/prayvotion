<?php

declare(strict_types=1);

namespace App\Enums;

enum Role: string
{
    case User = 'user';
    case Admin = 'admin';
    case SuperAdmin = 'super_admin';

    /** Roles that may only be granted/revoked by a Super Admin. */
    public static function privileged(): array
    {
        return [self::Admin, self::SuperAdmin];
    }
}
