<?php

namespace App\Http\Controllers;

use App\Models\GoldTransaction;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TransactionController extends Controller
{
    /**
     * Display the authenticated user's gold transaction history and summary.
     */
    public function index(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        $typeTotals = $user->goldTransactions()
            ->selectRaw('type, COALESCE(SUM(amount), 0) as total_amount')
            ->groupBy('type')
            ->pluck('total_amount', 'type');

        $totalPurchase = round((float) ($typeTotals->get('Pembelian') ?? 0), 2);
        $totalSale = round((float) ($typeTotals->get('Penjualan') ?? 0), 2);

        $typeFilter = $request->string('type')->trim()->toString();
        $filteredTransactions = $user->goldTransactions()
            ->when(
                in_array($typeFilter, ['Pembelian', 'Penjualan'], true),
                fn ($query) => $query->where('type', $typeFilter),
            )
            ->orderByDesc('transaction_date')
            ->orderByDesc('id')
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Riwayat transaksi berhasil dimuat.',
            'data' => [
                'total_purchase' => $totalPurchase,
                'total_sale' => $totalSale,
                'transactions' => $filteredTransactions->map(static fn (GoldTransaction $transaction): array => [
                    'id' => $transaction->id,
                    'gold_asset_id' => $transaction->gold_asset_id,
                    'title' => $transaction->title,
                    'type' => $transaction->type,
                    'weight' => (float) $transaction->weight,
                    'amount' => (float) $transaction->amount,
                    'transaction_date' => $transaction->transaction_date->toDateString(),
                ])->all(),
            ],
        ]);
    }
}
