<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('gold_assets', function (Blueprint $table): void {
            $table->unsignedInteger('pieces')->default(1)->after('weight');
            $table->date('purchase_date')->nullable()->after('purchase_price');
            $table->string('serial', 100)->nullable()->after('location');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('gold_assets', function (Blueprint $table): void {
            $table->dropColumn(['pieces', 'purchase_date', 'serial']);
        });
    }
};
