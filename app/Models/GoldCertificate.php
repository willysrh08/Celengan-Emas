<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Facades\Storage;

class GoldCertificate extends Model
{
    use HasFactory;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'gold_asset_id',
        'title',
        'issuer',
        'serial_number',
        'weight',
        'notes',
        'file_path',
        'file_type',
        'original_filename',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'weight' => 'float',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function goldAsset(): BelongsTo
    {
        return $this->belongsTo(GoldAsset::class);
    }

    /**
     * Publicly accessible URL for the stored certificate file.
     *
     * @return Attribute<?string, never>
     */
    protected function fileUrl(): Attribute
    {
        return Attribute::make(
            get: function (): ?string {
                if (! is_string($this->file_path) || trim($this->file_path) === '') {
                    return null;
                }

                return Storage::disk('public')->url($this->file_path);
            },
        );
    }
}
