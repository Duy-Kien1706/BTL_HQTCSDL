<?php

namespace App\Models;

use Carbon\Carbon;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Medicine extends Model
{
    protected $table = 'Drugs';
    protected $primaryKey = 'DrugID';
    public $timestamps = false;

    protected $fillable = [
        'DrugCode',
        'Barcode',
        'DrugName',
        'ActiveIngredient',
        'Strength',
        'DosageForm',
        'PackagingSpec',
        'CategoryID',
        'ManufacturerID',
        'BaseUnitID',
        'IsPrescription',
        'MinStockQty',
        'IsActive',
    ];

    protected function casts(): array
    {
        return [
            'IsPrescription' => 'boolean',
            'MinStockQty' => 'integer',
            'IsActive' => 'boolean',
        ];
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class, 'CategoryID', 'CategoryID');
    }

    public function manufacturer(): BelongsTo
    {
        return $this->belongsTo(Manufacturer::class, 'ManufacturerID', 'ManufacturerID');
    }

    public function baseUnit(): BelongsTo
    {
        return $this->belongsTo(Unit::class, 'BaseUnitID', 'UnitID');
    }

    public function drugUnits(): HasMany
    {
        return $this->hasMany(DrugUnit::class, 'DrugID', 'DrugID');
    }

    public function batches(): HasMany
    {
        return $this->hasMany(DrugBatch::class, 'DrugID', 'DrugID');
    }

    /**
     * Lấy cấu hình đơn vị bán mặc định
     */
    public function getDefaultDrugUnit(): ?DrugUnit
    {
        $units = $this->relationLoaded('drugUnits') ? $this->drugUnits : $this->drugUnits()->with('unit')->get();
        return $units->firstWhere('IsDefaultSale', true) ?? $units->first();
    }

    /**
     * Lấy lô thuốc ACTIVE có hạn dùng gần nhất (FEFO)
     */
    public function getEarliestActiveBatch(): ?DrugBatch
    {
        $batches = $this->relationLoaded('batches') ? $this->batches : $this->batches()->get();
        return $batches
            ->where('Status', 'ACTIVE')
            ->where('QuantityOnHand', '>', 0)
            ->sortBy('ExpiryDate')
            ->first();
    }

    // Accessors tương thích với giao diện Blade cũ
    public function getIdAttribute(): int
    {
        return (int) $this->attributes['DrugID'];
    }

    public function getCodeAttribute(): string
    {
        return (string) ($this->attributes['DrugCode'] ?? '');
    }

    public function getNameAttribute(): string
    {
        return (string) ($this->attributes['DrugName'] ?? '');
    }

    public function getCategoryIdAttribute(): int
    {
        return (int) $this->attributes['CategoryID'];
    }

    public function getUnitAttribute(): string
    {
        $defaultUnit = $this->getDefaultDrugUnit();
        if ($defaultUnit && $defaultUnit->unit) {
            return (string) $defaultUnit->unit->UnitName;
        }
        return $this->baseUnit?->UnitName ?? 'Viên';
    }

    public function getPriceAttribute(): float
    {
        $defaultUnit = $this->getDefaultDrugUnit();
        return $defaultUnit ? (float) $defaultUnit->SellingPrice : 0.0;
    }

    public function getStockAttribute(): int
    {
        $today = Carbon::today();
        $batches = $this->relationLoaded('batches') ? $this->batches : $this->batches()->get();

        return (int) $batches
            ->filter(fn (DrugBatch $b) => $b->Status === 'ACTIVE' && $b->ExpiryDate && $b->ExpiryDate->gt($today))
            ->sum('QuantityOnHand');
    }

    public function getExpiryDateAttribute(): ?Carbon
    {
        $batch = $this->getEarliestActiveBatch();
        return $batch?->ExpiryDate;
    }

    public function getDescriptionAttribute(): string
    {
        $parts = array_filter([
            $this->ActiveIngredient ? 'Hoạt chất: ' . $this->ActiveIngredient : null,
            $this->Strength ? 'Hàm lượng: ' . $this->Strength : null,
            $this->DosageForm ? 'Dạng: ' . $this->DosageForm : null,
            $this->PackagingSpec ? 'Quy cách: ' . $this->PackagingSpec : null,
            $this->IsPrescription ? 'Thuốc kê đơn (Rx)' : 'Không kê đơn (OTC)',
        ]);
        return implode(' | ', $parts);
    }

    public function getSupplierAttribute(): ?object
    {
        // Tương thích $medicine->supplier->name trên giao diện Blade (hiển thị hãng sản xuất)
        if ($this->manufacturer) {
            return (object) [
                'id' => $this->manufacturer->ManufacturerID,
                'name' => $this->manufacturer->ManufacturerName . ' (' . $this->manufacturer->Country . ')',
            ];
        }
        return null;
    }

    public function isExpired(): bool
    {
        $exp = $this->expiry_date;
        return $exp ? $exp->endOfDay()->isPast() : false;
    }

    public function isExpiringSoon(): bool
    {
        $exp = $this->expiry_date;
        return $exp && !$this->isExpired() && $exp->lte(now()->addDays(30)->endOfDay());
    }

    public function isLowStock(): bool
    {
        return $this->stock <= (int) ($this->MinStockQty ?? 10);
    }

    public function getFormattedPriceAttribute(): string
    {
        return number_format($this->price, 0, ',', '.') . ' VNĐ';
    }
}
