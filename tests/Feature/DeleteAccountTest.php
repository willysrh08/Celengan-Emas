<?php

namespace Tests\Feature;

use App\Models\GoldAsset;
use App\Models\GoldTransaction;
use App\Models\OtpCode;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class DeleteAccountTest extends TestCase
{
    use RefreshDatabase;

    public function test_delete_account_requires_authentication(): void
    {
        $this->postJson('/api/user/delete', ['pin' => '1234'])
            ->assertUnauthorized()
            ->assertJsonPath('success', false);

        $this->deleteJson('/api/user', ['pin' => '1234'])
            ->assertUnauthorized()
            ->assertJsonPath('success', false);
    }

    public function test_delete_account_rejects_invalid_pin_format(): void
    {
        $user = User::factory()->create([
            'password' => 'CelenganEmas-1234',
        ]);
        $token = $user->createToken('mobile')->plainTextToken;

        $this->withToken($token)
            ->postJson('/api/user/delete', ['pin' => '12'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('pin');

        $this->assertDatabaseHas('users', ['id' => $user->id]);
    }

    public function test_delete_account_rejects_wrong_pin(): void
    {
        $user = User::factory()->create([
            'password' => 'CelenganEmas-1234',
        ]);
        $token = $user->createToken('mobile')->plainTextToken;

        $this->withToken($token)
            ->postJson('/api/user/delete', ['pin' => '9999'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('pin');

        $this->assertDatabaseHas('users', ['id' => $user->id]);
    }

    public function test_delete_account_deletes_user_and_all_related_data(): void
    {
        $user = User::factory()->create([
            'email' => 'delete.me@example.com',
            'phone' => '6281234567890',
            'password' => 'CelenganEmas-1234',
        ]);
        $otherUser = User::factory()->create([
            'email' => 'keep.me@example.com',
            'password' => 'CelenganEmas-1234',
        ]);

        $asset = GoldAsset::factory()->for($user)->create();
        GoldTransaction::factory()->for($user)->create(['gold_asset_id' => $asset->id]);

        $otherAsset = GoldAsset::factory()->for($otherUser)->create();
        GoldTransaction::factory()->for($otherUser)->create(['gold_asset_id' => $otherAsset->id]);

        OtpCode::create([
            'target' => 'delete.me@example.com',
            'channel' => 'email',
            'code_hash' => Hash::make('123456'),
            'expires_at' => now()->addMinutes(5),
        ]);
        OtpCode::create([
            'target' => '6281234567890',
            'channel' => 'wa',
            'code_hash' => Hash::make('654321'),
            'expires_at' => now()->addMinutes(5),
        ]);

        $token = $user->createToken('mobile')->plainTextToken;

        $response = $this->withToken($token)
            ->postJson('/api/user/delete', ['pin' => '1234']);

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('message', 'Akun dan seluruh data berhasil dihapus.');

        $this->assertDatabaseMissing('users', ['id' => $user->id]);
        $this->assertDatabaseMissing('gold_assets', ['user_id' => $user->id]);
        $this->assertDatabaseMissing('gold_transactions', ['user_id' => $user->id]);
        $this->assertDatabaseMissing('otp_codes', ['target' => 'delete.me@example.com']);
        $this->assertDatabaseMissing('otp_codes', ['target' => '6281234567890']);
        $this->assertSame(0, $user->tokens()->count());

        // Ensure other users' data remains intact.
        $this->assertDatabaseHas('users', ['id' => $otherUser->id]);
        $this->assertDatabaseHas('gold_assets', ['user_id' => $otherUser->id]);
        $this->assertDatabaseHas('gold_transactions', ['user_id' => $otherUser->id]);
    }
}
