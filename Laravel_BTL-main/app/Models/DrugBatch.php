<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class DrugBatch extends Model
{
    protected $table = 'DrugBatches';
    protected $primaryKey = 'BatchID';
    public $timestamps = false;

    protected $fillable = [
        'DrugID',
        'BatchNumber',
        'ManufactureDate',
        'ExpiryDate',
        'ImportUnitCost',
        'QuantityOnHand',
        'Status',
    ];

    protected function casts(): array
    {
        return [
            'ManufactureDate' => 'date',
            'ExpiryDate' => 'date',
            'ImportUnitCost' => 'decimal:2',
            'QuantityOnHand' => 'integer',
        ];
    }

    public function drug(): BelongsTo
    {
        return $this->belongsTo(Medicine::class, 'DrugID', 'DrugID');
    }

    public function invoiceDetails(): HasMany
    {
        return $this->hasMany(InvoiceDetail::class, 'BatchID', 'BatchID');
    }
}
