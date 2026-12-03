<?php

namespace Tests\Feature;

use App\Models\GoldTransaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class TransactionApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_transactions_endpoint_requires_authentication(): void
    {
        $this->getJson('/api/transactions')->assertUnauthorized();
    }

    public function test_index_returns_user_transactions_with_summary_and_type_filter(): void
    {
        $user = User::factory()->create();
        $otherUser = User::factory()->create();

        GoldTransaction::factory()->create([
            'user_id' => $user->id,
            'title' => 'Beli Antam 5g',
            'type' => 'Pembelian',
            'weight' => 5.0,
            'amount' => 6600000,
            'transaction_date' => '2026-11-20',
        ]);
        GoldTransaction::factory()->create([
            'user_id' => $user->id,
            'title' => 'Jual Antam 1g',
            'type' => 'Penjualan',
            'weight' => 1.0,
            'amount' => 1270000,
            'transaction_date' => '2026-11-25',
        ]);
        GoldTransaction::factory()->create([
            'user_id' => $otherUser->id,
            'title' => 'Transaksi Orang Lain',
            'type' => 'Pembelian',
            'amount' => 9999999,
        ]);

        $allResponse = $this->actingAs($user)->getJson('/api/transactions');

        $allResponse->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.total_purchase', 6600000)
            ->assertJsonPath('data.total_sale', 1270000)
            ->assertJsonCount(2, 'data.transactions')
            ->assertJsonPath('data.transactions.0.title', 'Jual Antam 1g');

        $filteredResponse = $this->actingAs($user)->getJson('/api/transactions?type=Pembelian');

        $filteredResponse->assertOk()
            ->assertJsonPath('data.total_purchase', 6600000)
            ->assertJsonPath('data.total_sale', 1270000)
            ->assertJsonCount(1, 'data.transactions')
            ->assertJsonPath('data.transactions.0.title', 'Beli Antam 5g');
    }
}
