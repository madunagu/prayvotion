<?php

declare(strict_types=1);

namespace App\Enums;

enum Permission: string
{
    case UploadMedia = 'upload.media';
    case ManageOwnSubmissions = 'manage.own.submissions';
    case ReviewSubmissions = 'review.submissions';
    case ApproveSubmissions = 'approve.submissions';
    case ManageCatalogue = 'manage.catalogue';
    case ManageUsers = 'manage.users';
    case AssignRoles = 'assign.roles';
    case ManageSystem = 'manage.system';
}
