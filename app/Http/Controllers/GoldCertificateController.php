<?php

namespace App\Http\Controllers;

use App\Http\Requests\StoreGoldCertificateRequest;
use App\Http\Requests\UpdateGoldCertificateRequest;
use App\Models\GoldCertificate;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;

class GoldCertificateController extends Controller
{
    /**
     * Display the authenticated user's gold certificates with optional search.
     */
    public function index(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $search = $request->string('search')->trim()->toString();

        $certificates = $user->goldCertificates()
            ->with('goldAsset:id,name')
            ->when(
                $search !== '',
                function ($query) use ($search): void {
                    $escaped = addcslashes(mb_strtolower($search), '\\%_');
                    $pattern = '%'.$escaped.'%';
                    $query->where(function ($subQuery) use ($pattern): void {
                        $subQuery->whereRaw('LOWER(title) LIKE ?', [$pattern])
                            ->orWhereRaw('LOWER(serial_number) LIKE ?', [$pattern]);
                    });
                },
            )
            ->latest('id')
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Daftar sertifikat emas berhasil dimuat.',
            'data' => [
                'certificates' => $certificates->map(
                    static fn (GoldCertificate $certificate): array => self::payload($certificate),
                )->all(),
            ],
        ]);
    }

    /**
     * Store a newly uploaded gold certificate.
     */
    public function store(StoreGoldCertificateRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $validated = $request->validated();

        /** @var UploadedFile $file */
        $file = $request->file('file');
        $stored = self::storeCertificateFile($file);

        $certificate = $user->goldCertificates()->create([
            'gold_asset_id' => $validated['gold_asset_id'] ?? null,
            'title' => $validated['title'],
            'issuer' => $validated['issuer'] ?? null,
            'serial_number' => $validated['serial_number'],
            'weight' => $validated['weight'] ?? null,
            'notes' => $validated['notes'] ?? null,
            'file_path' => $stored['file_path'],
            'file_type' => $stored['file_type'],
            'original_filename' => $stored['original_filename'],
        ]);

        $certificate->load('goldAsset:id,name');

        return response()->json([
            'success' => true,
            'message' => 'Sertifikat emas berhasil disimpan.',
            'data' => [
                'certificate' => self::payload($certificate),
            ],
        ], 201);
    }

    /**
     * Update an existing gold certificate's metadata and/or file.
     */
    public function update(UpdateGoldCertificateRequest $request, GoldCertificate $certificate): JsonResponse
    {
        Gate::authorize('update', $certificate);

        $validated = $request->validated();
        $oldPath = $certificate->file_path;
        $newFileData = null;

        if ($request->hasFile('file')) {
            /** @var UploadedFile $file */
            $file = $request->file('file');
            $newFileData = self::storeCertificateFile($file);
        }

        $attributes = [
            'gold_asset_id' => array_key_exists('gold_asset_id', $validated)
                ? $validated['gold_asset_id']
                : $certificate->gold_asset_id,
            'title' => $validated['title'],
            'issuer' => $validated['issuer'] ?? null,
            'serial_number' => $validated['serial_number'],
            'weight' => $validated['weight'] ?? null,
            'notes' => $validated['notes'] ?? null,
        ];

        if ($newFileData !== null) {
            $attributes = [...$attributes, ...$newFileData];
        }

        $certificate->update($attributes);

        if ($newFileData !== null && is_string($oldPath) && $oldPath !== '' && $oldPath !== $newFileData['file_path']) {
            Storage::disk('public')->delete($oldPath);
        }

        $certificate->load('goldAsset:id,name');

        return response()->json([
            'success' => true,
            'message' => 'Sertifikat emas berhasil diperbarui.',
            'data' => [
                'certificate' => self::payload($certificate),
            ],
        ]);
    }

    /**
     * Delete a gold certificate and remove its stored file.
     */
    public function destroy(GoldCertificate $certificate): JsonResponse
    {
        Gate::authorize('delete', $certificate);

        $filePath = $certificate->file_path;
        $certificate->delete();

        if (is_string($filePath) && $filePath !== '') {
            Storage::disk('public')->delete($filePath);
        }

        return response()->json([
            'success' => true,
            'message' => 'Sertifikat emas berhasil dihapus.',
        ]);
    }

    /**
     * Store a certificate file on the public disk and determine its metadata.
     *
     * @return array{file_path: string, file_type: string, original_filename: string}
     */
    public static function storeCertificateFile(UploadedFile $file): array
    {
        $path = $file->store('certificates', 'public');
        $extension = strtolower($file->getClientOriginalExtension());

        return [
            'file_path' => $path,
            'file_type' => $extension === 'pdf' ? 'pdf' : 'image',
            'original_filename' => $file->getClientOriginalName(),
        ];
    }

    /**
     * @return array{
     *   id: int,
     *   gold_asset_id: ?int,
     *   gold_asset: ?array{id: int, name: string},
     *   title: string,
     *   issuer: ?string,
     *   serial_number: string,
     *   weight: ?float,
     *   notes: ?string,
     *   file_url: ?string,
     *   file_type: string,
     *   original_filename: string,
     *   created_at: ?string,
     *   updated_at: ?string
     * }
     */
    public static function payload(GoldCertificate $certificate): array
    {
        return [
            'id' => $certificate->id,
            'gold_asset_id' => $certificate->gold_asset_id,
            'gold_asset' => $certificate->relationLoaded('goldAsset') && $certificate->goldAsset !== null
                ? [
                    'id' => $certificate->goldAsset->id,
                    'name' => $certificate->goldAsset->name,
                ]
                : null,
            'title' => $certificate->title,
            'issuer' => $certificate->issuer,
            'serial_number' => $certificate->serial_number,
            'weight' => $certificate->weight !== null ? (float) $certificate->weight : null,
            'notes' => $certificate->notes,
            'file_url' => $certificate->file_url,
            'file_type' => $certificate->file_type,
            'original_filename' => $certificate->original_filename,
            'created_at' => $certificate->created_at?->toIso8601String(),
            'updated_at' => $certificate->updated_at?->toIso8601String(),
        ];
    }
}
