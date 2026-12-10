<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

class ChangePinRequest extends FormRequest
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
            'current_pin' => ['required', 'string', 'regex:/^\d{4}$/'],
            'new_pin' => ['required', 'string', 'regex:/^\d{4}$/', 'confirmed', 'different:current_pin'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'current_pin.required' => 'PIN saat ini wajib diisi.',
            'current_pin.regex' => 'PIN saat ini harus 4 digit angka.',
            'new_pin.required' => 'PIN baru wajib diisi.',
            'new_pin.regex' => 'PIN baru harus 4 digit angka.',
            'new_pin.confirmed' => 'Konfirmasi PIN baru tidak cocok.',
            'new_pin.different' => 'PIN baru harus berbeda dengan PIN saat ini.',
        ];
    }
}
