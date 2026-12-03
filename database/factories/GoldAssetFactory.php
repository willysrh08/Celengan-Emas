<?php

namespace Database\Factories;

use App\Models\GoldAsset;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<GoldAsset>
 */
class GoldAssetFactory extends Factory
{
    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        $weight = fake()->randomFloat(2, 1, 50);

        return [
            'user_id' => User::factory(),
            'name' => fake()->randomElement(['Antam CertiCard 10g', 'Batangan UBS Gold 5g', 'Gelang Figaro 15g', 'Tabungan Emas']),
            'category' => fake()->randomElement(['Logam Mulia', 'Perhiasan', 'Tabungan']),
            'weight' => $weight,
            'pieces' => fake()->numberBetween(1, 5),
            'purchase_price' => round($weight * 1300000, 2),
            'purchase_date' => fake()->date(),
            'location' => fake()->randomElement(['Brankas Toko', 'Simpan Mandiri', 'Digital']),
            'serial' => strtoupper(fake()->bothify('SN-###??##')),
        ];
    }
}
