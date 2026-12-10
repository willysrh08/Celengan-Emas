<?php

namespace Tests\Feature;

use App\Models\GoldAsset;
use App\Models\GoldCertificate;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class GoldCertificateApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_certificate_endpoints_require_authentication(): void
    {
        $this->getJson('/api/certificates')->assertUnauthorized();
        $this->postJson('/api/certificates', [])->assertUnauthorized();
        $this->postJson('/api/certificates/1', [])->assertUnauthorized();
        $this->deleteJson('/api/certificates/1')->assertUnauthorized();
    }

    public function test_full_certificate_crud_and_search_with_file_cleanup(): void
    {
        Storage::fake('public');

        $user = User::factory()->create();
        $otherUser = User::factory()->create();
        $asset = GoldAsset::factory()->for($user)->create(['name' => 'Antam 10g']);

        // Create PDF certificate linked to asset.
        $pdfFile = UploadedFile::fake()->create('sertifikat-antam.pdf', 200, 'application/pdf');
        $createResponse = $this->actingAs($user)->post('/api/certificates', [
            'gold_asset_id' => $asset->id,
            'title' => 'Sertifikat Antam 10g',
            'issuer' => 'PT Antam Tbk',
            'serial_number' => 'LM-ANT-998877',
            'weight' => 10,
            'notes' => 'Disimpan di brankas',
            'file' => $pdfFile,
        ], ['Accept' => 'application/json']);

        $createResponse->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.certificate.title', 'Sertifikat Antam 10g')
            ->assertJsonPath('data.certificate.file_type', 'pdf')
            ->assertJsonPath('data.certificate.gold_asset.id', $asset->id)
            ->assertJsonPath('data.certificate.gold_asset.name', 'Antam 10g');

        $certId = (int) $createResponse->json('data.certificate.id');
        $cert = GoldCertificate::findOrFail($certId);
        $firstPath = $cert->file_path;
        Storage::disk('public')->assertExists($firstPath);

        // Create a second certificate for search testing + another user's certificate.
        $imgFile = UploadedFile::fake()->image('ubs.jpg', 200, 200);
        $this->actingAs($user)->post('/api/certificates', [
            'title' => 'Sertifikat UBS 5g',
            'serial_number' => 'UBS-112233',
            'file' => $imgFile,
        ], ['Accept' => 'application/json'])->assertCreated();

        $otherFile = UploadedFile::fake()->image('other.png', 100, 100);
        $this->actingAs($otherUser)->post('/api/certificates', [
            'title' => 'Milik Orang Lain',
            'serial_number' => 'OTHER-001',
            'file' => $otherFile,
        ], ['Accept' => 'application/json'])->assertCreated();

        // List & search by serial number.
        $this->actingAs($user)->getJson('/api/certificates')
            ->assertOk()
            ->assertJsonCount(2, 'data.certificates');

        $this->actingAs($user)->getJson('/api/certificates?search=998877')
            ->assertOk()
            ->assertJsonCount(1, 'data.certificates')
            ->assertJsonPath('data.certificates.0.id', $certId);

        // Another user cannot update or delete.
        $this->actingAs($otherUser)->postJson("/api/certificates/{$certId}", [
            'title' => 'Hijack',
            'serial_number' => 'HACK-1',
        ])->assertForbidden();
        $this->actingAs($otherUser)->deleteJson("/api/certificates/{$certId}")->assertForbidden();

        // Update metadata & replace file; verify old file is deleted.
        $replacementImage = UploadedFile::fake()->image('antam-new.png', 300, 300);
        $updateResponse = $this->actingAs($user)->post("/api/certificates/{$certId}", [
            '_method' => 'PUT',
            'title' => 'Sertifikat Antam 10g Rev',
            'issuer' => 'PT Antam Tbk',
            'serial_number' => 'LM-ANT-998877-REV',
            'weight' => 10,
            'notes' => 'Updated',
            'gold_asset_id' => $asset->id,
            'file' => $replacementImage,
        ], ['Accept' => 'application/json']);

        $updateResponse->assertOk()
            ->assertJsonPath('data.certificate.title', 'Sertifikat Antam 10g Rev')
            ->assertJsonPath('data.certificate.file_type', 'image')
            ->assertJsonPath('data.certificate.serial_number', 'LM-ANT-998877-REV');

        $newPath = $cert->fresh()->file_path;
        $this->assertNotSame($firstPath, $newPath);
        Storage::disk('public')->assertMissing($firstPath);
        Storage::disk('public')->assertExists($newPath);

        // Delete removes DB record and file.
        $this->actingAs($user)->deleteJson("/api/certificates/{$certId}")
            ->assertOk()
            ->assertJsonPath('success', true);

        $this->assertDatabaseMissing('gold_certificates', ['id' => $certId]);
        Storage::disk('public')->assertMissing($newPath);
    }

    public function test_gold_asset_can_be_created_without_and_with_optional_certificate(): void
    {
        Storage::fake('public');

        $user = User::factory()->create();

        // 1. Without certificate (standard JSON flow).
        $withoutCertResponse = $this->actingAs($user)->postJson('/api/gold-assets', [
            'name' => 'Lotus Archi 2.5g',
            'category' => 'Lotus Archi',
            'weight' => 2.5,
            'pieces' => 1,
            'purchase_price' => 3300000,
        ]);

        $withoutCertResponse->assertCreated()
            ->assertJsonPath('data.asset.certificate', null);

        // 2. With optional certificate attachment (multipart).
        $certFile = UploadedFile::fake()->image('certicard.jpg', 250, 250);
        $withCertResponse = $this->actingAs($user)->post('/api/gold-assets', [
            'name' => 'Antam CertiCard 5g',
            'category' => 'PT Aneka Tambang Tbk (ANTAM)',
            'weight' => 5,
            'pieces' => 1,
            'purchase_price' => 6600000,
            'serial' => 'ANT-5G-01',
            'certificate_serial_number' => 'CERT-ANT-5G-01',
            'certificate_issuer' => 'PT Antam Tbk',
            'certificate_file' => $certFile,
        ], ['Accept' => 'application/json']);

        $withCertResponse->assertCreated()
            ->assertJsonPath('data.asset.name', 'Antam CertiCard 5g')
            ->assertJsonPath('data.asset.certificate.serial_number', 'CERT-ANT-5G-01')
            ->assertJsonPath('data.asset.certificate.issuer', 'PT Antam Tbk')
            ->assertJsonPath('data.asset.certificate.file_type', 'image');

        $assetId = (int) $withCertResponse->json('data.asset.id');
        $cert = GoldCertificate::where('gold_asset_id', $assetId)->firstOrFail();
        Storage::disk('public')->assertExists($cert->file_path);

        // Index includes linked certificate.
        $this->actingAs($user)->getJson('/api/gold-assets')
            ->assertOk()
            ->assertJsonCount(2, 'data.assets');

        // Remove linked certificate via update.
        $this->actingAs($user)->putJson("/api/gold-assets/{$assetId}", [
            'name' => 'Antam CertiCard 5g',
            'category' => 'PT Aneka Tambang Tbk (ANTAM)',
            'weight' => 5,
            'pieces' => 1,
            'purchase_price' => 6600000,
            'remove_certificate' => true,
        ])->assertOk()
            ->assertJsonPath('data.asset.certificate', null);

        $this->assertDatabaseMissing('gold_certificates', ['id' => $cert->id]);
        Storage::disk('public')->assertMissing($cert->file_path);
    }
}
