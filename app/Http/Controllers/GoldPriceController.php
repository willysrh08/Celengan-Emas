<?php

namespace App\Http\Controllers;

use App\Services\GoldPriceService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class GoldPriceController extends Controller
{
    /**
     * Display the current and historical market gold prices.
     */
    public function index(Request $request, GoldPriceService $goldPriceService): JsonResponse
    {
        $range = $request->string('range', '1B')->toString();

        return response()->json([
            'success' => true,
            'message' => 'Data harga pasar emas berhasil dimuat.',
            'data' => $goldPriceService->marketSummary($range),
        ]);
    }

    /**
     * Display ordered historical gold prices for 1m, 6m, 1y, 3y, or 5y.
     */
    public function history(Request $request, GoldPriceService $goldPriceService): JsonResponse
    {
        $range = $request->string('range', '1m')->toString();

        return response()->json([
            'success' => true,
            'message' => 'Riwayat harga emas berhasil dimuat.',
            'data' => $goldPriceService->historyByRange($range),
        ]);
    }
}
