<?php

use App\Models\GoldAsset;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('gold_assets', function (Blueprint $table): void {
            $table->string('category', 100)->change();
        });

        DB::table('gold_assets')
            ->whereNotIn('category', GoldAsset::CATEGORIES)
            ->update(['category' => 'PT Aneka Tambang Tbk (ANTAM)']);
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        DB::table('gold_assets')
            ->whereNotIn('category', ['Logam Mulia', 'Perhiasan', 'Tabungan'])
            ->update(['category' => 'Logam Mulia']);

        Schema::table('gold_assets', function (Blueprint $table): void {
            $table->enum('category', ['Logam Mulia', 'Perhiasan', 'Tabungan'])->change();
        });
    }
};
