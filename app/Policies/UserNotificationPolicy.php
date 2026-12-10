<?php

namespace App\Policies;

use App\Models\User;
use App\Models\UserNotification;

class UserNotificationPolicy
{
    public function view(User $user, UserNotification $userNotification): bool
    {
        return $userNotification->user_id === $user->id;
    }

    public function update(User $user, UserNotification $userNotification): bool
    {
        return $userNotification->user_id === $user->id;
    }

    public function delete(User $user, UserNotification $userNotification): bool
    {
        return $userNotification->user_id === $user->id;
    }
}
