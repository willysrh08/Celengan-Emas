<?php

namespace App\Models;

use Database\Factories\GoldAssetFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class GoldAsset extends Model
{
    /** @use HasFactory<GoldAssetFactory> */
    use HasFactory;

    /**
     * Supported gold bullion brand categories.
     *
     * @var list<string>
     */
    public const CATEGORIES = [
        'PT Aneka Tambang Tbk (ANTAM)',
        'Galeri 24',
        'UBS Gold',
        'King Halim & MiniGold',
        'Lotus Archi',
    ];

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'name',
        'category',
        'weight',
        'pieces',
        'purchase_price',
        'purchase_date',
        'location',
        'serial',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'weight' => 'float',
            'pieces' => 'integer',
            'purchase_price' => 'float',
            'purchase_date' => 'date',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function transactions(): HasMany
    {
        return $this->hasMany(GoldTransaction::class);
    }

    public function certificate(): HasOne
    {
        return $this->hasOne(GoldCertificate::class);
    }
}
