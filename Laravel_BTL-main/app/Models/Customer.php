<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Customer extends Model
{
    protected $table = 'Customers';
    protected $primaryKey = 'CustomerID';
    public $timestamps = false;

    protected $fillable = [
        'CustomerCode',
        'FullName',
        'Phone',
        'Gender',
        'DateOfBirth',
        'Address',
        'AllergyNote',
        'LoyaltyPoints',
        'IsActive',
    ];

    protected function casts(): array
    {
        return [
            'DateOfBirth' => 'date',
            'LoyaltyPoints' => 'integer',
            'IsActive' => 'boolean',
        ];
    }

    public function invoices(): HasMany
    {
        return $this->hasMany(Invoice::class, 'CustomerID', 'CustomerID');
    }
}
