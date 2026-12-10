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
        Schema::create('gold_certificates', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('gold_asset_id')->nullable()->constrained('gold_assets')->nullOnDelete();
            $table->string('title');
            $table->string('issuer')->nullable();
            $table->string('serial_number', 100);
            $table->decimal('weight', 10, 4)->nullable();
            $table->text('notes')->nullable();
            $table->string('file_path');
            $table->string('file_type', 20);
            $table->string('original_filename');
            $table->timestamps();

            $table->index(['user_id', 'gold_asset_id']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('gold_certificates');
    }
};
