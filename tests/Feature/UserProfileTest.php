<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class UserProfileTest extends TestCase
{
    use RefreshDatabase;

    public function test_profile_and_avatar_endpoints_require_authentication(): void
    {
        $this->postJson('/api/user/profile', ['name' => 'Anonim'])->assertUnauthorized();
        $this->postJson('/api/user/avatar', [])->assertUnauthorized();
        $this->deleteJson('/api/user/avatar')->assertUnauthorized();
    }

    public function test_update_profile_updates_name_and_normalizes_phone(): void
    {
        $user = User::factory()->create([
            'name' => 'Nama Lama',
            'phone' => null,
        ]);
        $token = $user->createToken('mobile')->plainTextToken;

        $response = $this->withToken($token)->postJson('/api/user/profile', [
            'name' => 'Aqwila Baru',
            'phone' => '0812-3456-7890',
        ]);

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.user.name', 'Aqwila Baru')
            ->assertJsonPath('data.user.phone', '6281234567890');

        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'name' => 'Aqwila Baru',
            'phone' => '6281234567890',
        ]);
    }

    public function test_update_profile_rejects_duplicate_phone(): void
    {
        User::factory()->create(['phone' => '6281234567890']);
        $user = User::factory()->create(['phone' => null]);
        $token = $user->createToken('mobile')->plainTextToken;

        $this->withToken($token)
            ->postJson('/api/user/profile', [
                'name' => 'Aqwila',
                'phone' => '081234567890',
            ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('phone');
    }

    public function test_upload_avatar_stores_image_replaces_old_one_and_returns_url(): void
    {
        Storage::fake('public');

        $user = User::factory()->create();
        $token = $user->createToken('mobile')->plainTextToken;

        $firstFile = UploadedFile::fake()->image('first.jpg', 200, 200);
        $firstResponse = $this->withToken($token)->post('/api/user/avatar', [
            'avatar' => $firstFile,
        ], ['Accept' => 'application/json']);

        $firstResponse->assertOk()
            ->assertJsonPath('success', true);

        $firstPath = $user->fresh()->avatar_url;
        $this->assertNotNull($firstPath);
        Storage::disk('public')->assertExists($firstPath);
        $this->assertStringContainsString('/storage/'.$firstPath, (string) $firstResponse->json('data.user.avatar_url'));

        // Upload a second avatar and ensure the first file is deleted.
        $secondFile = UploadedFile::fake()->image('second.png', 200, 200);
        $secondResponse = $this->withToken($token)->post('/api/user/avatar', [
            'avatar' => $secondFile,
        ], ['Accept' => 'application/json']);

        $secondResponse->assertOk();

        $secondPath = $user->fresh()->avatar_url;
        $this->assertNotNull($secondPath);
        $this->assertNotSame($firstPath, $secondPath);
        Storage::disk('public')->assertMissing($firstPath);
        Storage::disk('public')->assertExists($secondPath);
    }

    public function test_upload_avatar_rejects_non_image_file(): void
    {
        Storage::fake('public');

        $user = User::factory()->create();
        $token = $user->createToken('mobile')->plainTextToken;

        $pdf = UploadedFile::fake()->create('document.pdf', 100, 'application/pdf');

        $this->withToken($token)
            ->post('/api/user/avatar', ['avatar' => $pdf], ['Accept' => 'application/json'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('avatar');

        $this->assertNull($user->fresh()->avatar_url);
    }

    public function test_delete_avatar_removes_file_and_clears_column(): void
    {
        Storage::fake('public');

        $user = User::factory()->create();
        $token = $user->createToken('mobile')->plainTextToken;

        $file = UploadedFile::fake()->image('avatar.webp', 200, 200);
        $this->withToken($token)->post('/api/user/avatar', ['avatar' => $file], ['Accept' => 'application/json'])
            ->assertOk();

        $path = $user->fresh()->avatar_url;
        $this->assertNotNull($path);
        Storage::disk('public')->assertExists($path);

        $deleteResponse = $this->withToken($token)->deleteJson('/api/user/avatar');

        $deleteResponse->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.user.avatar_url', null);

        $this->assertNull($user->fresh()->avatar_url);
        Storage::disk('public')->assertMissing($path);
    }
}
