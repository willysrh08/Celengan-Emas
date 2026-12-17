<?php

namespace Database\Seeders;

use App\Services\GoldPriceService;
use Illuminate\Database\Seeder;

class GoldPriceHistorySeeder extends Seeder
{
    /**
     * Seed realistic 5-year gold price history idempotently.
     */
    public function run(GoldPriceService $goldPriceService): void
    {
        $goldPriceService->seedFiveYearHistory();
    }
}
