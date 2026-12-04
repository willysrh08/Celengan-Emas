<?php

namespace Tests\Feature;

use App\Mail\OtpCodeMail;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request as HttpRequest;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class ForgotPinTest extends TestCase
{
    use RefreshDatabase;

    public function test_send_otp_returns_404_when_email_is_not_registered(): void
    {
        Mail::fake();

        $response = $this->postJson('/api/forgot-pin/send-otp', [
            'target' => 'missing@example.com',
            'type' => 'email',
        ]);

        $response->assertNotFound()
            ->assertJsonPath('success', false);

        Mail::assertNothingSent();
    }

    public function test_send_otp_returns_404_when_phone_is_not_registered(): void
    {
        $response = $this->postJson('/api/forgot-pin/send-otp', [
            'target' => '081234567890',
            'type' => 'wa',
        ]);

        $response->assertNotFound()
            ->assertJsonPath('success', false);
    }

    public function test_verify_otp_returns_422_for_invalid_code(): void
    {
        Mail::fake();

        User::factory()->create([
            'email' => 'user@example.com',
            'password' => 'CelenganEmas-1111',
        ]);

        $this->postJson('/api/forgot-pin/send-otp', [
            'target' => 'user@example.com',
            'type' => 'email',
        ])->assertOk();

        $response = $this->postJson('/api/forgot-pin/verify-otp', [
            'target' => 'user@example.com',
            'type' => 'email',
            'code' => '000000',
        ]);

        $response->assertUnprocessable()
            ->assertJsonValidationErrors('code');
    }

    public function test_full_forgot_pin_flow_via_email_resets_pin_revokes_tokens_and_allows_login(): void
    {
        Mail::fake();

        $user = User::factory()->create([
            'email' => 'aqwila@example.com',
            'password' => 'CelenganEmas-1111',
        ]);
        $user->createToken('old-device');
        $this->assertSame(1, $user->tokens()->count());

        $this->postJson('/api/forgot-pin/send-otp', [
            'target' => 'Aqwila@Example.com',
            'type' => 'email',
        ])->assertOk();

        $sentCode = null;
        Mail::assertSent(OtpCodeMail::class, function (OtpCodeMail $mail) use (&$sentCode): bool {
            $sentCode = $mail->code;

            return $mail->hasTo('aqwila@example.com');
        });
        $this->assertIsString($sentCode);

        $verifyResponse = $this->postJson('/api/forgot-pin/verify-otp', [
            'target' => 'aqwila@example.com',
            'type' => 'email',
            'code' => $sentCode,
        ]);

        $verifyResponse->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.verified', true);

        $resetToken = $verifyResponse->json('data.reset_token');
        $this->assertIsString($resetToken);

        $resetResponse = $this->postJson('/api/forgot-pin/reset', [
            'target' => 'aqwila@example.com',
            'type' => 'email',
            'reset_token' => $resetToken,
            'pin' => '5678',
            'pin_confirmation' => '5678',
        ]);

        $resetResponse->assertOk()
            ->assertJsonPath('success', true);

        $this->assertSame(0, $user->tokens()->count());

        // Reuse of the same reset_token must fail.
        $this->postJson('/api/forgot-pin/reset', [
            'target' => 'aqwila@example.com',
            'type' => 'email',
            'reset_token' => $resetToken,
            'pin' => '9999',
            'pin_confirmation' => '9999',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors('reset_token');

        // Old PIN fails, new PIN succeeds.
        $this->postJson('/api/login', [
            'email' => 'aqwila@example.com',
            'password' => 'CelenganEmas-1111',
        ])->assertUnprocessable();

        $this->postJson('/api/login', [
            'email' => 'aqwila@example.com',
            'password' => 'CelenganEmas-5678',
        ])->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.token_type', 'Bearer');
    }

    public function test_full_forgot_pin_flow_via_whatsapp_resets_pin_and_allows_phone_login(): void
    {
        config()->set('services.whatsapp.endpoint', 'https://wa.example.test/send');
        config()->set('services.whatsapp.token', 'test-token');

        $sentCode = null;
        Http::fake([
            'wa.example.test/*' => function (HttpRequest $request) use (&$sentCode) {
                preg_match('/\b(\d{6})\b/', (string) $request['message'], $matches);
                $sentCode = $matches[1] ?? null;

                return Http::response(['status' => true]);
            },
        ]);

        $user = User::factory()->create([
            'email' => 'wauser@example.com',
            'phone' => '6281234567890',
            'password' => 'CelenganEmas-1234',
        ]);

        $this->postJson('/api/forgot-pin/send-otp', [
            'target' => '081234567890',
            'type' => 'wa',
        ])->assertOk();

        $this->assertIsString($sentCode);

        $verifyResponse = $this->postJson('/api/forgot-pin/verify-otp', [
            'target' => '081234567890',
            'type' => 'wa',
            'code' => $sentCode,
        ])->assertOk();

        $resetToken = $verifyResponse->json('data.reset_token');
        $this->assertIsString($resetToken);

        $this->postJson('/api/forgot-pin/reset', [
            'target' => '081234567890',
            'type' => 'wa',
            'reset_token' => $resetToken,
            'pin' => '4321',
            'pin_confirmation' => '4321',
        ])->assertOk();

        $this->postJson('/api/login', [
            'phone' => '081234567890',
            'password' => 'CelenganEmas-4321',
        ])->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.user.id', $user->id);
    }
}
