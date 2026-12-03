<?php

namespace App\Policies;

use App\Models\GoldAsset;
use App\Models\User;

class GoldAssetPolicy
{
    /**
     * Determine whether the user can view any models.
     */
    public function viewAny(User $user): bool
    {
        return true;
    }

    /**
     * Determine whether the user can view the model.
     */
    public function view(User $user, GoldAsset $goldAsset): bool
    {
        return $goldAsset->user_id === $user->id;
    }

    /**
     * Determine whether the user can create models.
     */
    public function create(User $user): bool
    {
        return true;
    }

    /**
     * Determine whether the user can update the model.
     */
    public function update(User $user, GoldAsset $goldAsset): bool
    {
        return $goldAsset->user_id === $user->id;
    }

    /**
     * Determine whether the user can delete the model.
     */
    public function delete(User $user, GoldAsset $goldAsset): bool
    {
        return $goldAsset->user_id === $user->id;
    }

    /**
     * Determine whether the user can restore the model.
     */
    public function restore(User $user, GoldAsset $goldAsset): bool
    {
        return false;
    }

    /**
     * Determine whether the user can permanently delete the model.
     */
    public function forceDelete(User $user, GoldAsset $goldAsset): bool
    {
        return false;
    }
}
