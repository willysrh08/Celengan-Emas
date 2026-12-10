<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

class UpdateTargetRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'target_grams' => ['required', 'numeric', 'min:0.01', 'max:100000'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'target_grams.required' => 'Target tabungan emas wajib diisi.',
            'target_grams.numeric' => 'Target tabungan harus berupa angka.',
            'target_grams.min' => 'Target tabungan minimal 0.01 gram.',
            'target_grams.max' => 'Target tabungan maksimal 100.000 gram.',
        ];
    }
}
