<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Manufacturer extends Model
{
    protected $table = 'Manufacturers';
    protected $primaryKey = 'ManufacturerID';
    public $timestamps = false;

    protected $fillable = [
        'ManufacturerName',
        'Country',
    ];

    public function drugs(): HasMany
    {
        return $this->hasMany(Medicine::class, 'ManufacturerID', 'ManufacturerID');
    }
}
