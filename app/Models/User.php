<?php

namespace App\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\HasApiTokens; // 1. Tambahkan import Sanctum

#[Fillable(['name', 'email', 'phone', 'avatar_url', 'target_grams', 'price_alert_enabled', 'password'])]
#[Hidden(['password', 'remember_token'])]
class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable; // 2. Tambahkan HasApiTokens di sini

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'target_grams' => 'float',
            'price_alert_enabled' => 'boolean',
        ];
    }

    /**
     * Relasi ke tabel gold_assets (Portofolio Emas)
     */
    public function goldAssets(): HasMany
    {
        return $this->hasMany(GoldAsset::class);
    }

    /**
     * Relasi ke tabel gold_transactions (Riwayat Transaksi Emas)
     */
    public function goldTransactions(): HasMany
    {
        return $this->hasMany(GoldTransaction::class);
    }

    /**
     * Relasi ke tabel gold_certificates (Sertifikat Emas)
     */
    public function goldCertificates(): HasMany
    {
        return $this->hasMany(GoldCertificate::class);
    }

    /**
     * Relasi ke tabel user_notifications (Notifikasi Pengguna)
     */
    public function notifications(): HasMany
    {
        return $this->hasMany(UserNotification::class);
    }

    /**
     * Resolve the public URL for the user's avatar if set.
     */
    public function avatarPublicUrl(): ?string
    {
        if (! is_string($this->avatar_url) || trim($this->avatar_url) === '') {
            return null;
        }

        if (str_starts_with($this->avatar_url, 'http://') || str_starts_with($this->avatar_url, 'https://')) {
            return $this->avatar_url;
        }

        return Storage::disk('public')->url($this->avatar_url);
    }
}
