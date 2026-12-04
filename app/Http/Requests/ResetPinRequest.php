<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;

class ResetPinRequest extends OtpRequest
{
    /**
     * Get the validation rules that apply to the request.
     *
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            ...parent::rules(),
            'reset_token' => ['required', 'string'],
            'pin' => ['required', 'string', 'regex:/^\d{4}$/', 'confirmed'],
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
            ...parent::messages(),
            'reset_token.required' => 'Token reset PIN wajib disertakan.',
            'pin.required' => 'PIN baru wajib diisi.',
            'pin.regex' => 'PIN baru harus 4 digit angka.',
            'pin.confirmed' => 'Konfirmasi PIN baru tidak cocok.',
        ];
    }
}
