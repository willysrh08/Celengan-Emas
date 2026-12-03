<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    'whatsapp' => [
        'endpoint' => env('WHATSAPP_ENDPOINT'),
        'token' => env('WHATSAPP_TOKEN'),
        'from' => env('WHATSAPP_FROM'),
        'connect_timeout' => (int) env('WHATSAPP_CONNECT_TIMEOUT', 3),
        'timeout' => (int) env('WHATSAPP_TIMEOUT', 10),
    ],

    'metalprice' => [
        'endpoint' => env('METALPRICE_API_ENDPOINT', 'https://api.metalpriceapi.com/v1/latest'),
        'key' => env('METALPRICE_API_KEY'),
        'base' => env('METALPRICE_BASE_CURRENCY', 'USD'),
        'currencies' => env('METALPRICE_CURRENCIES', 'XAU,IDR'),
        'cache_ttl' => (int) env('METALPRICE_CACHE_TTL', 10800),
        'connect_timeout' => (int) env('METALPRICE_CONNECT_TIMEOUT', 3),
        'timeout' => (int) env('METALPRICE_TIMEOUT', 8),
    ],

];
