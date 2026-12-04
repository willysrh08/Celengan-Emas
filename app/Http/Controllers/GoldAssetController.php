<?php

namespace App\Http\Controllers;

use App\Http\Requests\StoreGoldAssetRequest;
use App\Http\Requests\UpdateGoldAssetRequest;
use App\Models\GoldAsset;
use App\Models\GoldTransaction;
use App\Models\User;
use App\Services\GoldPriceService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class GoldAssetController extends Controller
{
    /**
     * Display the authenticated user's gold portfolio and assets.
     */
    public function index(Request $request, GoldPriceService $goldPriceService): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $latestPrice = $goldPriceService->latest();

        $categoryTotals = $user->goldAssets()
            ->selectRaw('category, COALESCE(SUM(weight), 0) as total_weight, COALESCE(SUM(purchase_price), 0) as total_purchase_price')
            ->groupBy('category')
            ->get()
            ->keyBy('category');

        $totalWeight = round((float) $categoryTotals->sum('total_weight'), 2);
        $totalPurchasePrice = round((float) $categoryTotals->sum('total_purchase_price'), 2);
        $totalEstimatedValue = round($totalWeight * $latestPrice->price_24k, 0);
        $estimatedProfit = round($totalEstimatedValue - $totalPurchasePrice, 0);
        $profitPercent = $totalPurchasePrice > 0
            ? round(($estimatedProfit / $totalPurchasePrice) * 100, 1)
            : 0.0;

        $composition = [];
        foreach (['Logam Mulia', 'Perhiasan', 'Tabungan'] as $category) {
            $categoryWeight = round((float) ($categoryTotals->get($category)->total_weight ?? 0), 2);
            $composition[$category] = [
                'weight' => $categoryWeight,
                'percentage' => $totalWeight > 0 ? round(($categoryWeight / $totalWeight) * 100, 1) : 0.0,
            ];
        }

        $categoryFilter = $request->string('category')->trim()->toString();
        $searchFilter = $request->string('search')->trim()->toString();

        $filteredAssets = $user->goldAssets()
            ->when(
                $categoryFilter !== '' && $categoryFilter !== 'Semua',
                fn ($query) => $query->where('category', $categoryFilter),
            )
            ->when(
                $searchFilter !== '',
                function ($query) use ($searchFilter): void {
                    $escaped = addcslashes(mb_strtolower($searchFilter), '\\%_');
                    $query->whereRaw('LOWER(name) LIKE ?', ['%'.$escaped.'%']);
                },
            )
            ->latest('id')
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Data aset emas berhasil dimuat.',
            'data' => [
                'gold_price_per_gram' => $latestPrice->price_24k,
                'price_change_percent' => $latestPrice->change_percent,
                'total_weight' => $totalWeight,
                'total_purchase_price' => $totalPurchasePrice,
                'total_estimated_value' => $totalEstimatedValue,
                'estimated_profit' => $estimatedProfit,
                'profit_percent' => $profitPercent,
                'composition' => $composition,
                'assets' => $filteredAssets->map(
                    fn (GoldAsset $asset): array => $this->assetPayload($asset),
                )->all(),
            ],
        ]);
    }

    /**
     * Store a newly created gold asset and record its purchase transaction.
     */
    public function store(StoreGoldAssetRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $validated = $request->validated();

        $asset = DB::transaction(function () use ($user, $validated): GoldAsset {
            $asset = $user->goldAssets()->create([
                'name' => $validated['name'],
                'category' => $validated['category'],
                'weight' => $validated['weight'],
                'pieces' => $validated['pieces'] ?? 1,
                'purchase_price' => $validated['purchase_price'],
                'purchase_date' => $validated['purchase_date'] ?? now()->toDateString(),
                'location' => $validated['location'] ?? null,
                'serial' => $validated['serial'] ?? null,
            ]);

            GoldTransaction::create([
                'user_id' => $user->id,
                'gold_asset_id' => $asset->id,
                'title' => $asset->name,
                'type' => 'Pembelian',
                'weight' => $asset->weight,
                'amount' => $asset->purchase_price,
                'transaction_date' => $asset->purchase_date ?? now()->toDateString(),
            ]);

            return $asset;
        });

        return response()->json([
            'success' => true,
            'message' => 'Aset emas berhasil dicatat.',
            'data' => [
                'asset' => $this->assetPayload($asset),
            ],
        ], 201);
    }

    /**
     * Update an existing gold asset and record a delta transaction if weight changed.
     */
    public function update(
        UpdateGoldAssetRequest $request,
        GoldAsset $goldAsset,
        GoldPriceService $goldPriceService,
    ): JsonResponse {
        Gate::authorize('update', $goldAsset);

        $validated = $request->validated();
        $latestPrice = $goldPriceService->latest();

        $updatedAsset = DB::transaction(function () use ($goldAsset, $validated, $latestPrice): GoldAsset {
            $oldWeight = (float) $goldAsset->weight;
            $oldPurchasePrice = (float) $goldAsset->purchase_price;

            $goldAsset->update([
                'name' => $validated['name'],
                'category' => $validated['category'],
                'weight' => $validated['weight'],
                'pieces' => $validated['pieces'] ?? $goldAsset->pieces ?? 1,
                'purchase_price' => $validated['purchase_price'],
                'purchase_date' => $validated['purchase_date'] ?? $goldAsset->purchase_date?->toDateString(),
                'location' => $validated['location'] ?? null,
                'serial' => $validated['serial'] ?? null,
            ]);

            $weightDelta = round((float) $goldAsset->weight - $oldWeight, 2);

            if ($weightDelta > 0) {
                $priceDelta = (float) $goldAsset->purchase_price - $oldPurchasePrice;
                $amount = $priceDelta > 0
                    ? round($priceDelta, 2)
                    : round($weightDelta * $latestPrice->price_24k, 0);

                GoldTransaction::create([
                    'user_id' => $goldAsset->user_id,
                    'gold_asset_id' => $goldAsset->id,
                    'title' => 'Tambah '.$goldAsset->name,
                    'type' => 'Pembelian',
                    'weight' => $weightDelta,
                    'amount' => $amount,
                    'transaction_date' => now()->toDateString(),
                ]);
            } elseif ($weightDelta < 0) {
                $soldWeight = abs($weightDelta);
                GoldTransaction::create([
                    'user_id' => $goldAsset->user_id,
                    'gold_asset_id' => $goldAsset->id,
                    'title' => 'Jual '.$goldAsset->name,
                    'type' => 'Penjualan',
                    'weight' => $soldWeight,
                    'amount' => round($soldWeight * $latestPrice->buyback_price, 0),
                    'transaction_date' => now()->toDateString(),
                ]);
            }

            return $goldAsset->fresh();
        });

        return response()->json([
            'success' => true,
            'message' => 'Aset emas berhasil diperbarui.',
            'data' => [
                'asset' => $this->assetPayload($updatedAsset),
            ],
        ]);
    }

    /**
     * Delete a gold asset and automatically record a sale transaction.
     */
    public function destroy(GoldAsset $goldAsset, GoldPriceService $goldPriceService): JsonResponse
    {
        Gate::authorize('delete', $goldAsset);

        $buybackPrice = $goldPriceService->latest()->buyback_price;

        DB::transaction(function () use ($goldAsset, $buybackPrice): void {
            GoldTransaction::create([
                'user_id' => $goldAsset->user_id,
                'gold_asset_id' => null,
                'title' => 'Jual '.$goldAsset->name,
                'type' => 'Penjualan',
                'weight' => $goldAsset->weight,
                'amount' => round((float) $goldAsset->weight * $buybackPrice, 0),
                'transaction_date' => now()->toDateString(),
            ]);

            $goldAsset->delete();
        });

        return response()->json([
            'success' => true,
            'message' => 'Aset emas berhasil dihapus.',
        ]);
    }

    /**
     * @return array{
     *   id: int,
     *   name: string,
     *   category: string,
     *   weight: float,
     *   pieces: int,
     *   purchase_price: float,
     *   purchase_date: ?string,
     *   location: ?string,
     *   serial: ?string
     * }
     */
    private function assetPayload(GoldAsset $asset): array
    {
        return [
            'id' => $asset->id,
            'name' => $asset->name,
            'category' => $asset->category,
            'weight' => (float) $asset->weight,
            'pieces' => (int) ($asset->pieces ?? 1),
            'purchase_price' => (float) $asset->purchase_price,
            'purchase_date' => $asset->purchase_date?->toDateString(),
            'location' => $asset->location,
            'serial' => $asset->serial,
        ];
    }
}
