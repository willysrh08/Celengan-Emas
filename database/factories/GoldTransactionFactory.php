<?php

namespace Database\Factories;

use App\Models\GoldTransaction;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<GoldTransaction>
 */
class GoldTransactionFactory extends Factory
{
    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        $weight = fake()->randomFloat(2, 1, 25);

        return [
            'user_id' => User::factory(),
            'gold_asset_id' => null,
            'title' => fake()->randomElement(['Antam CertiCard 10g', 'Tabungan Emas', 'Jual Antam 5g']),
            'type' => fake()->randomElement(['Pembelian', 'Penjualan']),
            'weight' => $weight,
            'amount' => round($weight * 1320000, 2),
            'transaction_date' => fake()->date(),
        ];
    }
}
