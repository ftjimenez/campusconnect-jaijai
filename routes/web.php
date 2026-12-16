<?php

use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    if (app()->environment('production')) {
        return response()->json(['service' => 'CampusConnect API', 'health' => '/api/v1/health']);
    }
    return view('welcome');
});

Route::get('/preview', function () {
    abort_if(app()->environment('production'), 404);
    return response()->file(public_path('mobile-preview.html'));
});

