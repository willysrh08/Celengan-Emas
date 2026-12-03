<?php

namespace Database\Seeders;

use App\Services\GoldPriceService;
use Illuminate\Database\Seeder;

class GoldPriceSeeder extends Seeder
{
    /**
     * Run the database seeds.
     */
    public function run(GoldPriceService $goldPriceService): void
    {
        $goldPriceService->seedDefaultHistory();
    }
}
