<?php

namespace App\Services;

use App\Models\GoldPrice;
use App\Models\User;
use App\Models\UserNotification;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class GoldPriceService
{
    public const CACHE_KEY = 'latest_gold_price';

    public const FAILURE_BACKOFF_CACHE_KEY = 'latest_gold_price_backoff';

    public const SYNC_LOCK_KEY = 'latest_gold_price_sync_lock';

    public const TROY_OUNCE_IN_GRAMS = 31.1034768;

    public const DEFAULT_PRICE_24K = 1320000;

    public const DEFAULT_BUYBACK_SPREAD = 50000;

    public const DEFAULT_CHANGE_PERCENT = 0.8;

    private const RANGE_DAYS = [
        '1M' => 7,
        '1B' => 30,
        '3B' => 90,
        '6B' => 180,
        '1T' => 365,
    ];

    private const HISTORY_RANGE_MONTHS = [
        '1m' => 1,
        '6m' => 6,
        '1y' => 12,
        '3y' => 36,
        '5y' => 60,
    ];

    /**
     * Return the latest 24K gold price row, syncing from MetalpriceAPI when
     * the cache expires and falling back to stored database records on failure.
     */
    public function latest(): GoldPrice
    {
        if ($this->shouldSyncFromExternalApi()) {
            $lock = Cache::lock(self::SYNC_LOCK_KEY, 15);

            if ($lock->get()) {
                try {
                    if ($this->shouldSyncFromExternalApi()) {
                        $synced = $this->fetchAndStoreFromMetalpriceApi();

                        if ($synced !== null) {
                            Cache::put(
                                self::CACHE_KEY,
                                $synced->price_24k,
                                max(60, (int) config('services.metalprice.cache_ttl', 10800)),
                            );

                            return $synced;
                        }
                    }
                } finally {
                    $lock->release();
                }
            }
        }

        $latest = GoldPrice::query()->orderByDesc('price_date')->first();

        if ($latest !== null) {
            return $latest;
        }

        $this->seedDefaultHistory();

        return GoldPrice::query()->orderByDesc('price_date')->firstOrFail();
    }

    /**
     * @return array{
     *   range: string,
     *   price_per_gram_24k: int,
     *   buyback_price: int,
     *   change_percent: float,
     *   updated_at: string,
     *   karat_prices: list<array{karat: int, purity_percent: float, price_per_gram: int}>,
     *   history: list<array{date: string, price: int}>
     * }
     */
    public function marketSummary(string $range = '1B'): array
    {
        $normalizedRange = array_key_exists($range, self::RANGE_DAYS) ? $range : '1B';
        $days = self::RANGE_DAYS[$normalizedRange];

        $latest = $this->latest();

        /** @var Collection<int, GoldPrice> $points */
        $points = GoldPrice::query()
            ->orderByDesc('price_date')
            ->limit($days)
            ->get()
            ->sortBy('price_date')
            ->values();

        $price24k = $latest->price_24k;

        $karatPrices = array_map(
            static fn (int $karat): array => [
                'karat' => $karat,
                'purity_percent' => round($karat / 24 * 100, 1),
                'price_per_gram' => (int) round($price24k * $karat / 24),
            ],
            [24, 22, 18, 16],
        );

        return [
            'range' => $normalizedRange,
            'price_per_gram_24k' => $price24k,
            'buyback_price' => $latest->buyback_price,
            'change_percent' => $latest->change_percent,
            'updated_at' => ($latest->updated_at ?? $latest->price_date)->toIso8601String(),
            'karat_prices' => $karatPrices,
            'history' => $points->map(static fn (GoldPrice $point): array => [
                'date' => $point->price_date->toDateString(),
                'price' => $point->price_24k,
            ])->all(),
        ];
    }

    /**
     * Return ordered gold price history and summary stats for 1m/6m/1y/3y/5y.
     *
     * @return array{
     *   range: string,
     *   current_price: int,
     *   min_price: int,
     *   max_price: int,
     *   change_amount: int,
     *   change_percent: float,
     *   history: list<array{date: string, price_per_gram: int}>
     * }
     */
    public function historyByRange(string $range = '1m'): array
    {
        $normalized = match (strtolower(trim($range))) {
            '1m', '1b' => '1m',
            '6m', '6b' => '6m',
            '1y', '1t' => '1y',
            '3y', '3t' => '3y',
            '5y', '5t' => '5y',
            default => '1m',
        };

        $months = self::HISTORY_RANGE_MONTHS[$normalized];
        $startDate = CarbonImmutable::today()->subMonths($months)->toDateString();

        $oldest = GoldPrice::query()->orderBy('price_date')->first();
        if ($oldest === null || $oldest->price_date->toDateString() > $startDate) {
            $this->seedFiveYearHistory();
        }

        $latest = $this->latest();

        /** @var Collection<int, GoldPrice> $points */
        $points = GoldPrice::query()
            ->whereDate('price_date', '>=', $startDate)
            ->orderBy('price_date')
            ->get();

        if ($points->isEmpty()) {
            $points = collect([$latest]);
        }

        $firstPrice = (int) $points->first()->price_24k;
        $lastPrice = (int) $points->last()->price_24k;
        $minPrice = (int) $points->min('price_24k');
        $maxPrice = (int) $points->max('price_24k');
        $changeAmount = $lastPrice - $firstPrice;
        $changePercent = $firstPrice > 0
            ? round(($changeAmount / $firstPrice) * 100, 2)
            : 0.0;

        return [
            'range' => $normalized,
            'current_price' => $latest->price_24k,
            'min_price' => $minPrice,
            'max_price' => $maxPrice,
            'change_amount' => $changeAmount,
            'change_percent' => $changePercent,
            'history' => $points->map(static fn (GoldPrice $point): array => [
                'date' => $point->price_date->toDateString(),
                'price_per_gram' => (int) $point->price_24k,
            ])->all(),
        ];
    }

    /**
     * Seed 5 years of realistic gold price history idempotently (skipping existing dates).
     */
    public function seedFiveYearHistory(): void
    {
        $today = CarbonImmutable::today();
        $now = now();
        $start = $today->subYears(5);
        $totalDays = (int) $start->diffInDays($today);
        $startPrice = (int) round(self::DEFAULT_PRICE_24K * 0.62);
        $rows = [];
        $prevPrice = $startPrice;

        // Weekly points for years 2..5, daily points for the most recent 365 days.
        for ($day = 0; $day <= $totalDays; $day++) {
            $isRecentYear = ($totalDays - $day) <= 365;
            if (! $isRecentYear && $day % 7 !== 0) {
                continue;
            }

            $progress = $totalDays > 0 ? $day / $totalDays : 1.0;
            $wave = sin($day * 0.04) * 14000.0 + cos($day * 0.13) * 6500.0;
            $price = $day === $totalDays
                ? self::DEFAULT_PRICE_24K
                : (int) round($startPrice + (self::DEFAULT_PRICE_24K - $startPrice) * $progress + $wave);
            $price = max(100000, $price);

            $changePercent = $prevPrice > 0
                ? max(-999.99, min(999.99, round(($price - $prevPrice) / $prevPrice * 100, 2)))
                : 0.0;
            $prevPrice = $price;

            $rows[] = [
                'price_date' => $start->addDays($day)->toDateString(),
                'price_24k' => $price,
                'buyback_price' => max(0, $price - self::DEFAULT_BUYBACK_SPREAD),
                'change_percent' => $changePercent,
                'created_at' => $now,
                'updated_at' => $now,
            ];
        }

        foreach (array_chunk($rows, 200) as $chunk) {
            GoldPrice::query()->insertOrIgnore($chunk);
        }
    }

    /**
     * Seed 365 days of baseline gold price history ending today.
     */
    public function seedDefaultHistory(int $days = 365): void
    {
        $today = CarbonImmutable::today();
        $now = now();
        $startPrice = (int) round(self::DEFAULT_PRICE_24K * 0.88);
        $rows = [];

        for ($i = 0; $i < $days; $i++) {
            $progress = $days > 1 ? $i / ($days - 1) : 1.0;
            $wave = sin($i * 0.9) * 900.0 + sin($i * 0.23) * 1400.0;
            $price = $i === $days - 1
                ? self::DEFAULT_PRICE_24K
                : (int) round($startPrice + (self::DEFAULT_PRICE_24K - $startPrice) * $progress + $wave);
            $price = max(100000, $price);

            $prevPrice = $i > 0 ? $rows[$i - 1]['price_24k'] : $price;
            $changePercent = $i === $days - 1
                ? self::DEFAULT_CHANGE_PERCENT
                : ($prevPrice > 0 ? round(($price - $prevPrice) / $prevPrice * 100, 2) : 0.0);

            $rows[] = [
                'price_date' => $today->subDays($days - 1 - $i)->toDateString(),
                'price_24k' => $price,
                'buyback_price' => max(0, $price - self::DEFAULT_BUYBACK_SPREAD),
                'change_percent' => $changePercent,
                'created_at' => $now,
                'updated_at' => $now,
            ];
        }

        GoldPrice::query()->upsert(
            $rows,
            ['price_date'],
            ['price_24k', 'buyback_price', 'change_percent', 'updated_at'],
        );
    }

    private function shouldSyncFromExternalApi(): bool
    {
        $apiKey = config('services.metalprice.key');

        if (! is_string($apiKey) || trim($apiKey) === '') {
            return false;
        }

        if (Cache::has(self::CACHE_KEY) || Cache::has(self::FAILURE_BACKOFF_CACHE_KEY)) {
            return false;
        }

        return true;
    }

    private function fetchAndStoreFromMetalpriceApi(): ?GoldPrice
    {
        $endpoint = (string) config('services.metalprice.endpoint', 'https://api.metalpriceapi.com/v1/latest');
        $apiKey = (string) config('services.metalprice.key');
        $base = (string) config('services.metalprice.base', 'USD');
        $currencies = (string) config('services.metalprice.currencies', 'XAU,IDR');

        try {
            $response = Http::connectTimeout((int) config('services.metalprice.connect_timeout', 3))
                ->timeout((int) config('services.metalprice.timeout', 8))
                ->get($endpoint, [
                    'api_key' => $apiKey,
                    'base' => $base,
                    'currencies' => $currencies,
                ]);
        } catch (Throwable $exception) {
            Log::warning('Gagal terhubung ke MetalpriceAPI. Menggunakan fallback database.', [
                'error' => str_replace($apiKey, '[REDACTED]', $exception->getMessage()),
            ]);
            Cache::put(self::FAILURE_BACKOFF_CACHE_KEY, true, 300);

            return null;
        }

        if (! $response->successful()) {
            Log::warning('MetalpriceAPI mengembalikan status gagal. Menggunakan fallback database.', [
                'status' => $response->status(),
            ]);
            Cache::put(self::FAILURE_BACKOFF_CACHE_KEY, true, 300);

            return null;
        }

        $payload = $response->json();

        if (! is_array($payload) || ($payload['success'] ?? true) === false) {
            Log::warning('MetalpriceAPI mengembalikan payload tidak sukses. Menggunakan fallback database.');
            Cache::put(self::FAILURE_BACKOFF_CACHE_KEY, true, 300);

            return null;
        }

        $rates = $payload['rates'] ?? null;

        if (! is_array($rates) || ! isset($rates['XAU'], $rates['IDR'])) {
            Log::warning('Rates XAU/IDR tidak ditemukan pada respons MetalpriceAPI.');
            Cache::put(self::FAILURE_BACKOFF_CACHE_KEY, true, 300);

            return null;
        }

        $xauRate = (float) $rates['XAU'];
        $usdToIdr = (float) $rates['IDR'];

        if ($xauRate <= 0 || $usdToIdr <= 0) {
            Log::warning('Nilai rate XAU/IDR dari MetalpriceAPI tidak valid.');
            Cache::put(self::FAILURE_BACKOFF_CACHE_KEY, true, 300);

            return null;
        }

        $priceGoldUsdPerOunce = 1 / $xauRate;
        $pricePerGramIDR = (int) round(($priceGoldUsdPerOunce * $usdToIdr) / self::TROY_OUNCE_IN_GRAMS);

        $today = CarbonImmutable::today()->toDateString();
        $existingToday = GoldPrice::query()
            ->whereDate('price_date', $today)
            ->first();
        $previous = GoldPrice::query()
            ->whereDate('price_date', '<', $today)
            ->orderByDesc('price_date')
            ->first();

        $referencePrice = $existingToday?->price_24k ?? $previous?->price_24k;

        $changePercent = 0.0;
        if ($previous !== null && $previous->price_24k > 0) {
            $rawChange = (($pricePerGramIDR - $previous->price_24k) / $previous->price_24k) * 100;
            $changePercent = max(-999.99, min(999.99, round($rawChange, 2)));
        }

        $attributes = [
            'price_24k' => $pricePerGramIDR,
            'buyback_price' => max(0, $pricePerGramIDR - self::DEFAULT_BUYBACK_SPREAD),
            'change_percent' => $changePercent,
        ];

        if ($existingToday !== null) {
            $existingToday->update($attributes);
            $goldPrice = $existingToday->fresh();
        } else {
            $goldPrice = GoldPrice::query()->create([
                'price_date' => $today,
                ...$attributes,
            ]);
        }

        if ($referencePrice !== null && $referencePrice !== $pricePerGramIDR) {
            $this->notifyPriceChange($goldPrice, $pricePerGramIDR - $referencePrice);
        }

        return $goldPrice;
    }

    private function notifyPriceChange(GoldPrice $goldPrice, int $diff): void
    {
        $formattedDiff = number_format(abs($diff), 0, ',', '.');
        $formattedPrice = number_format($goldPrice->price_24k, 0, ',', '.');
        $formattedBuyback = number_format($goldPrice->buyback_price, 0, ',', '.');

        $title = $diff > 0
            ? "Harga Emas Naik +Rp {$formattedDiff}/gr"
            : "Harga Emas Turun -Rp {$formattedDiff}/gr";

        $body = "Harga emas 24K terbaru kini Rp {$formattedPrice}/gr (Buyback Rp {$formattedBuyback}/gr).";

        User::query()
            ->where('price_alert_enabled', true)
            ->select('id')
            ->chunkById(200, function (Collection $users) use ($goldPrice, $title, $body): void {
                $userIds = $users->pluck('id')->all();
                $alreadyNotifiedIds = UserNotification::query()
                    ->whereIn('user_id', $userIds)
                    ->where('gold_price_id', $goldPrice->id)
                    ->where('title', $title)
                    ->pluck('user_id')
                    ->all();

                $now = now();
                $rows = [];

                foreach ($userIds as $userId) {
                    if (in_array($userId, $alreadyNotifiedIds, true)) {
                        continue;
                    }
                    $rows[] = [
                        'user_id' => $userId,
                        'gold_price_id' => $goldPrice->id,
                        'title' => $title,
                        'body' => $body,
                        'type' => 'price_alert',
                        'is_read' => false,
                        'created_at' => $now,
                        'updated_at' => $now,
                    ];
                }

                if ($rows !== []) {
                    UserNotification::query()->insert($rows);
                }
            });
    }
}
