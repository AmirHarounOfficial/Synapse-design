<?php

use App\Http\Controllers\Api\AuthController;
use Illuminate\Support\Facades\Route;

// ── Public ──────────────────────────────────────────────────────────────────
Route::middleware('throttle:10,1')->group(function () {
    Route::post('/auth/login', [AuthController::class, 'login']);
    Route::post('/auth/invitations/verify', [AuthController::class, 'verifyInvitation']);
    Route::post('/auth/invitations/accept', [AuthController::class, 'acceptInvitation']);
});

// ── Authenticated ─────────────────────────────────────────────────────────────
Route::middleware('auth:sanctum')->group(function () {
    Route::get('/auth/me', [AuthController::class, 'me']);
    Route::patch('/auth/me', [AuthController::class, 'updateMe']);
    Route::post('/auth/password', [AuthController::class, 'changePassword']);
    Route::post('/auth/privacy', [AuthController::class, 'acceptPrivacy']);
    Route::post('/auth/logout', [AuthController::class, 'logout']);

    // Domain resource routes are registered per cluster in routes/domain.php.
    require __DIR__.'/domain.php';
});
