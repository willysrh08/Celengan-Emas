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
}
