<?php

namespace App\Http\Controllers;

use App\Exceptions\OtpDeliveryFailedException;
use App\Exceptions\OtpResendThrottledException;
use App\Http\Requests\ChangePinRequest;
use App\Http\Requests\DeleteAccountRequest;
use App\Http\Requests\LoginRequest;
use App\Http\Requests\RegisterRequest;
use App\Http\Requests\ResetPinRequest;
use App\Http\Requests\SendForgotPinOtpRequest;
use App\Http\Requests\SendOtpRequest;
use App\Http\Requests\UpdateNotificationPreferenceRequest;
use App\Http\Requests\UpdateProfileRequest;
use App\Http\Requests\UpdateTargetRequest;
use App\Http\Requests\UploadAvatarRequest;
use App\Http\Requests\VerifyOtpRequest;
use App\Models\OtpCode;
use App\Models\User;
use App\Services\OtpService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    private const TOKEN_NAME = 'celengan-emas-mobile';

    public function register(RegisterRequest $request, OtpService $otpService): JsonResponse
    {
        $validated = $request->safe()->only(['name', 'email', 'phone', 'password']);
        $email = mb_strtolower(trim($validated['email']));
        $phone = isset($validated['phone']) && $validated['phone'] !== '' ? $validated['phone'] : null;

        $emailVerified = $otpService->consumeEmailVerification($email);
        $phoneVerified = $phone !== null ? $otpService->consumePhoneVerification($phone) : false;

        if (! $emailVerified && ! $phoneVerified) {
            throw ValidationException::withMessages([
                'otp' => ['Verifikasi OTP wajib dilakukan sebelum mendaftar.'],
            ]);
        }

        $user = User::create([
            'name' => $validated['name'],
            'email' => $email,
            'phone' => $phone,
            'password' => $validated['password'],
        ]);

        if ($emailVerified) {
            $user->forceFill(['email_verified_at' => now()])->save();
        }

        return response()->json([
            'success' => true,
            'message' => 'Akun berhasil dibuat.',
            'data' => [
                'user' => $this->userPayload($user),
            ],
        ], 201);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $credentials = $request->safe()->only(['email', 'phone', 'password']);
        $rawEmail = $credentials['email'] ?? null;
        $rawPhone = $credentials['phone'] ?? null;

        if (is_string($rawEmail) && trim($rawEmail) !== '') {
            $email = mb_strtolower(trim($rawEmail));
            $user = User::where('email', $email)->first();
            $errorField = 'email';
            $errorMessage = 'Email atau password yang diberikan tidak benar.';
        } else {
            $user = User::where('phone', $rawPhone)->first();
            $errorField = 'phone';
            $errorMessage = 'Nomor WhatsApp atau password yang diberikan tidak benar.';
        }

        if ($user === null || ! Hash::check($credentials['password'], $user->password)) {
            throw ValidationException::withMessages([
                $errorField => [$errorMessage],
            ]);
        }

        return response()->json([
            'success' => true,
            'message' => 'Login berhasil.',
            'data' => [
                'user' => $this->userPayload($user),
                'token' => $user->createToken(self::TOKEN_NAME)->plainTextToken,
                'token_type' => 'Bearer',
            ],
        ]);
    }

    public function sendOtp(SendOtpRequest $request, OtpService $otpService): JsonResponse
    {
        $data = $request->safe()->only(['target', 'type']);

        return $this->deliverOtp($data['target'], $data['type'], $otpService);
    }

    public function sendForgotPinOtp(SendForgotPinOtpRequest $request, OtpService $otpService): JsonResponse
    {
        $data = $request->safe()->only(['target', 'type']);

        if ($this->findUserByTarget($data['type'], $data['target']) === null) {
            return response()->json([
                'success' => false,
                'message' => $data['type'] === 'wa'
                    ? 'Nomor WhatsApp tidak terdaftar.'
                    : 'Alamat email tidak terdaftar.',
            ], 404);
        }

        return $this->deliverOtp($data['target'], $data['type'], $otpService);
    }

    public function verifyForgotPinOtp(VerifyOtpRequest $request, OtpService $otpService): JsonResponse
    {
        $data = $request->safe()->only(['target', 'type', 'code']);

        if ($this->findUserByTarget($data['type'], $data['target']) === null) {
            return response()->json([
                'success' => false,
                'message' => $data['type'] === 'wa'
                    ? 'Nomor WhatsApp tidak terdaftar.'
                    : 'Alamat email tidak terdaftar.',
            ], 404);
        }

        if (! $otpService->verify($data['target'], $data['type'], $data['code'])) {
            throw ValidationException::withMessages([
                'code' => ['Kode OTP tidak valid atau sudah kadaluarsa.'],
            ]);
        }

        $resetToken = Str::random(64);
        Cache::put(
            $this->forgotPinCacheKey($data['type'], $data['target']),
            hash('sha256', $resetToken),
            now()->addMinutes(OtpService::VERIFIED_EMAIL_TTL_MINUTES),
        );

        return response()->json([
            'success' => true,
            'message' => 'Kode OTP berhasil diverifikasi.',
            'data' => [
                'verified' => true,
                'target' => $data['target'],
                'type' => $data['type'],
                'reset_token' => $resetToken,
            ],
        ]);
    }

    public function resetPin(ResetPinRequest $request): JsonResponse
    {
        $data = $request->safe()->only(['target', 'type', 'reset_token', 'pin']);
        $cacheKey = $this->forgotPinCacheKey($data['type'], $data['target']);
        $expectedHash = Cache::get($cacheKey);

        if (! is_string($expectedHash) || ! hash_equals($expectedHash, hash('sha256', $data['reset_token']))) {
            throw ValidationException::withMessages([
                'reset_token' => ['Sesi reset PIN tidak valid atau sudah kadaluarsa. Silakan verifikasi OTP ulang.'],
            ]);
        }

        $user = $this->findUserByTarget($data['type'], $data['target']);

        if ($user === null) {
            return response()->json([
                'success' => false,
                'message' => $data['type'] === 'wa'
                    ? 'Nomor WhatsApp tidak terdaftar.'
                    : 'Alamat email tidak terdaftar.',
            ], 404);
        }

        DB::transaction(function () use ($user, $data, $cacheKey): void {
            $user->forceFill([
                'password' => 'CelenganEmas-'.$data['pin'],
            ])->save();

            $user->tokens()->delete();
            Cache::forget($cacheKey);
        });

        return response()->json([
            'success' => true,
            'message' => 'PIN berhasil diperbarui. Silakan masuk dengan PIN baru Anda.',
        ]);
    }

    public function verifyOtp(VerifyOtpRequest $request, OtpService $otpService): JsonResponse
    {
        $data = $request->safe()->only(['target', 'type', 'code']);

        if (! $otpService->verify($data['target'], $data['type'], $data['code'])) {
            throw ValidationException::withMessages([
                'code' => ['Kode OTP tidak valid atau sudah kadaluarsa.'],
            ]);
        }

        return response()->json([
            'success' => true,
            'message' => 'Kode OTP berhasil diverifikasi.',
            'data' => [
                'verified' => true,
                'target' => $data['target'],
                'type' => $data['type'],
            ],
        ]);
    }

    public function user(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        return response()->json([
            'success' => true,
            'message' => 'Data pengguna berhasil dimuat.',
            'data' => [
                'user' => $this->userPayload($user),
            ],
        ]);
    }

    public function updateProfile(UpdateProfileRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $validated = $request->safe()->only(['name', 'phone']);

        $user->forceFill([
            'name' => $validated['name'],
            'phone' => $validated['phone'] ?? null,
        ])->save();

        return response()->json([
            'success' => true,
            'message' => 'Profil berhasil diperbarui.',
            'data' => [
                'user' => $this->userPayload($user->fresh()),
            ],
        ]);
    }

    public function uploadAvatar(UploadAvatarRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $oldAvatar = $user->avatar_url;

        $path = $request->file('avatar')->store('avatars', 'public');
        $user->forceFill(['avatar_url' => $path])->save();

        if (is_string($oldAvatar) && $oldAvatar !== '' && $oldAvatar !== $path) {
            Storage::disk('public')->delete($oldAvatar);
        }

        return response()->json([
            'success' => true,
            'message' => 'Foto profil berhasil diperbarui.',
            'data' => [
                'user' => $this->userPayload($user->fresh()),
            ],
        ]);
    }

    public function deleteAvatar(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();

        if (is_string($user->avatar_url) && $user->avatar_url !== '') {
            Storage::disk('public')->delete($user->avatar_url);
        }

        $user->forceFill(['avatar_url' => null])->save();

        return response()->json([
            'success' => true,
            'message' => 'Foto profil berhasil dihapus.',
            'data' => [
                'user' => $this->userPayload($user->fresh()),
            ],
        ]);
    }

    public function updateTarget(UpdateTargetRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $targetGrams = round((float) $request->validated('target_grams'), 4);

        $user->forceFill([
            'target_grams' => $targetGrams,
        ])->save();

        return response()->json([
            'success' => true,
            'message' => 'Target tabungan emas berhasil diperbarui.',
            'data' => [
                'user' => $this->userPayload($user->fresh()),
            ],
        ]);
    }

    public function changePin(ChangePinRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $validated = $request->validated();

        if (! Hash::check('CelenganEmas-'.$validated['current_pin'], $user->password)) {
            throw ValidationException::withMessages([
                'current_pin' => ['PIN saat ini yang dimasukkan tidak benar.'],
            ]);
        }

        $currentTokenId = $user->currentAccessToken()?->id;

        DB::transaction(function () use ($user, $validated, $currentTokenId): void {
            $user->forceFill([
                'password' => 'CelenganEmas-'.$validated['new_pin'],
            ])->save();

            $tokensQuery = $user->tokens();
            if ($currentTokenId !== null) {
                $tokensQuery->where('id', '!=', $currentTokenId);
            }
            $tokensQuery->delete();
        });

        return response()->json([
            'success' => true,
            'message' => 'PIN keamanan berhasil diperbarui.',
        ]);
    }

    public function updateNotificationPreference(UpdateNotificationPreferenceRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $enabled = (bool) $request->validated('price_alert_enabled');

        $user->forceFill([
            'price_alert_enabled' => $enabled,
        ])->save();

        return response()->json([
            'success' => true,
            'message' => 'Preferensi notifikasi harga emas berhasil diperbarui.',
            'data' => [
                'user' => $this->userPayload($user->fresh()),
            ],
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json([
            'success' => true,
            'message' => 'Logout berhasil.',
        ]);
    }

    public function deleteAccount(DeleteAccountRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $pin = (string) $request->validated('pin');

        if (! Hash::check('CelenganEmas-'.$pin, $user->password)) {
            throw ValidationException::withMessages([
                'pin' => ['PIN keamanan yang dimasukkan tidak benar.'],
            ]);
        }

        DB::transaction(function () use ($user): void {
            $user->goldTransactions()->delete();
            $user->goldAssets()->delete();

            $targets = array_values(array_filter([
                mb_strtolower(trim((string) $user->email)),
                $user->phone,
            ]));

            if ($targets !== []) {
                OtpCode::query()->whereIn('target', $targets)->delete();
            }

            if (is_string($user->avatar_url) && $user->avatar_url !== '') {
                Storage::disk('public')->delete($user->avatar_url);
            }

            foreach ($user->goldCertificates()->get() as $certificate) {
                if (is_string($certificate->file_path) && $certificate->file_path !== '') {
                    Storage::disk('public')->delete($certificate->file_path);
                }
            }

            $user->tokens()->delete();
            $user->delete();
        });

        return response()->json([
            'success' => true,
            'message' => 'Akun dan seluruh data berhasil dihapus.',
        ]);
    }

    private function deliverOtp(string $target, string $type, OtpService $otpService): JsonResponse
    {
        try {
            $otpService->send($target, $type);
        } catch (OtpResendThrottledException $exception) {
            return response()->json([
                'success' => false,
                'message' => $exception->getMessage(),
            ], 429);
        } catch (OtpDeliveryFailedException $exception) {
            report($exception);

            return response()->json([
                'success' => false,
                'message' => 'Kode OTP gagal dikirim. Silakan coba lagi.',
            ], 502);
        }

        return response()->json([
            'success' => true,
            'message' => 'Kode OTP dikirim ke '.$target.'.',
            'data' => [
                'target' => $target,
                'type' => $type,
                'expires_in_seconds' => OtpService::EXPIRY_MINUTES * 60,
                'resend_cooldown_seconds' => OtpService::RESEND_COOLDOWN_SECONDS,
            ],
        ]);
    }

    private function findUserByTarget(string $type, string $target): ?User
    {
        return $type === 'wa'
            ? User::where('phone', $target)->first()
            : User::where('email', mb_strtolower(trim($target)))->first();
    }

    private function forgotPinCacheKey(string $type, string $target): string
    {
        return 'forgot-pin:verified:'.$type.':'.sha1(mb_strtolower(trim($target)));
    }

    /**
     * @return array{id: int, name: string, email: string, phone: ?string, avatar_url: ?string, target_grams: float, price_alert_enabled: bool, email_verified_at: ?string}
     */
    private function userPayload(User $user): array
    {
        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'phone' => $user->phone,
            'avatar_url' => $user->avatarPublicUrl(),
            'target_grams' => (float) ($user->target_grams ?? 10.0),
            'price_alert_enabled' => (bool) ($user->price_alert_enabled ?? true),
            'email_verified_at' => $user->email_verified_at?->toIso8601String(),
        ];
    }
}
