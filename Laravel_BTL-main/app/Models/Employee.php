<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Employee extends Model
{
    protected $table = 'Employees';
    protected $primaryKey = 'EmployeeID';
    public $timestamps = false;

    protected $fillable = [
        'EmployeeCode',
        'FullName',
        'Gender',
        'DateOfBirth',
        'Phone',
        'Email',
        'Address',
        'Position',
        'HireDate',
        'IsActive',
    ];

    protected function casts(): array
    {
        return [
            'DateOfBirth' => 'date',
            'HireDate' => 'date',
            'IsActive' => 'boolean',
        ];
    }

    public function account(): HasOne
    {
        return $this->hasOne(User::class, 'EmployeeID', 'EmployeeID');
    }

    public function invoices(): HasMany
    {
        return $this->hasMany(Invoice::class, 'EmployeeID', 'EmployeeID');
    }
}
