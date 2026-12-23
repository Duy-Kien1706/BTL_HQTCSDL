<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class InvoiceDetail extends Model
{
    use HasFactory;

    protected $table = 'SalesInvoiceDetails';
    protected $primaryKey = 'InvoiceDetailID';
    public $timestamps = false;

    // Không ghi vào LineTotal vì đây là computed column PERSISTED
    protected $fillable = [
        'InvoiceID',
        'BatchID',
        'UnitID',
        'ConversionRate',
        'Quantity',
        'UnitPrice',
        'UnitCostSnapshot',
    ];

    protected function casts(): array
    {
        return [
            'ConversionRate' => 'integer',
            'Quantity' => 'integer',
            'UnitPrice' => 'decimal:2',
            'UnitCostSnapshot' => 'decimal:2',
            'LineTotal' => 'decimal:2',
        ];
    }

    public function invoice(): BelongsTo
    {
        return $this->belongsTo(Invoice::class, 'InvoiceID', 'InvoiceID');
    }

    public function batch(): BelongsTo
    {
        return $this->belongsTo(DrugBatch::class, 'BatchID', 'BatchID');
    }

    public function unit(): BelongsTo
    {
        return $this->belongsTo(Unit::class, 'UnitID', 'UnitID');
    }

    // Accessors tương thích với giao diện Blade cũ
    public function getMedicineAttribute(): ?Medicine
    {
        return $this->batch?->drug;
    }

    public function getQuantityAttribute(): int
    {
        return (int) ($this->attributes['Quantity'] ?? 0);
    }

    public function getUnitPriceAttribute(): float
    {
        return (float) ($this->attributes['UnitPrice'] ?? 0);
    }

    public function getTotalPriceAttribute(): float
    {
        return (float) ($this->attributes['LineTotal'] ?? ($this->quantity * $this->unit_price));
    }

    public function getFormattedUnitPriceAttribute(): string
    {
        return number_format($this->unit_price, 0, ',', '.') . ' VNĐ';
    }

    public function getFormattedTotalPriceAttribute(): string
    {
        return number_format($this->total_price, 0, ',', '.') . ' VNĐ';
    }
}
