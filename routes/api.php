<?php

use App\Http\Controllers\AuthController;
use App\Http\Controllers\GoldAssetController;
use App\Http\Controllers\GoldCertificateController;
use App\Http\Controllers\GoldPriceController;
use App\Http\Controllers\NotificationController;
use App\Http\Controllers\TransactionController;
use Illuminate\Support\Facades\Route;

Route::post('/register', [AuthController::class, 'register'])->middleware('throttle:6,1');
Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:6,1');
Route::post('/send-otp', [AuthController::class, 'sendOtp'])->middleware('throttle:10,1');
Route::post('/verify-otp', [AuthController::class, 'verifyOtp'])->middleware('throttle:10,1');
Route::post('/forgot-pin/send-otp', [AuthController::class, 'sendForgotPinOtp'])->middleware('throttle:5,1');
Route::post('/forgot-pin/verify-otp', [AuthController::class, 'verifyForgotPinOtp'])->middleware('throttle:10,1');
Route::post('/forgot-pin/reset', [AuthController::class, 'resetPin'])->middleware('throttle:5,1');
Route::get('/gold-prices', [GoldPriceController::class, 'index']);
Route::get('/gold-prices/history', [GoldPriceController::class, 'history']);

Route::middleware('auth:sanctum')->group(function (): void {
    Route::get('/user', [AuthController::class, 'user']);
    Route::post('/user/profile', [AuthController::class, 'updateProfile']);
    Route::put('/user/profile', [AuthController::class, 'updateProfile']);
    Route::put('/user/target', [AuthController::class, 'updateTarget']);
    Route::put('/user/change-pin', [AuthController::class, 'changePin'])->middleware('throttle:5,1');
    Route::put('/user/notification-preference', [AuthController::class, 'updateNotificationPreference']);
    Route::post('/user/avatar', [AuthController::class, 'uploadAvatar']);
    Route::delete('/user/avatar', [AuthController::class, 'deleteAvatar']);
    Route::post('/user/delete', [AuthController::class, 'deleteAccount'])->middleware('throttle:5,1');
    Route::delete('/user', [AuthController::class, 'deleteAccount'])->middleware('throttle:5,1');
    Route::post('/logout', [AuthController::class, 'logout']);

    Route::get('/notifications', [NotificationController::class, 'index']);
    Route::patch('/notifications/read-all', [NotificationController::class, 'markAllRead']);
    Route::patch('/notifications/{notification}/read', [NotificationController::class, 'markRead']);
    Route::delete('/notifications/{notification}', [NotificationController::class, 'destroy']);
    Route::delete('/notifications', [NotificationController::class, 'destroyAll']);

    Route::apiResource('gold-assets', GoldAssetController::class)
        ->only(['index', 'store', 'update', 'destroy']);
    Route::get('/transactions', [TransactionController::class, 'index']);

    Route::get('/certificates', [GoldCertificateController::class, 'index']);
    Route::post('/certificates', [GoldCertificateController::class, 'store']);
    Route::match(['post', 'put', 'patch'], '/certificates/{certificate}', [GoldCertificateController::class, 'update']);
    Route::delete('/certificates/{certificate}', [GoldCertificateController::class, 'destroy']);
});
