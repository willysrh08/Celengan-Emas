<?php

namespace Database\Factories;

use App\Models\GoldPrice;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<GoldPrice>
 */
class GoldPriceFactory extends Factory
{
    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        $price = fake()->numberBetween(1250000, 1380000);

        return [
            'price_date' => fake()->unique()->date(),
            'price_24k' => $price,
            'buyback_price' => max(0, $price - 50000),
            'change_percent' => fake()->randomFloat(2, -1.5, 2.0),
        ];
    }
}
