<?php

namespace Tests\Feature;

use App\Models\GoldPrice;
use App\Services\GoldPriceService;
use Database\Seeders\GoldPriceHistorySeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request as HttpRequest;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class GoldPriceApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_index_auto_seeds_baseline_prices_and_returns_requested_range(): void
    {
        $response = $this->getJson('/api/gold-prices?range=1M');

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.range', '1M')
            ->assertJsonPath('data.price_per_gram_24k', 1320000)
            ->assertJsonPath('data.buyback_price', 1270000)
            ->assertJsonCount(4, 'data.karat_prices')
            ->assertJsonCount(7, 'data.history');
    }

    public function test_index_returns_stored_latest_price_and_calculated_karats(): void
    {
        GoldPrice::factory()->create([
            'price_date' => now()->subDay()->toDateString(),
            'price_24k' => 1350000,
            'buyback_price' => 1300000,
            'change_percent' => 0.4,
        ]);
        GoldPrice::factory()->create([
            'price_date' => now()->toDateString(),
            'price_24k' => 1440000,
            'buyback_price' => 1380000,
            'change_percent' => 1.2,
        ]);

        $response = $this->getJson('/api/gold-prices?range=1B');

        $response->assertOk()
            ->assertJsonPath('data.price_per_gram_24k', 1440000)
            ->assertJsonPath('data.buyback_price', 1380000)
            ->assertJsonPath('data.change_percent', 1.2)
            ->assertJsonPath('data.karat_prices.0.karat', 24)
            ->assertJsonPath('data.karat_prices.0.price_per_gram', 1440000)
            ->assertJsonPath('data.karat_prices.2.karat', 18)
            ->assertJsonPath('data.karat_prices.2.price_per_gram', 1080000)
            ->assertJsonCount(2, 'data.history');
    }

    public function test_index_syncs_from_metalprice_api_converts_to_idr_per_gram_and_caches(): void
    {
        Cache::flush();
        config()->set('services.metalprice.key', 'test-metal-key');
        config()->set('services.metalprice.endpoint', 'https://api.metalpriceapi.com/v1/latest');

        $xauRate = 0.000375;
        $idrRate = 15800.0;
        $expectedPrice = (int) round(((1 / $xauRate) * $idrRate) / GoldPriceService::TROY_OUNCE_IN_GRAMS);

        GoldPrice::factory()->create([
            'price_date' => now()->subDay()->toDateString(),
            'price_24k' => 1340000,
            'buyback_price' => 1290000,
            'change_percent' => 0.0,
        ]);

        Http::preventStrayRequests();
        Http::fake([
            'api.metalpriceapi.com/*' => Http::response([
                'success' => true,
                'base' => 'USD',
                'rates' => [
                    'XAU' => $xauRate,
                    'IDR' => $idrRate,
                ],
            ]),
        ]);

        $firstResponse = $this->getJson('/api/gold-prices?range=1B');

        $expectedChange = round((($expectedPrice - 1340000) / 1340000) * 100, 2);

        $firstResponse->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.price_per_gram_24k', $expectedPrice)
            ->assertJsonPath('data.buyback_price', $expectedPrice - GoldPriceService::DEFAULT_BUYBACK_SPREAD)
            ->assertJsonPath('data.change_percent', $expectedChange);

        $storedToday = GoldPrice::query()->orderByDesc('price_date')->firstOrFail();
        $this->assertSame(now()->toDateString(), $storedToday->price_date->toDateString());
        $this->assertSame($expectedPrice, $storedToday->price_24k);

        // Second request must reuse cache without calling MetalpriceAPI again.
        $secondResponse = $this->getJson('/api/gold-prices?range=1M');

        $secondResponse->assertOk()
            ->assertJsonPath('data.price_per_gram_24k', $expectedPrice);

        Http::assertSentCount(1);
        Http::assertSent(function (HttpRequest $request): bool {
            return str_contains($request->url(), 'api.metalpriceapi.com/v1/latest')
                && $request['api_key'] === 'test-metal-key'
                && $request['base'] === 'USD'
                && $request['currencies'] === 'XAU,IDR';
        });
    }

    public function test_index_falls_back_to_database_when_metalprice_api_fails(): void
    {
        Cache::flush();
        config()->set('services.metalprice.key', 'test-metal-key');
        config()->set('services.metalprice.endpoint', 'https://api.metalpriceapi.com/v1/latest');

        GoldPrice::factory()->create([
            'price_date' => now()->toDateString(),
            'price_24k' => 1335000,
            'buyback_price' => 1285000,
            'change_percent' => 0.5,
        ]);

        Http::preventStrayRequests();
        Http::fake([
            'api.metalpriceapi.com/*' => Http::response(['success' => false, 'error' => 'quota exceeded'], 429),
        ]);

        $response = $this->getJson('/api/gold-prices?range=1B');

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.price_per_gram_24k', 1335000)
            ->assertJsonPath('data.buyback_price', 1285000);

        Http::assertSentCount(1);
    }

    public function test_index_falls_back_to_database_on_metalprice_connection_error(): void
    {
        Cache::flush();
        config()->set('services.metalprice.key', 'test-metal-key');
        config()->set('services.metalprice.endpoint', 'https://api.metalpriceapi.com/v1/latest');

        GoldPrice::factory()->create([
            'price_date' => now()->toDateString(),
            'price_24k' => 1320000,
            'buyback_price' => 1270000,
            'change_percent' => 0.8,
        ]);

        Http::preventStrayRequests();
        Http::fake([
            'api.metalpriceapi.com/*' => Http::failedConnection(),
        ]);

        $response = $this->getJson('/api/gold-prices?range=1B');

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.price_per_gram_24k', 1320000);
    }

    public function test_index_skips_external_sync_and_falls_back_to_database_when_sync_lock_is_held(): void
    {
        Cache::flush();
        config()->set('services.metalprice.key', 'test-metal-key');
        config()->set('services.metalprice.endpoint', 'https://api.metalpriceapi.com/v1/latest');

        GoldPrice::factory()->create([
            'price_date' => now()->toDateString(),
            'price_24k' => 1335000,
            'buyback_price' => 1285000,
            'change_percent' => 0.5,
        ]);

        Http::preventStrayRequests();
        Http::fake();

        $lock = Cache::lock(GoldPriceService::SYNC_LOCK_KEY, 15);
        $this->assertTrue($lock->get());

        try {
            $response = $this->getJson('/api/gold-prices?range=1B');

            $response->assertOk()
                ->assertJsonPath('success', true)
                ->assertJsonPath('data.price_per_gram_24k', 1335000);

            Http::assertNothingSent();
        } finally {
            $lock->release();
        }
    }

    public function test_history_endpoint_returns_ordered_points_and_stats_for_all_ranges(): void
    {
        Cache::flush();
        config()->set('services.metalprice.key', null);

        $this->seed(GoldPriceHistorySeeder::class);
        $countAfterFirstSeed = GoldPrice::count();
        $this->assertGreaterThan(400, $countAfterFirstSeed);

        // Seeding again must be idempotent.
        $this->seed(GoldPriceHistorySeeder::class);
        $this->assertSame($countAfterFirstSeed, GoldPrice::count());

        foreach (['1m', '6m', '1y', '3y', '5y'] as $range) {
            $response = $this->getJson("/api/gold-prices/history?range={$range}");

            $response->assertOk()
                ->assertJsonPath('success', true)
                ->assertJsonPath('data.range', $range)
                ->assertJsonStructure([
                    'data' => [
                        'range',
                        'current_price',
                        'min_price',
                        'max_price',
                        'change_amount',
                        'change_percent',
                        'history' => [
                            '*' => ['date', 'price_per_gram'],
                        ],
                    ],
                ]);

            $history = $response->json('data.history');
            $this->assertIsArray($history);
            $this->assertGreaterThan(2, count($history));
            $this->assertLessThanOrEqual($history[count($history) - 1]['date'], $history[count($history) - 1]['date']);
            $this->assertTrue($history[0]['date'] < $history[count($history) - 1]['date']);
        }
    }
}
