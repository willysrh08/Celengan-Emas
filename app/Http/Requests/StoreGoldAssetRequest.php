<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreGoldAssetRequest extends FormRequest
{
    /**
     * Determine if the user is authorized to make this request.
     */
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Get the validation rules that apply to the request.
     *
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'max:255'],
            'category' => ['required', 'string', Rule::in(['Logam Mulia', 'Perhiasan', 'Tabungan'])],
            'weight' => ['required', 'numeric', 'gt:0', 'max:100000'],
            'pieces' => ['nullable', 'integer', 'min:1', 'max:100000'],
            'purchase_price' => ['required', 'numeric', 'min:0'],
            'purchase_date' => ['nullable', 'date'],
            'location' => ['nullable', 'string', 'max:255'],
            'serial' => ['nullable', 'string', 'max:100'],
        ];
    }

    /**
     * Get the error messages for the defined validation rules.
     *
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'name.required' => 'Nama aset emas wajib diisi.',
            'category.required' => 'Kategori aset wajib dipilih.',
            'category.in' => 'Kategori harus Logam Mulia, Perhiasan, atau Tabungan.',
            'weight.required' => 'Berat emas wajib diisi.',
            'weight.numeric' => 'Berat emas harus berupa angka.',
            'weight.gt' => 'Berat emas harus lebih dari 0 gram.',
            'pieces.integer' => 'Jumlah keping harus berupa bilangan bulat.',
            'pieces.min' => 'Jumlah keping minimal 1.',
            'purchase_price.required' => 'Harga beli wajib diisi.',
            'purchase_price.numeric' => 'Harga beli harus berupa angka.',
            'purchase_price.min' => 'Harga beli tidak boleh negatif.',
            'purchase_date.date' => 'Format tanggal pembelian tidak valid.',
        ];
    }
}
