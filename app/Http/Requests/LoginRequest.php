<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

class LoginRequest extends FormRequest
{
    /**
     * Determine if the user is authorized to make this request.
     */
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $email = $this->input('email');
        if (is_string($email)) {
            $normalizedEmail = mb_strtolower(trim($email));
            $this->merge(['email' => $normalizedEmail === '' ? null : $normalizedEmail]);
        }

        $phone = $this->input('phone');
        if (is_string($phone)) {
            $digits = preg_replace('/\D+/', '', $phone) ?? '';
            if (str_starts_with($digits, '0')) {
                $digits = '62'.substr($digits, 1);
            } elseif (str_starts_with($digits, '8')) {
                $digits = '62'.$digits;
            }
            $this->merge(['phone' => $digits === '' ? null : $digits]);
        }
    }

    /**
     * Get the validation rules that apply to the request.
     *
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'email' => ['required_without:phone', 'nullable', 'email'],
            'phone' => ['required_without:email', 'nullable', 'string', 'regex:/^\d{10,15}$/'],
            'password' => ['required', 'string'],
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
            'email.required_without' => 'Alamat email atau nomor WhatsApp wajib diisi.',
            'email.email' => 'Format alamat email tidak valid.',
            'phone.required_without' => 'Nomor WhatsApp atau alamat email wajib diisi.',
            'phone.regex' => 'Nomor WhatsApp tidak valid. Gunakan 10–15 digit angka.',
            'password.required' => 'Password wajib diisi.',
        ];
    }
}
