<?php

namespace App\Models;

use Database\Factories\GoldTransactionFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class GoldTransaction extends Model
{
    /** @use HasFactory<GoldTransactionFactory> */
    use HasFactory;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'gold_asset_id',
        'title',
        'type',
        'weight',
        'amount',
        'transaction_date',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'weight' => 'float',
            'amount' => 'float',
            'transaction_date' => 'date',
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
}
