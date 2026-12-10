<?php

namespace Tests\Feature;

use App\Models\GoldPrice;
use App\Models\User;
use App\Models\UserNotification;
use App\Services\GoldPriceService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class UserSettingsAndNotificationTest extends TestCase
{
    use RefreshDatabase;

    public function test_update_target_validates_and_persists_target_grams(): void
    {
        $user = User::factory()->create();
        $token = $user->createToken('mobile')->plainTextToken;

        $this->withToken($token)
            ->putJson('/api/user/target', ['target_grams' => 0])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('target_grams');

        $this->withToken($token)
            ->putJson('/api/user/target', ['target_grams' => 25.5])
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.user.target_grams', 25.5);

        $this->assertEquals(25.5, (float) $user->fresh()->target_grams);
    }

    public function test_change_pin_validates_current_pin_updates_password_and_revokes_other_tokens(): void
    {
        $user = User::factory()->create([
            'email' => 'pinuser@example.com',
            'password' => 'CelenganEmas-1234',
        ]);
        $currentToken = $user->createToken('current')->plainTextToken;
        $otherToken = $user->createToken('other')->plainTextToken;

        // Wrong current PIN fails.
        $this->withToken($currentToken)
            ->putJson('/api/user/change-pin', [
                'current_pin' => '9999',
                'new_pin' => '5678',
                'new_pin_confirmation' => '5678',
            ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('current_pin');

        // Same PIN fails validation.
        $this->withToken($currentToken)
            ->putJson('/api/user/change-pin', [
                'current_pin' => '1234',
                'new_pin' => '1234',
                'new_pin_confirmation' => '1234',
            ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('new_pin');

        // Valid change succeeds and revokes only other tokens.
        $this->withToken($currentToken)
            ->putJson('/api/user/change-pin', [
                'current_pin' => '1234',
                'new_pin' => '5678',
                'new_pin_confirmation' => '5678',
            ])
            ->assertOk()
            ->assertJsonPath('success', true);

        $this->assertSame(1, $user->tokens()->count());
        $this->assertSame('current', $user->tokens()->first()->name);
        $this->assertNotSame($otherToken, $currentToken);

        // Login with new PIN works.
        $this->postJson('/api/login', [
            'email' => 'pinuser@example.com',
            'password' => 'CelenganEmas-5678',
        ])->assertOk();
    }

    public function test_update_notification_preference_toggles_price_alert_enabled(): void
    {
        $user = User::factory()->create(['price_alert_enabled' => true]);
        $token = $user->createToken('mobile')->plainTextToken;

        $this->withToken($token)
            ->putJson('/api/user/notification-preference', ['price_alert_enabled' => false])
            ->assertOk()
            ->assertJsonPath('data.user.price_alert_enabled', false);

        $this->assertFalse($user->fresh()->price_alert_enabled);
    }

    public function test_price_change_creates_notifications_only_for_opted_in_users_without_duplicates(): void
    {
        Cache::flush();
        config()->set('services.metalprice.key', 'test-metal-key');
        config()->set('services.metalprice.endpoint', 'https://api.metalpriceapi.com/v1/latest');

        $optedInUser = User::factory()->create(['price_alert_enabled' => true]);
        $optedOutUser = User::factory()->create(['price_alert_enabled' => false]);

        GoldPrice::factory()->create([
            'price_date' => now()->subDay()->toDateString(),
            'price_24k' => 1300000,
            'buyback_price' => 1250000,
        ]);

        // 1 USD = 16000 IDR, XAU = 0.00037 -> ~1,390,342 IDR/gr
        Http::fake([
            'api.metalpriceapi.com/*' => Http::response([
                'success' => true,
                'rates' => [
                    'XAU' => 0.00037,
                    'IDR' => 16000,
                ],
            ]),
        ]);

        app(GoldPriceService::class)->latest();

        $this->assertSame(1, $optedInUser->notifications()->count());
        $this->assertSame(0, $optedOutUser->notifications()->count());

        $notif = $optedInUser->notifications()->firstOrFail();
        $this->assertStringContainsString('Harga Emas Naik', $notif->title);
        $this->assertFalse($notif->is_read);

        // Calling sync again with the exact same price should not create duplicate notification.
        Cache::forget(GoldPriceService::CACHE_KEY);
        app(GoldPriceService::class)->latest();
        $this->assertSame(1, $optedInUser->notifications()->count());
    }

    public function test_notifications_crud_and_authorization(): void
    {
        $user = User::factory()->create();
        $otherUser = User::factory()->create();

        $n1 = UserNotification::create([
            'user_id' => $user->id,
            'title' => 'Harga Emas Naik +Rp 15.000/gr',
            'body' => 'Harga terbaru Rp 1.335.000/gr',
            'type' => 'price_alert',
            'is_read' => false,
        ]);
        $n2 = UserNotification::create([
            'user_id' => $user->id,
            'title' => 'Harga Emas Turun -Rp 5.000/gr',
            'body' => 'Harga terbaru Rp 1.330.000/gr',
            'type' => 'price_alert',
            'is_read' => false,
        ]);
        $otherNotif = UserNotification::create([
            'user_id' => $otherUser->id,
            'title' => 'Milik Orang Lain',
            'body' => 'Rahasia',
            'type' => 'price_alert',
            'is_read' => false,
        ]);

        // List notifications + unread_count.
        $this->actingAs($user)->getJson('/api/notifications')
            ->assertOk()
            ->assertJsonPath('data.unread_count', 2)
            ->assertJsonCount(2, 'data.notifications');

        // Other user cannot mark read or delete.
        $this->actingAs($user)->patchJson("/api/notifications/{$otherNotif->id}/read")->assertForbidden();
        $this->actingAs($user)->deleteJson("/api/notifications/{$otherNotif->id}")->assertForbidden();

        // Mark 1 read.
        $this->actingAs($user)->patchJson("/api/notifications/{$n1->id}/read")->assertOk();
        $this->assertTrue($n1->fresh()->is_read);
        $this->actingAs($user)->getJson('/api/notifications')->assertJsonPath('data.unread_count', 1);

        // Mark all read.
        $this->actingAs($user)->patchJson('/api/notifications/read-all')->assertOk();
        $this->assertTrue($n2->fresh()->is_read);
        $this->actingAs($user)->getJson('/api/notifications')->assertJsonPath('data.unread_count', 0);

        // Delete 1 notification.
        $this->actingAs($user)->deleteJson("/api/notifications/{$n1->id}")->assertOk();
        $this->assertDatabaseMissing('user_notifications', ['id' => $n1->id]);

        // Delete all notifications for user.
        $this->actingAs($user)->deleteJson('/api/notifications')->assertOk();
        $this->assertSame(0, $user->notifications()->count());
        $this->assertDatabaseHas('user_notifications', ['id' => $otherNotif->id]);
    }
}
