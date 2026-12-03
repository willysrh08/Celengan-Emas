<?php

use App\Http\Controllers\AuthController;
use App\Http\Controllers\GoldAssetController;
use App\Http\Controllers\GoldPriceController;
use App\Http\Controllers\TransactionController;
use Illuminate\Support\Facades\Route;

Route::post('/register', [AuthController::class, 'register']);
Route::post('/login', [AuthController::class, 'login']);
Route::post('/send-otp', [AuthController::class, 'sendOtp'])->middleware('throttle:10,1');
Route::post('/verify-otp', [AuthController::class, 'verifyOtp'])->middleware('throttle:10,1');
Route::get('/gold-prices', [GoldPriceController::class, 'index']);

Route::middleware('auth:sanctum')->group(function (): void {
    Route::get('/user', [AuthController::class, 'user']);
    Route::post('/logout', [AuthController::class, 'logout']);

    Route::apiResource('gold-assets', GoldAssetController::class)
        ->only(['index', 'store', 'update', 'destroy']);
    Route::get('/transactions', [TransactionController::class, 'index']);
});
