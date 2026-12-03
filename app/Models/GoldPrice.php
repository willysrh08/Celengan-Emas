<?php

namespace App\Models;

use Database\Factories\GoldPriceFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class GoldPrice extends Model
{
    /** @use HasFactory<GoldPriceFactory> */
    use HasFactory;

    /**
     * @var string
     */
    protected $table = 'gold_prices';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'price_date',
        'price_24k',
        'buyback_price',
        'change_percent',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'price_date' => 'date',
            'price_24k' => 'integer',
            'buyback_price' => 'integer',
            'change_percent' => 'float',
        ];
    }
}
