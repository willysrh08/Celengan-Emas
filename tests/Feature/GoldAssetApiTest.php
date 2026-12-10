<?php

namespace Tests\Feature;

use App\Models\GoldAsset;
use App\Models\GoldPrice;
use App\Models\GoldTransaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class GoldAssetApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_gold_assets_endpoints_require_authentication(): void
    {
        $asset = GoldAsset::factory()->create();

        $this->getJson('/api/gold-assets')->assertUnauthorized();
        $this->postJson('/api/gold-assets', [])->assertUnauthorized();
        $this->putJson("/api/gold-assets/{$asset->id}", [])->assertUnauthorized();
        $this->deleteJson("/api/gold-assets/{$asset->id}")->assertUnauthorized();
    }

    public function test_index_returns_authenticated_user_portfolio_and_composition(): void
    {
        GoldPrice::factory()->create([
            'price_date' => now()->toDateString(),
            'price_24k' => 1320000,
            'buyback_price' => 1270000,
            'change_percent' => 0.8,
        ]);

        $user = User::factory()->create();
        $otherUser = User::factory()->create();

        GoldAsset::factory()->create([
            'user_id' => $user->id,
            'name' => 'Antam 10g',
            'category' => 'PT Aneka Tambang Tbk (ANTAM)',
            'weight' => 10.0,
            'pieces' => 1,
            'purchase_price' => 13000000,
        ]);
        GoldAsset::factory()->create([
            'user_id' => $user->id,
            'name' => 'UBS Gold 10g',
            'category' => 'UBS Gold',
            'weight' => 10.0,
            'pieces' => 1,
            'purchase_price' => 12000000,
        ]);
        GoldAsset::factory()->create([
            'user_id' => $otherUser->id,
            'name' => 'Aset User Lain',
            'weight' => 50.0,
        ]);

        $response = $this->actingAs($user)->getJson('/api/gold-assets');

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.gold_price_per_gram', 1320000)
            ->assertJsonPath('data.total_weight', 20)
            ->assertJsonPath('data.total_purchase_price', 25000000)
            ->assertJsonPath('data.total_estimated_value', 26400000)
            ->assertJsonPath('data.estimated_profit', 1400000)
            ->assertJsonCount(2, 'data.assets');

        $this->assertSame(50.0, (float) $response->json('data.composition.PT Aneka Tambang Tbk (ANTAM).percentage'));
        $this->assertSame(0.0, (float) $response->json('data.composition.Galeri 24.percentage'));
        $this->assertSame(50.0, (float) $response->json('data.composition.UBS Gold.percentage'));
        $this->assertSame(0.0, (float) $response->json('data.composition.King Halim & MiniGold.percentage'));
        $this->assertSame(0.0, (float) $response->json('data.composition.Lotus Archi.percentage'));
    }

    public function test_store_creates_gold_asset_and_records_purchase_transaction(): void
    {
        $user = User::factory()->create();

        $response = $this->actingAs($user)->postJson('/api/gold-assets', [
            'name' => 'Antam CertiCard 50g',
            'category' => 'PT Aneka Tambang Tbk (ANTAM)',
            'weight' => 50,
            'pieces' => 2,
            'purchase_price' => 66000000,
            'purchase_date' => '2026-01-12',
            'location' => 'Brankas Toko',
            'serial' => 'LM-ANT-0012345',
        ]);

        $response->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.asset.name', 'Antam CertiCard 50g')
            ->assertJsonPath('data.asset.pieces', 2)
            ->assertJsonPath('data.asset.serial', 'LM-ANT-0012345');

        $assetId = $response->json('data.asset.id');

        $this->assertDatabaseHas('gold_assets', [
            'id' => $assetId,
            'user_id' => $user->id,
            'name' => 'Antam CertiCard 50g',
            'category' => 'PT Aneka Tambang Tbk (ANTAM)',
            'pieces' => 2,
        ]);

        $this->assertDatabaseHas('gold_transactions', [
            'user_id' => $user->id,
            'gold_asset_id' => $assetId,
            'title' => 'Antam CertiCard 50g',
            'type' => 'Pembelian',
            'weight' => 50,
            'amount' => 66000000,
        ]);
    }

    public function test_store_returns_422_for_invalid_payload(): void
    {
        $user = User::factory()->create();

        $response = $this->actingAs($user)->postJson('/api/gold-assets', [
            'name' => '',
            'category' => 'Invalid',
            'weight' => 0,
            'purchase_price' => -100,
        ]);

        $response->assertUnprocessable()
            ->assertJsonPath('success', false)
            ->assertJsonValidationErrors(['name', 'category', 'weight', 'purchase_price']);
    }

    public function test_update_modifies_asset_and_records_delta_transaction_when_weight_changes(): void
    {
        GoldPrice::factory()->create([
            'price_date' => now()->toDateString(),
            'price_24k' => 1320000,
            'buyback_price' => 1270000,
            'change_percent' => 0.8,
        ]);

        $user = User::factory()->create();
        $asset = GoldAsset::factory()->create([
            'user_id' => $user->id,
            'name' => 'Galeri 24 10g',
            'category' => 'Galeri 24',
            'weight' => 10.0,
            'pieces' => 1,
            'purchase_price' => 13000000,
        ]);

        $increaseResponse = $this->actingAs($user)->putJson("/api/gold-assets/{$asset->id}", [
            'name' => 'Galeri 24 10g',
            'category' => 'Galeri 24',
            'weight' => 15.0,
            'pieces' => 1,
            'purchase_price' => 19600000,
            'purchase_date' => '2026-05-01',
            'location' => 'Brankas Toko',
            'serial' => '-',
        ]);

        $increaseResponse->assertOk()
            ->assertJsonPath('data.asset.weight', 15);

        $this->assertDatabaseHas('gold_transactions', [
            'user_id' => $user->id,
            'gold_asset_id' => $asset->id,
            'type' => 'Pembelian',
            'weight' => 5,
            'amount' => 6600000,
        ]);

        $decreaseResponse = $this->actingAs($user)->putJson("/api/gold-assets/{$asset->id}", [
            'name' => 'Galeri 24 10g',
            'category' => 'Galeri 24',
            'weight' => 12.0,
            'pieces' => 1,
            'purchase_price' => 15600000,
        ]);

        $decreaseResponse->assertOk()
            ->assertJsonPath('data.asset.weight', 12);

        $this->assertDatabaseHas('gold_transactions', [
            'user_id' => $user->id,
            'gold_asset_id' => $asset->id,
            'type' => 'Penjualan',
            'weight' => 3,
            'amount' => 3810000,
        ]);
    }

    public function test_destroy_deletes_asset_and_records_sale_transaction(): void
    {
        GoldPrice::factory()->create([
            'price_date' => now()->toDateString(),
            'price_24k' => 1320000,
            'buyback_price' => 1270000,
            'change_percent' => 0.8,
        ]);

        $user = User::factory()->create();
        $asset = GoldAsset::factory()->create([
            'user_id' => $user->id,
            'name' => 'Antam 5g',
            'weight' => 5.0,
            'purchase_price' => 6500000,
        ]);

        $response = $this->actingAs($user)->deleteJson("/api/gold-assets/{$asset->id}");

        $response->assertOk()
            ->assertJsonPath('success', true);

        $this->assertDatabaseMissing('gold_assets', ['id' => $asset->id]);
        $this->assertSame(1, GoldTransaction::query()->where('user_id', $user->id)->where('type', 'Penjualan')->count());
        $this->assertDatabaseHas('gold_transactions', [
            'user_id' => $user->id,
            'title' => 'Jual Antam 5g',
            'type' => 'Penjualan',
            'weight' => 5,
            'amount' => 6350000,
        ]);
    }

    public function test_user_cannot_update_or_delete_another_users_gold_asset(): void
    {
        $owner = User::factory()->create();
        $otherUser = User::factory()->create();
        $asset = GoldAsset::factory()->create(['user_id' => $owner->id]);

        $this->actingAs($otherUser)
            ->putJson("/api/gold-assets/{$asset->id}", [
                'name' => 'Hack',
                'category' => 'PT Aneka Tambang Tbk (ANTAM)',
                'weight' => 1,
                'purchase_price' => 1000,
            ])
            ->assertForbidden();

        $this->actingAs($otherUser)
            ->deleteJson("/api/gold-assets/{$asset->id}")
            ->assertForbidden();

        $this->assertModelExists($asset);
    }

    public function test_store_rejects_removed_legacy_categories(): void
    {
        $user = User::factory()->create();

        foreach (['Logam Mulia', 'Emas Batangan', 'Perhiasan', 'Tabungan', 'Tabungan Emas'] as $legacyCategory) {
            $this->actingAs($user)->postJson('/api/gold-assets', [
                'name' => 'Aset Lama',
                'category' => $legacyCategory,
                'weight' => 5,
                'purchase_price' => 6500000,
            ])->assertUnprocessable()
                ->assertJsonValidationErrors('category');
        }
    }
}
