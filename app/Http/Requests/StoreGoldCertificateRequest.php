<?php

namespace App\Http\Requests;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreGoldCertificateRequest extends FormRequest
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
            'gold_asset_id' => [
                'nullable',
                'integer',
                Rule::exists('gold_assets', 'id')->where(
                    fn ($query) => $query->where('user_id', $this->user()?->id),
                ),
            ],
            'title' => ['required', 'string', 'max:255'],
            'issuer' => ['nullable', 'string', 'max:255'],
            'serial_number' => ['required', 'string', 'max:100'],
            'weight' => ['nullable', 'numeric', 'gt:0', 'max:100000'],
            'notes' => ['nullable', 'string', 'max:2000'],
            'file' => ['required', 'file', 'mimes:pdf,jpg,jpeg,png', 'max:5120'],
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
            'gold_asset_id.exists' => 'Aset emas yang dipilih tidak ditemukan.',
            'title.required' => 'Judul sertifikat wajib diisi.',
            'serial_number.required' => 'Nomor seri sertifikat wajib diisi.',
            'weight.numeric' => 'Berat harus berupa angka.',
            'weight.gt' => 'Berat harus lebih dari 0 gram.',
            'file.required' => 'File sertifikat wajib diunggah.',
            'file.file' => 'Lampiran harus berupa file yang valid.',
            'file.mimes' => 'Format file sertifikat harus PDF, JPG, JPEG, atau PNG.',
            'file.max' => 'Ukuran file sertifikat maksimal 5 MB.',
        ];
    }
}
