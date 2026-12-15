<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;

abstract class Controller
{
    protected function pelangganId(Request $request): int
    {
        return (int) $request->attributes->get('pelanggan_id');
    }
}
