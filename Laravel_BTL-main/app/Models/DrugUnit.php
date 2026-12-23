<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DrugUnit extends Model
{
    protected $table = 'DrugUnits';
    protected $primaryKey = 'DrugUnitID';
    public $timestamps = false;

    protected $fillable = [
        'DrugID',
        'UnitID',
        'ConversionRate',
        'SellingPrice',
        'IsDefaultSale',
    ];

    protected function casts(): array
    {
        return [
            'ConversionRate' => 'integer',
            'SellingPrice' => 'decimal:2',
            'IsDefaultSale' => 'boolean',
        ];
    }

    public function drug(): BelongsTo
    {
        return $this->belongsTo(Medicine::class, 'DrugID', 'DrugID');
    }

    public function unit(): BelongsTo
    {
        return $this->belongsTo(Unit::class, 'UnitID', 'UnitID');
    }
}
